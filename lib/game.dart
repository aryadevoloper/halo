import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'chat.dart';
import 'chess.dart';
import 'ludo.dart';
import 'main.dart';
import 'domino.dart';
import 'rules.dart';
import 'table.dart';
import 'ui.dart';
import 'uno.dart';

/// Alur bersama Catur, Ludo & Uno: main cepat / daftar room -> room -> game. Server yang menentukan layar.
class GamePage extends StatefulWidget {
  final Api api;
  final Map me;
  final String game; // 'Catur', 'Ludo' atau 'Uno'
  final bool quick, local;
  final Tr tr;
  final VoidCallback onExit;
  const GamePage({super.key, required this.api, required this.me, required this.game, required this.quick, required this.tr, required this.onExit, this.local = false});
  @override
  State<GamePage> createState() => GamePageState();
}

class GamePageState extends State<GamePage> {
  Map? s;
  List rooms = [];
  Timer? timer;
  bool polling = false, offline = false, exited = false;
  bool chatOpen = false;
  int version = 0, ticks = 0, seenChat = 0;
  final search = TextEditingController();
  final Map<String, Uint8List?> photos = {};

  String tr(String id, String en) => widget.tr(id, en);
  String get myId => '${widget.me['id']}';
  IconData get gameIcon => widget.game == 'Ludo' ? Icons.casino_outlined : widget.game == 'Uno' ? Icons.style_outlined : Icons.grid_on;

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
    hideProfile();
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

