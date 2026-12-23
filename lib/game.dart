import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'chat.dart';
import 'chess.dart';
import 'emoji.dart';
import 'ludo.dart';
import 'main.dart';
import 'ui.dart';

/// Alur bersama Catur & Ludo: main cepat / daftar room -> room -> game. Server yang menentukan layar.
class GamePage extends StatefulWidget {
  final Api api;
  final Map me;
  final String game; // 'Catur' atau 'Ludo'
  final bool quick;
  final Tr tr;
  final VoidCallback onExit;
  const GamePage({super.key, required this.api, required this.me, required this.game, required this.quick, required this.tr, required this.onExit});
  @override
  State<GamePage> createState() => GamePageState();
}

class GamePageState extends State<GamePage> {
  Map? s;
  List rooms = [];
  Timer? timer;
  bool polling = false, offline = false, exited = false;
  bool? chatOpen;
  int version = 0, ticks = 0, seenChat = 0;
  final search = TextEditingController();
  final Map<String, Uint8List?> photos = {};

  String tr(String id, String en) => widget.tr(id, en);
  String get myId => '${widget.me['id']}';
  String get emoji => widget.game == 'Ludo' ? 'die' : 'pawn';

  @override
  void initState() {
    super.initState();
    widget.quick ? send({'a': 'quick'}) : poll();
    timer = Timer.periodic(const Duration(milliseconds: 700), (_) {
      ticks++;
      if (s?['v'] != 'lobby' || ticks % 3 == 0) poll();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    search.dispose();
    super.dispose();
  }

  void exit() {
    if (exited) return;
    exited = true;
    timer?.cancel();
    widget.onExit();
  }

  void toast(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t), duration: const Duration(seconds: 2)));

  Future<void> poll() async {
    if (polling || exited) return;
    polling = true;
    final v = version;
    final r = await widget.api(s?['v'] == 'lobby' ? '/chess/rooms' : '/chess/poll', {'q': search.text, 'game': widget.game});
    polling = false;
    // buang jawaban lama kalau sementara itu ada aksi baru
    if (mounted && v == version) apply(r);
  }

  Future<void> send(Map data) async {
    version++;
    final r = await widget.api('/chess/act', {'game': widget.game, ...data});
    version++;
    if (!mounted || exited) return;
    apply(r);
    if (r?['error'] != null) toast(r!['error']);
    if (r == null) toast(tr('Server tidak tersambung', 'Cannot reach server'));
  }

  void apply(Map? r) {
    if (exited) return;
    if (r == null) return setState(() => offline = true);
    if (r['error'] != null) return;
    if (widget.quick && r['v'] == 'lobby') return exit();
    final before = '${s?['game']?['last']}';
    setState(() {
      offline = false;
      if (r['rooms'] != null) rooms = r['rooms'];
      s = r;
    });
    if (r['game']?['last'] != null && '${r['game']['last']}' != before) clickSound?.call();
    for (final p in r['room']?['players'] ?? const []) {
      loadPhoto(p);
    }
  }

  Future<void> loadPhoto(Map p) async {
    final key = '${p['id']}${p['pv']}';
    if (p['pv'] == '' || photos.containsKey(key)) return;
    photos[key] = null;
    final r = await widget.api('/photo', {'id': p['id']});
    if (r?['photo'] != null && mounted) setState(() => photos[key] = base64Decode(r!['photo']));
  }

  Widget avatar(Map p, double radius, [Color? ring]) {
    final img = photos['${p['id']}${p['pv']}'];
    return Container(
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(shape: BoxShape.circle, color: ring ?? gold),
        child: CircleAvatar(radius: radius, backgroundColor: const Color(0xff2b1b4d), backgroundImage: img == null ? null : MemoryImage(img), child: img == null ? Emo(p['bot'] ? 'robot' : 'person', radius * 1.5) : null));
  }

