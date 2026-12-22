import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'board.dart';
import 'chat.dart';
import 'main.dart';

/// Alur catur: main cepat / daftar room -> room -> game. Server yang menentukan layar.
class ChessPage extends StatefulWidget {
  final Api api;
  final Map me;
  final bool quick;
  final Tr tr;
  final VoidCallback onExit, sfx;
  const ChessPage({super.key, required this.api, required this.me, required this.quick, required this.tr, required this.onExit, required this.sfx});
  @override
  State<ChessPage> createState() => _ChessPageState();
}

class _ChessPageState extends State<ChessPage> {
  Map? s;
  List rooms = [];
  Timer? timer;
  bool polling = false, offline = false, tilt = true, exited = false;
  bool? chatOpen;
  int version = 0, ticks = 0, seenChat = 0;
  final search = TextEditingController();
  final Map<String, Uint8List?> photos = {};

  String tr(String id, String en) => widget.tr(id, en);
  String get myId => '${widget.me['id']}';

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
    final r = await widget.api(s?['v'] == 'lobby' ? '/chess/rooms' : '/chess/poll', {'q': search.text});
    polling = false;
    // buang jawaban lama kalau sementara itu ada aksi baru
    if (mounted && v == version) apply(r);
  }

  Future<void> send(Map data) async {
    version++;
    final r = await widget.api('/chess/act', data);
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
    if (r['game'] != null && '${r['game']['last']}' != before && r['game']['last'] != null) widget.sfx();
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

  Widget avatar(Map p, double radius) {
    final img = photos['${p['id']}${p['pv']}'];
    return CircleAvatar(
        radius: radius,
        backgroundColor: Colors.blueGrey,
        backgroundImage: img == null ? null : MemoryImage(img),
        child: img == null ? Icon(p['bot'] ? Icons.smart_toy : Icons.person, size: radius) : null);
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
        } else if (await confirm(tr('Keluar dari game?', 'Leave the game?'), tr('Kamu akan dianggap kalah.', 'This counts as a loss.'))) {
          await send({'a': 'leave'});
        }
        break;
      default:
        exit();
    }
  }

  Future<bool> confirm(String title, String text) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(title: Text(title), content: Text(text), actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Batal', 'Cancel'))),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Ya', 'Yes'))),
            ]));
    return ok == true && mounted;
  }

  // ---------- bagian kecil ----------
  Widget box(Widget child, {EdgeInsets padding = const EdgeInsets.all(10), bool glow = false}) => AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: padding,
      decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [themes[theme.value].top.withOpacity(0.94), ungu.withOpacity(0.96)]),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: glow ? gold : Colors.white24, width: glow ? 2.5 : 1),
          boxShadow: [BoxShadow(color: glow ? gold.withOpacity(0.45) : Colors.black54, blurRadius: glow ? 16 : 10)]),
      child: child);

  Widget big(String t, IconData i, VoidCallback? f) => FilledButton.icon(
      style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: const Color(0xff1e0b36), disabledBackgroundColor: Colors.white12),
      onPressed: f == null
          ? null
          : () {
              widget.sfx();
              f();
            },
      icon: Icon(i),
      label: Text(t, style: const TextStyle(fontWeight: FontWeight.w900)));

  Widget header(String t, [List<Widget> actions = const []]) => Row(children: [
        IconButton(icon: Icon(Icons.arrow_back, color: gold), onPressed: goBack),
        Expanded(child: Text(t, overflow: TextOverflow.ellipsis, style: TextStyle(color: gold, fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: 1))),
        ...actions,
      ]);

  // ---------- matchmaking ----------
  Widget queueView() {
    final int sec = s!['sec'], max = s!['max'];
    return Stack(children: [
      Align(
          alignment: Alignment.topCenter,
          child: TweenAnimationBuilder<double>(
              tween: Tween(begin: -1, end: 0),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutBack,
              builder: (_, v, child) => FractionalTranslation(translation: Offset(0, v), child: child),
              child: SizedBox(
                  width: 340,
                  child: box(
                      Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(tr('MATCHMAKING CATUR', 'CHESS MATCHMAKING'), style: TextStyle(color: gold, fontWeight: FontWeight.w900, letterSpacing: 1)),
                        Text('00:${sec.toString().padLeft(2, '0')}', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: Colors.white)),
                        LinearProgressIndicator(value: sec / max, color: gold, backgroundColor: Colors.white12, minHeight: 7, borderRadius: BorderRadius.circular(8)),
                        const SizedBox(height: 6),
                        Text(tr('Mencari lawan... $max detik kosong, lanjut lawan bot', 'Searching... bot joins after $max seconds'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Colors.white70)),
                      ]),
                      glow: true)))),
      Align(alignment: const Alignment(0, 0.5), child: Column(mainAxisSize: MainAxisSize.min, children: [
        const _Spinning(),
        const SizedBox(height: 16),
        big(tr('Batal', 'Cancel'), Icons.close, goBack),
      ])),
    ]);
  }

  // ---------- daftar room ----------
  Future<void> createRoom() async {
    final name = TextEditingController(text: 'Room ${widget.me['user']}'), pw = TextEditingController();
    bool locked = false;
    final data = await showDialog<Map>(
        context: context,
        builder: (c) => StatefulBuilder(
            builder: (c, set) => AlertDialog(
                    scrollable: true,
                    title: Text(tr('Buat Room', 'Create Room')),
                    content: SizedBox(
                        width: 320,
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          TextField(controller: name, maxLength: 24, decoration: InputDecoration(labelText: tr('Nama room', 'Room name'), counterText: '')),
                          CheckboxListTile(contentPadding: EdgeInsets.zero, value: locked, title: Text(tr('Pakai password', 'Use password')), onChanged: (v) => set(() => locked = v == true)),
                          if (locked) TextField(controller: pw, maxLength: 20, decoration: const InputDecoration(labelText: 'Password', counterText: '')),
                        ])),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('Batal', 'Cancel'))),
                      FilledButton(onPressed: () => Navigator.pop(c, {'a': 'create', 'name': name.text, 'pw': locked ? pw.text : ''}), child: Text(tr('Buat', 'Create'))),
                    ])));
    if (data != null && mounted) send(data);
  }

  Future<void> join(Map room) async {
    widget.sfx();
    String pw = '';
    if (room['lock']) {
      final field = TextEditingController();
      final r = await showDialog<String>(
          context: context,
          builder: (c) => AlertDialog(
                  scrollable: true,
                  title: Text(tr('Password room', 'Room password')),
                  content: TextField(controller: field, obscureText: true, onSubmitted: (t) => Navigator.pop(c, t)),
                  actions: [FilledButton(onPressed: () => Navigator.pop(c, field.text), child: Text(tr('Masuk', 'Join')))]));
      if (r == null || !mounted) return;
      pw = r;
    }
    send({'a': 'join', 'id': room['id'], 'pw': pw});
  }

  Widget lobbyView() => box(Column(children: [
        header(tr('ROOM CATUR', 'CHESS ROOMS'), [big(tr('Buat Room', 'Create'), Icons.add, createRoom)]),
        const SizedBox(height: 4),
        TextField(
            controller: search,
            keyboardType: TextInputType.number,
            onChanged: (_) => poll(),
            decoration: InputDecoration(
                hintText: tr('Cari ID room...', 'Search room ID...'),
                prefixIcon: Icon(Icons.search, color: gold),
                isDense: true,
                filled: true,
                fillColor: Colors.black45,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(30)))),
        const SizedBox(height: 6),
        Expanded(
            child: rooms.isEmpty
                ? Center(child: Text(tr('Belum ada room. Buat dulu yuk!', 'No rooms yet. Create one!'), style: const TextStyle(color: Colors.white60)))
                : ListView(padding: EdgeInsets.zero, children: [
                    for (final Map r in rooms)
                      Card(
                          color: Colors.black38,
                          margin: const EdgeInsets.only(bottom: 6),
                          child: ListTile(
                              dense: true,
                              leading: Icon(r['lock'] ? Icons.lock : Icons.lock_open, color: r['lock'] ? gold : Colors.greenAccent),
                              title: Text('${r['name']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
                              subtitle: Text('ID ${r['id']}', style: const TextStyle(color: Colors.white60)),
                              trailing: Text(r['playing'] ? tr('Bermain', 'Playing') : '${r['n']}/2', style: TextStyle(color: r['n'] < 2 ? Colors.greenAccent : Colors.redAccent, fontWeight: FontWeight.w900)),
                              onTap: () => join(r))),
                  ])),
      ]));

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

  Widget slot(Map? p, bool host) => Expanded(
      child: box(
          p == null
              ? Column(mainAxisSize: MainAxisSize.min, children: [
                  const _Spinning(size: 26),
                  const SizedBox(height: 8),
                  Text(tr('Menunggu...', 'Waiting...'), style: const TextStyle(color: Colors.white54)),
                ])
              : TweenAnimationBuilder<double>(
                  key: ValueKey(p['id']),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.elasticOut,
                  builder: (_, v, child) => Transform.scale(scale: v, child: child),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    avatar(p, 30),
                    const SizedBox(height: 4),
                    Text('${p['user']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
                    Text(host ? 'HOST • LV ${p['level']}' : 'LV ${p['level']}', style: TextStyle(color: gold, fontSize: 11)),
                  ])),
          glow: p != null));

  Widget roomView() {
    final Map room = s!['room'];
    final List players = room['players'];
    final host = room['host'] == myId, full = players.length == 2;
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
          child: box(Column(children: [
        header('${room['name']}', [
          Icon(room['lock'] ? Icons.lock : Icons.lock_open, size: 16, color: gold),
          const SizedBox(width: 4),
          Text('ID ${room['id']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        ]),
        Expanded(
            child: Center(
                child: SingleChildScrollView(
                    child: Row(children: [
          slot(players.isNotEmpty ? players[0] : null, players.isNotEmpty && players[0]['id'] == room['host']),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Text('VS', style: TextStyle(color: gold, fontSize: 26, fontWeight: FontWeight.w900))),
          slot(full ? players[1] : null, full && players[1]['id'] == room['host']),
        ])))),
        Wrap(spacing: 10, alignment: WrapAlignment.center, children: [
          if (host) big(tr('GAS!', 'START!'), Icons.play_arrow, full ? () => send({'a': 'start'}) : null),
          if (!host) Padding(padding: const EdgeInsets.all(8), child: Text(tr('Menunggu host mulai...', 'Waiting for host...'), style: const TextStyle(color: Colors.white70))),
          OutlinedButton.icon(onPressed: goBack, icon: const Icon(Icons.logout), label: Text(tr('Keluar', 'Leave'))),
        ]),
      ]))),
      const SizedBox(width: 8),
      SizedBox(width: 280, child: box(chat(room))),
    ]);
  }

  // ---------- dalam game ----------
  Widget playerCard(Map p, Map game, Map room) {
    final color = p['id'] == game['white'] ? 'w' : 'b';
    final turn = game['over'] == null && game['turn'] == color;
    final said = (room['chat'] as List).where((m) => m['id'] == p['id'] && m['ago'] < 4000);
    return box(
        Column(children: [
          Row(children: [
            avatar(p, 17),
            const SizedBox(width: 6),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${p['user']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: Colors.white)),
              Text(color == 'w' ? tr('Putih', 'White') : tr('Hitam', 'Black'), style: const TextStyle(fontSize: 10, color: Colors.white60)),
            ])),
            if (turn) Text('${game['left']}s', style: TextStyle(color: game['left'] <= 15 ? Colors.redAccent : gold, fontWeight: FontWeight.w900)),
          ]),
          AnimatedSize(
              duration: const Duration(milliseconds: 250),
              child: said.isEmpty
                  ? const SizedBox(width: double.infinity)
                  : Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                      child: Text('${said.last['text']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.black87, fontSize: 11)))),
        ]),
        padding: const EdgeInsets.all(7),
        glow: turn);
  }

  Future<void> move(Map game, int from, int to) async {
    final piece = (game['pieces'] as List).firstWhere((p) => p[2] == from)[1].toString().toLowerCase();
    String promo = 'q';
    if (piece == 'p' && (to < 8 || to >= 56)) {
      final mine = game['you'] == 'w';
      final picked = await showDialog<String>(
          context: context,
          builder: (c) => SimpleDialog(title: Text(tr('Pilih promosi', 'Promote to')), children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  for (final q in const ['q', 'r', 'b', 'n'])
                    InkWell(onTap: () => Navigator.pop(c, q), child: SizedBox(width: 50, height: 65, child: CustomPaint(painter: PiecePainter(mine ? q.toUpperCase() : q)))),
                ]),
              ]));
      if (picked == null || !mounted) return;
      promo = picked;
    }
    send({'a': 'move', 'f': from, 't': to, 'promo': promo});
  }

  Widget gameView() {
    final Map game = s!['game'], room = s!['room'];
    final List players = room['players'], messages = room['chat'];
    // setelah lawan keluar hanya tersisa satu pemain
    final Map meP = players.firstWhere((p) => p['id'] == myId);
    final others = players.where((p) => p['id'] != myId);
    final open = chatOpen ??= MediaQuery.of(context).size.width > 700;
    if (open && messages.isNotEmpty) seenChat = messages.last['n'];
    final fresh = messages.where((m) => m['n'] > seenChat && m['id'] != myId).length;
    final Map? over = game['over'];
    return Stack(children: [
      Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
            width: 150,
            child: Column(children: [
              if (others.isNotEmpty) playerCard(others.first, game, room),
              Expanded(
                  child: Center(
                      child: SingleChildScrollView(
                          child: Column(children: [
                Wrap(alignment: WrapAlignment.center, children: [
                  IconButton(tooltip: tr('Keluar', 'Leave'), icon: Icon(Icons.logout, color: gold), onPressed: goBack),
                  IconButton(
                      tooltip: tr('Menyerah', 'Resign'),
                      icon: const Icon(Icons.flag, color: Colors.redAccent),
                      onPressed: over != null
                          ? null
                          : () async {
                              if (await confirm(tr('Menyerah?', 'Resign?'), tr('Lawan akan menang.', 'Your opponent wins.'))) send({'a': 'resign'});
                            }),
                  IconButton(tooltip: '2D / 3D', icon: Icon(tilt ? Icons.view_in_ar : Icons.grid_on, color: gold), onPressed: () => setState(() => tilt = !tilt)),
                  Badge(
                      isLabelVisible: !open && fresh > 0,
                      label: Text('$fresh'),
                      child: IconButton(tooltip: 'Chat', icon: Icon(open ? Icons.chat : Icons.chat_bubble_outline, color: gold), onPressed: () => setState(() => chatOpen = !open))),
                ]),
                Text(
                    over != null
                        ? '${over['reason']}'
                        : game['check'] >= 0
                            ? 'SKAK!'
                            : game['turn'] == game['you']
                                ? tr('Giliran kamu', 'Your turn')
                                : tr('Giliran lawan', "Opponent's turn"),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: game['check'] >= 0 ? Colors.redAccent : Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
              ])))),
              playerCard(meP, game, room),
            ])),
        Expanded(
            child: ChessBoard(
                key: ValueKey(game['round']),
                pieces: game['pieces'],
                legal: game['legal'],
                last: game['last'],
                check: game['check'],
                flipped: game['you'] == 'b',
                tilt: tilt,
                onMove: (f, t) => move(game, f, t))),
        if (open) SizedBox(width: 210, child: box(chat(room), padding: const EdgeInsets.all(8))),
      ]),
      if (over != null) result(game, over),
    ]);
  }

  Widget result(Map game, Map over) {
    final win = over['winner'] == game['you'], draw = over['winner'] == '';
    return Positioned.fill(
        child: TweenAnimationBuilder<double>(
            key: ValueKey('over${game['round']}'),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1800),
            builder: (_, t, child) {
              // tunggu sebentar supaya langkah terakhir kelihatan
              final v = ((t - 0.45) / 0.55).clamp(0.0, 1.0).toDouble();
              if (v == 0) return const SizedBox();
              return Container(color: Colors.black.withOpacity(0.6 * v), child: Transform.scale(scale: Curves.elasticOut.transform(v), child: child));
            },
            child: Stack(children: [
              if (win) const Positioned.fill(child: IgnorePointer(child: _Confetti())),
              Center(
                  child: SizedBox(
                      width: 320,
                      child: box(
                          SingleChildScrollView(
                              child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(draw ? Icons.handshake : win ? Icons.emoji_events : Icons.sentiment_dissatisfied, size: 56, color: win ? gold : Colors.white70),
                            Text(draw ? tr('SERI', 'DRAW') : win ? tr('KAMU MENANG!', 'YOU WIN!') : tr('KAMU KALAH', 'YOU LOSE'), style: TextStyle(color: win ? gold : Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                            Text('${over['reason']}', style: const TextStyle(color: Colors.white70)),
                            const SizedBox(height: 10),
                            Wrap(spacing: 10, children: [
                              widget.quick
                                  ? big(tr('Main lagi', 'Play again'), Icons.replay, () => send({'a': 'quick'}))
                                  : big(tr('Lanjut', 'Continue'), Icons.arrow_forward, () => send({'a': 'back'})),
                              OutlinedButton(onPressed: () => send({'a': 'leave'}), child: Text(tr('Keluar', 'Leave'))),
                            ]),
                          ])),
                          glow: true))),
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
          CircularProgressIndicator(color: gold),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: exit, child: Text(tr('Kembali', 'Back'))),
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

/// Ikon catur berputar saat menunggu
class _Spinning extends StatefulWidget {
  final double size;
  const _Spinning({this.size = 56});
  @override
  State<_Spinning> createState() => _SpinningState();
}

class _SpinningState extends State<_Spinning> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(turns: c, child: Icon(Icons.hourglass_top, size: widget.size, color: gold));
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