  void toast(String t) => tip(context, t);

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
    final face = Container(
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(shape: BoxShape.circle, color: ring ?? line),
        child: CircleAvatar(radius: radius, backgroundColor: soft, backgroundImage: img == null ? null : MemoryImage(img), child: img == null ? Icon(p['bot'] ? Icons.smart_toy_outlined : Icons.person, size: radius * 1.2, color: muted) : null));
    if (widget.local) return face;
    return Listener(
        onPointerDown: (_) => showProfile(p),
        onPointerUp: (_) => hideProfile(),
        onPointerCancel: (_) => hideProfile(),
        // onTap kosong: sentuhan di foto tidak diteruskan ke tombol di belakangnya
        child: GestureDetector(onTap: () {}, child: face));
  }

  OverlayEntry? profileCard;

  void hideProfile() {
    profileCard?.remove();
    profileCard = null;
  }

  /// Profil ringkas: tampil selama foto pemain ditahan.
  void showProfile(Map p) {
    hideProfile();
    final Map stats = p['stats'] ?? {};
    final img = photos['${p['id']}${p['pv']}'];
    final entry = OverlayEntry(
        builder: (_) => Positioned.fill(
            child: IgnorePointer(
                child: Container(
                    color: const Color(0x66101425),
                    alignment: Alignment.center,
                    child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0.85, end: 1),
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutBack,
                        builder: (_, v, child) => Transform.scale(scale: v, child: child),
                        child: SizedBox(
                            width: 260,
                            child: Box(
                                child: Column(mainAxisSize: MainAxisSize.min, children: [
                              CircleAvatar(radius: 28, backgroundColor: soft, backgroundImage: img == null ? null : MemoryImage(img), child: img == null ? Icon(p['bot'] == true ? Icons.smart_toy_outlined : Icons.person, size: 30, color: muted) : null),
                              const SizedBox(height: 6),
                              Text('${p['user']}', style: const TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 16)),
                              Text(p['bot'] == true ? 'Bot' : 'LV ${p['level']}', style: TextStyle(color: accent, fontWeight: FontWeight.w900)),
                              if (p['bot'] != true)
                                for (final g in games)
                                  Row(children: [
                                    Expanded(child: Text(g, style: const TextStyle(color: ink, fontSize: 12))),
                                    Text('${stats[g]?['win'] ?? 0} ${tr('menang', 'wins')} / ${stats[g]?['played'] ?? 0} ${tr('main', 'played')}', style: const TextStyle(color: muted, fontSize: 12)),
                                  ]),
                            ])))))))) ;
    profileCard = entry;
    Overlay.of(context, rootOverlay: true).insert(entry);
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
        } else if (await confirm(tr('Keluar dari game?', 'Leave the game?'),
            widget.local ? tr('Permainan ini akan hilang.', 'This game will be lost.') : widget.game != 'Catur' ? tr('Bot akan menggantikanmu dan tercatat kalah.', 'A bot will take over.') : tr('Kamu akan dianggap kalah.', 'This counts as a loss.'))) {
          await send({'a': 'leave'});
        }
        break;
      default:
        exit();
    }
  }

  Future<bool> confirm(String title, String text) async {
    final ok = await popup<bool>(context,
        title: title,
        width: 340,
        builder: (c) => Column(children: [
              Text(text, textAlign: TextAlign.center, style: const TextStyle(color: muted)),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: Btn(tr('Batal', 'Cancel'), onTap: () => Navigator.pop(c, false))),
                const SizedBox(width: 10),
                Expanded(child: Btn(tr('Ya', 'Yes'), kind: Kind.danger, onTap: () => Navigator.pop(c, true))),
              ]),
            ]));
    return ok == true && mounted;
  }

  Widget header(String title, [List<Widget> actions = const []]) => Row(children: [
        Btn('', icon: Icons.arrow_back, onTap: goBack),
        const SizedBox(width: 10),
        Icon(gameIcon, color: accent),
        const SizedBox(width: 6),
        Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w800))),
        ...actions,
      ]);

  Widget pill(IconData icon, String text) => Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(10), border: Border.all(color: line)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 15, color: muted), const SizedBox(width: 5), Text(text, style: const TextStyle(color: ink, fontWeight: FontWeight.w700, fontSize: 12))]));

  // ---------- matchmaking ----------
  Widget queueView() {
    final int sec = s!['sec'], total = s!['max'], found = s!['found'], need = s!['need'];
    return Column(children: [
      TweenAnimationBuilder<double>(
          tween: Tween(begin: -1, end: 0),
          duration: const Duration(milliseconds: 450),
          curve: Curves.easeOut,
          builder: (_, v, child) => FractionalTranslation(translation: Offset(0, v), child: child),
          child: Center(
              child: SizedBox(
                  width: 420,
                  child: Box(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Row(children: [
                      Icon(gameIcon, color: accent, size: 30),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Matchmaking ${widget.game}', style: const TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 16)),
                        Text(tr('$total detik, kursi kosong diisi bot', 'After $total seconds bots fill empty seats'), style: const TextStyle(fontSize: 11, color: muted)),
                      ])),
                      Text('00:${sec.toString().padLeft(2, '0')}', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: accent)),
                    ]),
                    const SizedBox(height: 10),
                    TweenAnimationBuilder<double>(
                        tween: Tween(end: sec / total),
                        duration: const Duration(milliseconds: 900),
                        builder: (_, v, __) => LinearProgressIndicator(value: v, color: accent, backgroundColor: line, minHeight: 6, borderRadius: BorderRadius.circular(6))),
                  ]))))),
      Expanded(
          child: Center(
              child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < need; i++)
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: SizedBox(
                    width: 76,
                    height: 76,
                    child: Box(
                        active: i < found ? accent : null,
                        padding: EdgeInsets.zero,
                        child: Center(child: i < found ? Icon(Icons.person, size: 36, color: accent) : SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: accent)))))),
        ]),
        const SizedBox(height: 16),
        Btn(tr('Batal', 'Cancel'), icon: Icons.close, kind: Kind.danger, onTap: goBack),
      ])))),
    ]);
  }

  // ---------- buat room & daftar room ----------
  /// Pilihan jumlah pemain: - N +
  Widget stepper(int value, int min, int max, ValueChanged<int> change) => Row(mainAxisSize: MainAxisSize.min, children: [
        IconBtn(Icons.remove, onTap: value > min ? () => change(value - 1) : null),
        SizedBox(width: 82, child: Text('$value ${tr('Pemain', 'Players')}', textAlign: TextAlign.center, style: const TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 13))),
        IconBtn(Icons.add, onTap: value < max ? () => change(value + 1) : null),
      ]);

  Future<void> createRoom() async {
    final name = TextEditingController(text: 'Room ${widget.me['user']}'), pw = TextEditingController();
    bool locked = false;
    String mode = 'klasik';
    int size = widget.game == 'Catur' ? 2 : 4;
    final data = await popup<Map>(context,
        title: tr('Buat Room ${widget.game}', 'Create ${widget.game} Room'),
        width: 440,
        builder: (c) => StatefulBuilder(builder: (c, set) {
              final info = unoModes[mode] ?? unoModes['klasik']!;
              final int min = widget.game == 'Uno' ? info[1] as int : 2, max = widget.game == 'Uno' ? info[2] as int : 4;
              return Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: name, maxLength: 24, style: const TextStyle(color: ink, fontSize: 13), decoration: input(tr('Nama room', 'Room name'), Icons.edit_outlined)),
                if (widget.game == 'Uno') ...[
                  const SizedBox(height: 10),
                  Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
                    for (final m in unoModes.keys)
                      Btn(unoName(m),
                          kind: mode == m ? Kind.main : Kind.plain,
                          onTap: () => set(() {
                                mode = m;
                                final top = unoModes[m]![2] as int;
                                if (size > top) size = top;
                              })),
                  ]),
                ],
                if (widget.game == 'Domino Gaple') ...[
                  const SizedBox(height: 10),
                  Wrap(spacing: 6, children: [
                    Btn('Single', kind: mode != 'partner' ? Kind.main : Kind.plain, onTap: () => set(() => mode = 'single')),
                    Btn('Partner', kind: mode == 'partner' ? Kind.main : Kind.plain, onTap: () => set(() => mode = 'partner')),
                  ]),
                ],
                if (widget.game != 'Catur' && widget.game != 'Domino Gaple') ...[
                  const SizedBox(height: 10),
                  stepper(size, min, max, (v) => set(() => size = v)),
                ],
                const SizedBox(height: 10),
                Container(
                    padding: const EdgeInsets.only(left: 12, right: 4),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: line, width: 1.2)),
                    child: Row(children: [
                      const Icon(Icons.lock_outline, size: 19, color: muted),
                      const SizedBox(width: 8),
                      Expanded(child: Text(tr('Pakai password', 'Use password'), style: const TextStyle(color: ink, fontSize: 13))),
                      Switch(value: locked, activeColor: accent, onChanged: (v) => set(() => locked = v)),
                    ])),
                if (locked) Padding(padding: const EdgeInsets.only(top: 10), child: TextField(controller: pw, maxLength: 20, style: const TextStyle(color: ink, fontSize: 13), decoration: input('Password', Icons.key_outlined))),
                const SizedBox(height: 14),
                SizedBox(width: double.infinity, child: Btn(tr('Buat Room', 'Create Room'), kind: Kind.main, onTap: () => Navigator.pop(c, {'a': 'create', 'name': name.text, 'mode': mode, 'size': size, 'pw': locked ? pw.text : ''}))),
              ]);
            }));
    if (data != null && mounted) send(data);
  }

  Future<void> join(Map room) async {
    clickSound?.call();
    String pw = '';
    if (room['lock']) {
      final field = TextEditingController();
      final r = await popup<String>(context,
          title: tr('Room dikunci', 'Locked room'),
          width: 340,
          builder: (c) => Column(children: [
                TextField(controller: field, obscureText: true, style: const TextStyle(color: ink), onSubmitted: (t) => Navigator.pop(c, t), decoration: input('Password', Icons.key_outlined)),
                const SizedBox(height: 12),
                SizedBox(width: double.infinity, child: Btn(tr('Masuk', 'Join'), kind: Kind.main, onTap: () => Navigator.pop(c, field.text))),
              ]));
      if (r == null || !mounted) return;
      pw = r;
    }
    send({'a': 'join', 'id': room['id'], 'pw': pw});
  }

  Widget roomTile(Map r) {
    final int n = r['n'], size = r['size'];
    final bool playing = r['playing'];
    return Box(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(children: [
          Icon(r['lock'] ? Icons.lock_outline : Icons.lock_open, color: r['lock'] ? ink : muted),
          const SizedBox(width: 10),
          Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${r['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, color: ink)),
            Text('ID ${r['id']}  •  $n/$size${widget.game == 'Uno' ? '  •  ${unoName(r['mode'])}' : ''}', style: const TextStyle(color: muted, fontSize: 12)),
          ])),
          Btn(playing ? tr('Bermain', 'Playing') : tr('Masuk', 'Join'), kind: Kind.main, onTap: playing ? null : () => join(r)),
        ]));
  }

  Widget lobbyView() => Column(children: [
        Box(padding: const EdgeInsets.all(8), child: header('Room ${widget.game}', [Btn(tr('Buat Room', 'Create'), icon: Icons.add, kind: Kind.main, onTap: createRoom), infoButton()])),
        const SizedBox(height: 8),
        TextField(controller: search, keyboardType: TextInputType.number, onChanged: (_) => poll(), style: const TextStyle(color: ink, fontSize: 13), decoration: input(tr('Cari ID room', 'Search room ID'), Icons.search)),
        const SizedBox(height: 8),
        Expanded(
            child: rooms.isEmpty
                ? Center(child: Text(tr('Belum ada room', 'No rooms yet'), style: const TextStyle(color: muted)))
                : GridView.builder(
                    padding: const EdgeInsets.only(bottom: 4),
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 440, mainAxisExtent: 60, mainAxisSpacing: 8, crossAxisSpacing: 8),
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
    final Color color = widget.game == 'Ludo' ? ludoColors(room['size'])[i] : widget.game == 'Uno' ? unoLight[i % 4] : (i == 0 ? const Color(0xffdfe2ea) : const Color(0xff2b2f40));
    Widget body;
    if (p == null) {
      body = Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.person_add_alt, size: 34, color: muted),
        const SizedBox(height: 6),
        Text(tr('Kosong', 'Empty'), style: const TextStyle(color: muted, fontSize: 12)),
        const SizedBox(height: 8),
        if (host) Btn('+ Bot', onTap: () => send({'a': 'bot'})),
      ]);
    } else {
      final bool isHost = p['id'] == room['host'];
      body = Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        avatar(p, 27, color),
        const SizedBox(height: 6),
        Text('${p['user']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, color: ink, fontSize: 13)),
        Text(isHost ? 'Host • LV ${p['level']}' : p['bot'] ? 'Bot' : 'LV ${p['level']}', style: const TextStyle(color: muted, fontSize: 11)),
        const SizedBox(height: 4),
        if (host && p['bot']) Btn(tr('Hapus', 'Remove'), kind: Kind.danger, onTap: () => send({'a': 'unbot', 'id': p['id']})),
      ]);
    }
    return withBubble(
        width: 104,
        height: 152,
        message: p == null ? null : said(p['id']),
        arah: Arah.dalam,
        child: Box(
            padding: const EdgeInsets.all(5),
            child: Column(children: [
              Container(height: 5, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(5))),
              Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: 90, height: 150, child: body))),
            ])));
  }

  Future<void> inviteFriends() async {
    final r = await widget.api('/friends/online', {});
    if (!mounted) return;
    if (r?['friends'] == null) return toast(r?['error'] ?? tr('Server tidak tersambung', 'Cannot reach server'));
    final List list = r!['friends'];
    final sent = <String>{};
    await popup(context,
        title: tr('Undang Teman', 'Invite Friends'),
        width: 400,
        builder: (c) => StatefulBuilder(
            builder: (c, set) => list.isEmpty
                ? Padding(padding: const EdgeInsets.all(12), child: Text(tr('Belum ada teman. Tambah dulu dari menu Teman.', 'No friends yet. Add some first.'), textAlign: TextAlign.center, style: const TextStyle(color: muted)))
                : Column(mainAxisSize: MainAxisSize.min, children: [
                    for (final Map f in list)
                      Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(children: [
                            Icon(Icons.circle, size: 10, color: f['online'] ? good : line),
                            const SizedBox(width: 8),
                            Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${f['user']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ink, fontWeight: FontWeight.w800)),
                              Text('LV ${f['level']}  •  ${f['playing'] ? tr('Sedang bermain', 'In game') : f['online'] ? 'Online' : 'Offline'}', style: const TextStyle(color: muted, fontSize: 11)),
                            ])),
                            Btn(sent.contains(f['id']) ? tr('Terkirim', 'Sent') : tr('Undang', 'Invite'),
                                kind: Kind.main,
                                onTap: !f['online'] || f['playing'] || sent.contains(f['id'])
                                    ? null
                                    : () async {
                                        final res = await widget.api('/chess/act', {'a': 'invite', 'id': f['id']});
                                        if (!mounted || !c.mounted) return;
                                        if (res == null || res['error'] != null) return toast(res?['error'] ?? tr('Server tidak tersambung', 'Cannot reach server'));
                                        set(() => sent.add(f['id']));
                                      }),
                          ])),
                  ])));
  }

  /// Pembuat room bisa ganti mode Uno dan jumlah pemain.
  Widget setupBar(Map room) {
    final host = room['host'] == myId;
    final String mode = '${room['mode'] ?? 'klasik'}';
    final int size = room['size'];
    final info = unoModes[mode] ?? unoModes['klasik']!;
    final int min = widget.game == 'Uno' ? info[1] as int : 2, max = widget.game == 'Uno' ? info[2] as int : 4;
    return SizedBox(
        height: 42,
        child: Center(
            child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (widget.game == 'Uno')
                    for (final m in unoModes.keys)
                      if (host || m == mode) Padding(padding: const EdgeInsets.only(right: 5), child: Btn(unoName(m), kind: m == mode ? Kind.main : Kind.plain, onTap: host ? () => send({'a': 'setup', 'mode': m}) : null)),
                  if (widget.game == 'Domino Gaple')
                    for (final m in ['single', 'partner'])
                      Padding(padding: const EdgeInsets.only(right: 5), child: Btn(m == 'single' ? 'Single' : 'Partner', kind: (mode == 'partner') == (m == 'partner') ? Kind.main : Kind.plain, onTap: host ? () => send({'a': 'setup', 'mode': m}) : null)),
                  if (host && widget.game != 'Domino Gaple') stepper(size, min, max, (v) => send({'a': 'setup', 'size': v})),
                ]))));
  }

  /// Room partner: dua kolom tim. Ketuk pemain / tempat kosong di kolom seberang untuk pindah.
  Widget columns(Map room) {
    final List players = room['players'];
    final Map team = room['team'];
    final int mine = team[myId] ?? 0;
    return Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (var t = 0; t < 2; t++)
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(children: [
              pill(Icons.group, 'Tim ${t == 0 ? 'A' : 'B'}'),
              const SizedBox(height: 6),
              Row(children: [
                for (final p in players.where((p) => team[p['id']] == t))
                  GestureDetector(onTap: t != mine ? () => send({'a': 'team', 'id': p['id']}) : null, child: slot(room, players.indexOf(p))),
                for (var k = players.where((p) => team[p['id']] == t).length; k < 2; k++)
                  Column(children: [
                    slot(room, players.length),
                    if (t != mine) Btn(tr('Pindah ke sini', 'Move here'), onTap: () => send({'a': 'team'})),
                  ]),
              ]),
            ])),
    ]);
  }

  Widget roomView() {
    final Map room = s!['room'];
    final List players = room['players'];
    final host = room['host'] == myId, full = players.length >= room['size'];
    return Stack(children: [
      Positioned.fill(
          child: Column(children: [
        Box(padding: const EdgeInsets.all(8), child: header('${room['name']}', [pill(room['lock'] ? Icons.lock_outline : Icons.lock_open, 'ID ${room['id']}'), const SizedBox(width: 4), chatButton(), infoButton()])),
        if (widget.game != 'Catur') Padding(padding: const EdgeInsets.only(top: 6), child: setupBar(room)),
        Expanded(child: Center(child: SingleChildScrollView(child: widget.game == 'Domino Gaple' && room['mode'] == 'partner' ? columns(room) : Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [for (var i = 0; i < room['size']; i++) slot(room, i)])))),
        Row(children: [
          Expanded(child: Btn(tr('Keluar', 'Leave'), icon: Icons.logout, kind: Kind.danger, onTap: goBack)),
          const SizedBox(width: 8),
          Expanded(child: Btn(tr('Undang', 'Invite'), icon: Icons.person_add_alt, onTap: inviteFriends)),
          const SizedBox(width: 8),
          Expanded(
              child: host
                  ? Btn(tr('Mulai', 'Start'), icon: Icons.play_arrow, kind: Kind.main, onTap: full ? () => send({'a': 'start'}) : null)
                  : Btn(tr('Menunggu host', 'Waiting for host'), onTap: null)),
        ]),
      ])),
      if (chatOpen) ...chatPanel(room),
    ]);
  }

  // ---------- bagian game yang dipakai bersama ----------
  /// Pesan terbaru pemain (untuk gelembung di samping profilnya).
  Map? said(Object? id) {
    Map? last;
    for (final Map m in s!['room']['chat']) {
      if (m['id'] == id && m['ago'] < 4000) last = m;
    }
    return last;
  }

  /// Profil mendatar di samping tempat main (Catur & Ludo).
  Widget seat(Map p, {required bool turn, required Color color, required String info, required Arah arah}) => withBubble(
      width: 136,
      height: 52,
      message: said(p['id']),
      arah: arah,
      child: Box(
          active: turn ? accent : null,
          padding: const EdgeInsets.all(5),
          child: Row(children: [
            avatar(p, 15, color),
            const SizedBox(width: 6),
            Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${p['user']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: ink)),
              Text(info, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: muted)),
            ])),
          ])));

  Widget chatButton() {
    final List messages = s!['room']['chat'];
    if (chatOpen && messages.isNotEmpty) seenChat = messages.last['n'];
    final fresh = messages.where((m) => m['n'] > seenChat && m['id'] != myId && m['id'] != '').length;
    return IconBtn(chatOpen ? Icons.speaker_notes_off_outlined : Icons.chat_bubble_outline, badge: chatOpen ? 0 : fresh, onTap: () => setState(() => chatOpen = !chatOpen));
  }

  Widget infoButton() => IconBtn(Icons.priority_high, color: accent, onTap: () => showRules(context, widget.tr, widget.game, '${s?['room']?['mode'] ?? 'klasik'}'));

  /// Tombol game, selalu di pojok kanan atas.
  Widget toolbar([List<Widget> extra = const []]) => Row(mainAxisSize: MainAxisSize.min, children: [if (!widget.local) ...[...extra, chatButton(), infoButton()], IconBtn(Icons.logout, color: danger, onTap: goBack)]);

  /// Kolom pesan di kanan, disembunyikan sampai tombol chat ditekan.
  List<Widget> chatPanel(Map room) => [
        Positioned.fill(child: GestureDetector(onTap: () => setState(() => chatOpen = false), child: Container(color: const Color(0x33101425)))),
        Positioned(
            top: 0,
            bottom: 0,
            right: 0,
            width: 300,
            child: Box(
                padding: const EdgeInsets.all(8),
                child: Column(children: [
                  Row(children: [
                    const Expanded(child: Text('Chat', style: TextStyle(color: ink, fontWeight: FontWeight.w800))),
                    GestureDetector(onTap: () => setState(() => chatOpen = false), child: const Icon(Icons.close, color: muted)),
                  ]),
                  Expanded(child: chat(room)),
                ]))),
      ];

  Widget gameView() {
    final Map game = s!['game'], room = s!['room'];
    final Map? over = game['over'];
    final key = ValueKey(game['round']);
    return Stack(children: [
      Positioned.fill(child: game['kind'] == 'Ludo' ? LudoView(key: key, page: this) : game['kind'] == 'Uno' ? UnoView(key: key, page: this) : game['kind'] == 'Domino Gaple' ? DominoView(key: key, page: this) : ChessView(key: key, page: this)),
      // chat menumpang di kanan supaya papan tidak mengecil
      if (chatOpen) ...chatPanel(room),
      if (over != null) result(game, room, over),
    ]);
  }

  Widget result(Map game, Map room, Map over) {
    final byId = game['kind'] != 'Catur'; // Ludo & Uno: pemenang berupa id pemain
    final win = byId ? over['winner'] == myId : over['winner'] == game['you'];
    final draw = over['winner'] == '';
    String title = draw ? tr('Seri', 'Draw') : win ? tr('Kamu Menang', 'You Win') : tr('Kamu Kalah', 'You Lose');
    String reason = '${over['reason']}';
    if (byId && !win) {
      final w = (room['players'] as List).where((p) => p['id'] == over['winner']);
      if (w.isNotEmpty) reason = '${w.first['user']} ${tr('juara', 'wins')}';
    }
    if (widget.local) {
      title = '${over['title']}';
      reason = '${over['reason']}';
    }
    return Positioned.fill(
        child: TweenAnimationBuilder<double>(
            key: ValueKey('over${game['round']}'),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 1700),
            builder: (_, t, child) {
              // tunggu sebentar supaya langkah terakhir kelihatan
              final v = ((t - 0.55) / 0.45).clamp(0.0, 1.0).toDouble();
              if (v == 0) return const SizedBox();
              return Container(color: const Color(0xff101425).withOpacity(0.55 * v), child: Transform.scale(scale: Curves.easeOutBack.transform(v), child: child));
            },
            child: Stack(children: [
              if (win) const Positioned.fill(child: IgnorePointer(child: _Confetti())),
              Center(
                  child: SizedBox(
                      width: 340,
                      child: Box(
                          padding: const EdgeInsets.all(16),
                          child: SingleChildScrollView(
                              child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(draw ? Icons.handshake_outlined : win ? Icons.emoji_events : Icons.sentiment_dissatisfied_outlined, size: 58, color: win ? const Color(0xffe0a100) : muted),
                            const SizedBox(height: 4),
                            Text(title, style: const TextStyle(color: ink, fontSize: 24, fontWeight: FontWeight.w900)),
                            Text(reason, style: const TextStyle(color: muted)),
                            const SizedBox(height: 16),
                            Row(children: [
                              Expanded(child: Btn(tr('Keluar', 'Leave'), kind: Kind.danger, onTap: () => send({'a': 'leave'}))),
                              const SizedBox(width: 10),
                              Expanded(
                                  child: widget.quick
                                      ? Btn(tr('Main Lagi', 'Play Again'), kind: Kind.main, onTap: () => send({'a': 'quick'}))
                                      : Btn(tr('Lanjut', 'Continue'), kind: Kind.main, onTap: () => send({'a': 'back'}))),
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
          CircularProgressIndicator(color: accent),
          const SizedBox(height: 14),
          Btn(tr('Kembali', 'Back'), onTap: exit),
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
              if (offline) const Positioned(top: 0, right: 0, child: Icon(Icons.wifi_off, color: danger)),
            ])));
  }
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