  // ---------- tombol kembali ----------
  Future<void> goBack() async {
    switch (s?['v']) {
      case 'queue':
        // kalau lawan keburu ketemu, layar pindah ke game (tidak ditinggal)
        await send({'a': 'cancel'});
        if (mounted && offline) exit();
        break;
      case 'room':
        await send({'a': 'leave'});
        break;
      case 'game':
        if (s!['game']['over'] != null) {
          await send({'a': 'back'});
        } else if (await confirm('exit', tr('Keluar dari game?', 'Leave the game?'),
            widget.game == 'Ludo' ? tr('Bidakmu akan dilanjutkan bot.', 'A bot will take over.') : tr('Kamu akan dianggap kalah.', 'This counts as a loss.'))) {
          await send({'a': 'leave'});
        }
        break;
      default:
        exit();
    }
  }

  Future<bool> confirm(String icon, String title, String text) async {
    final ok = await popup<bool>(context,
        emoji: icon,
        title: title,
        width: 340,
        builder: (c) => Column(children: [
              Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: GameButton(tr('Batal', 'Cancel'), tone: Tone.dark, onTap: () => Navigator.pop(c, false))),
                const SizedBox(width: 10),
                Expanded(child: GameButton(tr('Ya', 'Yes'), tone: Tone.red, onTap: () => Navigator.pop(c, true))),
              ]),
            ]));
    return ok == true && mounted;
  }

  Widget header(String title, [List<Widget> actions = const []]) => Row(children: [
        EmoButton('exit', goBack, size: 38),
        const SizedBox(width: 8),
        Emo(emoji, 30),
        const SizedBox(width: 6),
        Expanded(child: Text(title, overflow: TextOverflow.ellipsis, style: TextStyle(color: gold, fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: 1))),
        ...actions,
      ]);

  Widget pill(String emo, String text) => Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white24)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [Emo(emo, 18), const SizedBox(width: 5), Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12))]));

  // ---------- matchmaking ----------
  Widget queueView() {
    final int sec = s!['sec'], total = s!['max'], found = s!['found'], need = s!['need'];
    return Stack(children: [
      Align(
          alignment: Alignment.topCenter,
          child: TweenAnimationBuilder<double>(
              tween: Tween(begin: -1, end: 0),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutBack,
              builder: (_, v, child) => FractionalTranslation(translation: Offset(0, v), child: child),
              child: SizedBox(
                  width: 380,
                  child: Glass(
                      glow: gold,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Row(children: [
                          Emo(emoji, 46),
                          const SizedBox(width: 10),
                          Expanded(child: Text('MATCHMAKING\n${widget.game.toUpperCase()}', style: TextStyle(color: gold, fontWeight: FontWeight.w900, letterSpacing: 1))),
                          Text('00:${sec.toString().padLeft(2, '0')}', style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: Colors.white)),
                        ]),
                        const SizedBox(height: 8),
                        TweenAnimationBuilder<double>(
                            tween: Tween(end: sec / total),
                            duration: const Duration(milliseconds: 900),
                            builder: (_, v, __) => LinearProgressIndicator(value: v, color: gold, backgroundColor: Colors.white12, minHeight: 9, borderRadius: BorderRadius.circular(9))),
                        const SizedBox(height: 6),
                        Text(tr('$total detik, slot kosong diisi bot', 'After $total seconds bots fill empty seats'), style: const TextStyle(fontSize: 11, color: Colors.white70)),
                      ]))))),
      Align(
          alignment: const Alignment(0, 0.55),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < need; i++)
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Container(
                        width: 58,
                        height: 58,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: ungu.withOpacity(0.9), border: Border.all(color: i < found ? gold : Colors.white24, width: 3)),
                        child: i < found ? const Emo('person', 40) : const Pulse(child: Emo('hourglass', 30)))),
            ]),
            const SizedBox(height: 14),
            GameButton(tr('Batal', 'Cancel'), tone: Tone.red, onTap: goBack),
          ])),
    ]);
  }

  // ---------- buat room & daftar room ----------
  Future<void> createRoom() async {
    clickSound?.call();
    final name = TextEditingController(text: 'Room ${widget.me['user']}'), pw = TextEditingController();
    bool locked = false;
    int size = widget.game == 'Ludo' ? 4 : 2;
    final data = await popup<Map>(context,
        emoji: 'door',
        title: tr('Buat Room ${widget.game}', 'Create ${widget.game} Room'),
        width: 420,
        builder: (c) => StatefulBuilder(
            builder: (c, set) => Column(mainAxisSize: MainAxisSize.min, children: [
                  TextField(controller: name, maxLength: 24, style: const TextStyle(color: Colors.white), decoration: fancyInput(tr('Nama room', 'Room name'), emoji)),
                  if (widget.game == 'Ludo') ...[
                    const SizedBox(height: 8),
                    Row(children: [
                      for (final n in const [2, 3, 4])
                        Expanded(
                            child: GestureDetector(
                                onTap: () {
                                  clickSound?.call();
                                  set(() => size = n);
                                },
                                child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    margin: const EdgeInsets.symmetric(horizontal: 3),
                                    padding: const EdgeInsets.symmetric(vertical: 7),
                                    decoration: BoxDecoration(color: size == n ? gold : Colors.black38, borderRadius: BorderRadius.circular(16), border: Border.all(color: size == n ? Colors.white : Colors.white24, width: 2)),
                                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                      const Emo('friends', 24),
                                      const SizedBox(width: 6),
                                      Text('$n ${tr('Orang', 'Players')}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: size == n ? ink : Colors.white)),
                                    ])))),
                    ]),
                  ],
                  const SizedBox(height: 8),
                  Container(
                      padding: const EdgeInsets.only(left: 12, right: 4),
                      decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(30)),
                      child: Row(children: [
                        Emo(locked ? 'lock' : 'unlock', 24),
                        const SizedBox(width: 8),
                        Expanded(child: Text(tr('Pakai password', 'Use password'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
                        Switch(value: locked, activeColor: gold, onChanged: (v) => set(() => locked = v)),
                      ])),
                  AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      child: locked
                          ? Padding(padding: const EdgeInsets.only(top: 8), child: TextField(controller: pw, maxLength: 20, style: const TextStyle(color: Colors.white), decoration: fancyInput('Password', 'key')))
                          : const SizedBox(width: double.infinity)),
                  const SizedBox(height: 12),
                  SizedBox(width: double.infinity, child: GameButton(tr('BUAT ROOM', 'CREATE'), emoji: 'rocket', height: 46, onTap: () => Navigator.pop(c, {'a': 'create', 'name': name.text, 'size': size, 'pw': locked ? pw.text : ''}))),
                ])));
    if (data != null && mounted) send(data);
  }

  Future<void> join(Map room) async {
    clickSound?.call();
    String pw = '';
    if (room['lock']) {
      final field = TextEditingController();
      final r = await popup<String>(context,
          emoji: 'lock',
          title: tr('Room dikunci', 'Locked room'),
          width: 340,
          builder: (c) => Column(children: [
                TextField(controller: field, obscureText: true, style: const TextStyle(color: Colors.white), onSubmitted: (t) => Navigator.pop(c, t), decoration: fancyInput('Password', 'key')),
                const SizedBox(height: 12),
                SizedBox(width: double.infinity, child: GameButton(tr('MASUK', 'JOIN'), emoji: 'door', onTap: () => Navigator.pop(c, field.text))),
              ]));
      if (r == null || !mounted) return;
      pw = r;
    }
    send({'a': 'join', 'id': room['id'], 'pw': pw});
  }

  Widget roomTile(Map r) {
    final int n = r['n'], size = r['size'];
    final bool playing = r['playing'];
    return GestureDetector(
        onTap: () => join(r),
        child: Glass(
            radius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(children: [
              Emo(r['lock'] ? 'lock' : 'unlock', 32),
              const SizedBox(width: 8),
              Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${r['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
                Text('ID ${r['id']}', style: TextStyle(color: gold, fontSize: 12, fontWeight: FontWeight.w700)),
              ])),
              Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Row(children: [for (var i = 0; i < size; i++) Opacity(opacity: i < n ? 1 : 0.25, child: const Emo('person', 15))]),
                Text(playing ? tr('BERMAIN', 'PLAYING') : '$n/$size', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: playing ? Colors.redAccent : Colors.greenAccent)),
              ]),
            ])));
  }

  Widget lobbyView() => Column(children: [
        Glass(padding: const EdgeInsets.all(8), child: header('ROOM ${widget.game.toUpperCase()}', [GameButton(tr('Buat Room', 'Create'), emoji: 'plus', tone: Tone.green, height: 38, onTap: createRoom)])),
        const SizedBox(height: 8),
        TextField(controller: search, keyboardType: TextInputType.number, onChanged: (_) => poll(), style: const TextStyle(color: Colors.white), decoration: fancyInput(tr('Cari ID room...', 'Search room ID...'), 'search')),
        const SizedBox(height: 8),
        Expanded(
            child: rooms.isEmpty
                ? Center(
                    child: SingleChildScrollView(
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Pulse(child: Emo('door', 80)),
                    Text(tr('Belum ada room. Buat dulu yuk!', 'No rooms yet. Create one!'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, shadows: [Shadow(blurRadius: 8)])),
                  ])))
                : GridView.builder(
                    padding: EdgeInsets.zero,
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 420, mainAxisExtent: 62, mainAxisSpacing: 8, crossAxisSpacing: 8),
                    itemCount: rooms.length,
                    itemBuilder: (_, i) => roomTile(rooms[i]))),
      ]);

  // ---------- dalam room ----------
  Widget chat(Map room) => ChatBox(
      messages: room['chat'],
      myId: myId,
      tr: widget.tr,
      send: (t) async {
        version++;
        final r = await widget.api('/chess/act', {'a': 'chat', 'text': t});
        version++;
        if (r == null) return tr('Server tidak tersambung', 'Cannot reach server');
        if (r['error'] != null) return r['error'];
        if (mounted) apply(r);
        return null;
      });

  Widget slot(Map room, int i) {
    final List players = room['players'];
    final Map? p = i < players.length ? players[i] : null;
    final host = room['host'] == myId;
    final colors = widget.game == 'Ludo' ? ludoColors(room['size']) : const [Colors.white, Color(0xff3a3350)];
    final Color color = colors[i];
    Widget body;
    if (p == null) {
      body = Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Pulse(child: Emo('sleep', 34)),
        const SizedBox(height: 6),
        if (host)
          GameButton('+ BOT', emoji: 'robot', tone: Tone.blue, height: 32, onTap: () => send({'a': 'bot'}))
        else
          Text(tr('Menunggu...', 'Waiting...'), style: const TextStyle(color: Colors.white54, fontSize: 12)),
      ]);
    } else {
      body = TweenAnimationBuilder<double>(
          key: ValueKey(p['id']),
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 600),
          curve: Curves.elasticOut,
          builder: (_, v, child) => Transform.scale(scale: v, child: child),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
              avatar(p, 28, color),
              if (p['id'] == room['host']) const Positioned(top: -16, child: Emo('crown', 26)),
            ]),
            const SizedBox(height: 4),
            Text('${p['user']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white, fontSize: 13)),
            Text(p['bot'] ? 'BOT' : 'LV ${p['level']}', style: TextStyle(color: gold, fontSize: 11)),
            if (host && p['bot'])
              GestureDetector(
                  onTap: () => send({'a': 'unbot', 'id': p['id']}),
                  child: Padding(padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 10), child: Text(tr('✕ Hapus', '✕ Remove'), style: const TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.w900)))),
          ]));
    }
    return Expanded(
        child: Container(
            height: 150,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [color.withOpacity(p == null ? 0.12 : 0.45), Colors.black38]),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: p == null ? Colors.white24 : color, width: 2)),
            child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: 104, height: 140, child: body))));
  }

  Widget roomView() {
    final Map room = s!['room'];
    final List players = room['players'];
    final host = room['host'] == myId, full = players.length >= room['size'];
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
          child: Glass(
              padding: const EdgeInsets.all(8),
              child: Column(children: [
                header('${room['name']}', [pill(room['lock'] ? 'lock' : 'unlock', 'ID ${room['id']}')]),
                Expanded(child: Center(child: SingleChildScrollView(child: Padding(padding: const EdgeInsets.only(top: 8), child: Row(children: [for (var i = 0; i < room['size']; i++) slot(room, i)]))))),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  GameButton(tr('Keluar', 'Leave'), tone: Tone.red, onTap: goBack),
                  const SizedBox(width: 12),
                  if (host)
                    GameButton(tr('GAS!', 'START!'), emoji: 'rocket', tone: Tone.green, onTap: full ? () => send({'a': 'start'}) : null)
                  else
                    Flexible(child: Text(tr('Menunggu host mulai...', 'Waiting for host...'), style: const TextStyle(color: Colors.white70))),
                ]),
              ]))),
      const SizedBox(width: 8),
      SizedBox(width: 260, child: Glass(padding: const EdgeInsets.all(8), child: chat(room))),
    ]);
  }

  // ---------- bagian game yang dipakai bersama ----------
  Widget playerCard(Map p, {required bool turn, required Color color, required String info, int? left}) {
    final said = (s!['room']['chat'] as List).where((m) => m['id'] == p['id'] && m['ago'] < 4000).toList();
    return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Glass(
            radius: 16,
            glow: turn ? color : null,
            padding: const EdgeInsets.all(5),
            child: Row(children: [
              avatar(p, 13, color),
              const SizedBox(width: 5),
              Expanded(
                  child: said.isNotEmpty
                      ? Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(9)),
                          child: Text('${said.last['text']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black87, fontSize: 11)))
                      : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${p['user']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: Colors.white)),
                          Text(info, maxLines: 1, style: const TextStyle(fontSize: 10, color: Colors.white60)),
                        ])),
              if (turn && left != null) Text('$left', style: TextStyle(color: left <= 10 ? Colors.redAccent : gold, fontWeight: FontWeight.w900)),
            ])));
  }

  bool get showChat => chatOpen ??= MediaQuery.of(context).size.width > 760;

  Widget chatButton() {
    final List messages = s!['room']['chat'];
    if (showChat && messages.isNotEmpty) seenChat = messages.last['n'];
    final fresh = messages.where((m) => m['n'] > seenChat && m['id'] != myId).length;
    return EmoButton('chat', () => setState(() => chatOpen = !showChat), size: 36, badge: showChat ? 0 : fresh);
  }

  Widget gameView() {
    final Map game = s!['game'], room = s!['room'];
    final Map? over = game['over'];
    return Stack(children: [
      Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: game['kind'] == 'Ludo' ? LudoView(key: ValueKey(game['round']), page: this) : ChessView(key: ValueKey(game['round']), page: this)),
        if (showChat) SizedBox(width: 205, child: Glass(padding: const EdgeInsets.all(7), child: chat(room))),
      ]),
      if (over != null) result(game, room, over),
    ]);
  }

  Widget result(Map game, Map room, Map over) {
    final ludo = game['kind'] == 'Ludo';
    final win = ludo ? over['winner'] == myId : over['winner'] == game['you'];
    final draw = over['winner'] == '';
    String title = draw ? tr('SERI', 'DRAW') : win ? tr('KAMU MENANG!', 'YOU WIN!') : tr('KAMU KALAH', 'YOU LOSE');
    String reason = '${over['reason']}';
    if (ludo && !win) {
      final w = (room['players'] as List).where((p) => p['id'] == over['winner']);
      if (w.isNotEmpty) reason = '${w.first['user']} ${tr('juara', 'wins')}';
    }
    return Positioned.fill(
        child: TweenAnimationBuilder<double>(
            key: ValueKey('over${game['round']}'),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 2000),
            builder: (_, t, child) {
              // tunggu sebentar supaya langkah terakhir kelihatan
              final v = ((t - 0.5) / 0.5).clamp(0.0, 1.0).toDouble();
              if (v == 0) return const SizedBox();
              return Container(color: Colors.black.withOpacity(0.65 * v), child: Transform.scale(scale: Curves.elasticOut.transform(v), child: child));
            },
            child: Stack(children: [
              if (win) const Positioned.fill(child: IgnorePointer(child: _Confetti())),
              Center(
                  child: SizedBox(
                      width: 360,
                      child: Glass(
                          glow: win ? gold : Colors.white54,
                          child: SingleChildScrollView(
                              child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Pulse(child: Emo(draw ? 'handshake' : win ? 'trophy' : 'cry', 90)),
                            Text(title, style: TextStyle(color: win ? gold : Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
                            Text(reason, style: const TextStyle(color: Colors.white70)),
                            const SizedBox(height: 12),
                            Row(children: [
                              Expanded(child: GameButton(tr('Keluar', 'Leave'), tone: Tone.red, onTap: () => send({'a': 'leave'}))),
                              const SizedBox(width: 10),
                              Expanded(
                                  child: widget.quick
                                      ? GameButton(tr('Main lagi', 'Again'), emoji: 'gamepad', tone: Tone.green, onTap: () => send({'a': 'quick'}))
                                      : GameButton(tr('Lanjut', 'Continue'), emoji: 'party', tone: Tone.green, onTap: () => send({'a': 'back'}))),
                            ]),
                          ]))))),
            ])));
  }

  @override
  Widget build(BuildContext context) {
    Widget child;
    switch (s?['v']) {
      case 'queue':
        child = queueView();
        break;
      case 'lobby':
        child = lobbyView();
        break;
      case 'room':
        child = roomView();
        break;
      case 'game':
        child = gameView();
        break;
      default:
        child = Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          Pulse(child: Emo(emoji, 70)),
          const SizedBox(height: 12),
          GameButton(tr('Kembali', 'Back'), tone: Tone.dark, onTap: exit),
        ]));
    }
    return PopScope(
        canPop: false,
        onPopInvokedWithResult: (done, _) {
          if (!done) goBack();
        },
        child: Padding(
            padding: const EdgeInsets.all(8),
            child: Stack(children: [
              Positioned.fill(child: AnimatedSwitcher(duration: const Duration(milliseconds: 350), child: KeyedSubtree(key: ValueKey(s?['v']), child: child))),
              if (offline) const Positioned(top: 0, right: 0, child: Icon(Icons.wifi_off, color: Colors.redAccent)),
            ])));
  }
}

/// Animasi membesar-mengecil
class Pulse extends StatefulWidget {
  final Widget child;
  const Pulse({super.key, required this.child});
  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..repeat(reverse: true);
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(scale: Tween(begin: 0.88, end: 1.08).animate(CurvedAnimation(parent: c, curve: Curves.easeInOut)), child: widget.child);
}

class _Confetti extends StatefulWidget {
  const _Confetti();
  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _ConfettiPainter(c));
}

class _ConfettiPainter extends CustomPainter {
  final Animation<double> t;
  _ConfettiPainter(this.t) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final r = Random(7);
    const colors = [Color(0xffffd54a), Color(0xffff5c8a), Color(0xff5fd4ff), Color(0xff7cf29c), Color(0xffc79bff)];
    for (var i = 0; i < 110; i++) {
      final x = r.nextDouble() * size.width, start = r.nextDouble(), speed = 1 + r.nextInt(2);
      final y = ((start + t.value * speed) % 1) * (size.height + 20) - 10;
      canvas.save();
      canvas.translate(x + sin((t.value * 2 + start) * pi * 2) * 14, y);
      canvas.rotate((t.value * speed * 3 + start) * pi * 2);
      canvas.drawRect(const Rect.fromLTWH(-4, -2.5, 8, 5), Paint()..color = colors[i % colors.length]);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}
