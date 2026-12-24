import 'dart:math';
import 'package:flutter/material.dart';
import 'domino.dart';
import 'game.dart';
import 'main.dart';
import 'rules.dart';
import 'table.dart';
import 'ui.dart';

const unoLight = [Color(0xffe53945), Color(0xfff2b200), Color(0xff27a34a), Color(0xff1e74d8)];
const unoDark = [Color(0xffe0408a), Color(0xff009c9c), Color(0xffee7314), Color(0xff7b3fbf)];
const _lightNames = ['Merah', 'Kuning', 'Hijau', 'Biru'];
const _darkNames = ['Pink', 'Teal', 'Oranye', 'Ungu'];
const _black = Color(0xff17171f);

/// Satu kartu Uno, digambar sendiri.
class UnoCard extends StatelessWidget {
  final int c, side;
  final String v;
  final double w;
  const UnoCard({super.key, required this.c, required this.v, required this.side, required this.w});

  Widget symbol(Color color) {
    const texts = {'d1': '+1', 'd2': '+2', 'd4': '+4', 'd5': '+5', 'w2': '+2', 'w4': '+4', 'wcolor': '+?', 'wr4': '+4', 'w6': '+6', 'w10': '+10', 'wtarget': '+2', 'wskip2': 'x2'};
    const icons = <String, IconData>{
      'skip': Icons.block,
      'wskip': Icons.block,
      'wskip2': Icons.block,
      'rev': Icons.sync,
      'wrev': Icons.sync,
      'wr4': Icons.sync,
      'skipall': Icons.fast_forward_rounded,
      'flip': Icons.flip_camera_android,
      'discard': Icons.layers_clear,
      'roulette': Icons.casino,
      'wtarget': Icons.gps_fixed,
      'wswap': Icons.swap_horiz,
    };
    final icon = icons[v];
    final text = texts[v] ?? (RegExp(r'^\d$').hasMatch(v) ? v : null);
    final size = w * (icon != null && text != null ? 0.32 : 0.48);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (icon != null) Icon(icon, size: size, color: color, shadows: const [Shadow(color: Colors.black45, offset: Offset(1, 1))]),
      if (text != null) Text(text, style: TextStyle(fontSize: size, height: 1, color: color, fontWeight: FontWeight.w900, shadows: const [Shadow(color: Colors.black45, offset: Offset(1, 1))])),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final palette = side == 1 ? unoDark : unoLight;
    final wild = c == 4;
    final color = wild ? _black : palette[c];
    final corner = Transform.scale(scale: 0.45, child: symbol(Colors.white));
    return Container(
        width: w,
        height: w * 1.48,
        padding: EdgeInsets.all(w * 0.06),
        decoration: BoxDecoration(color: side == 1 ? _black : Colors.white, borderRadius: BorderRadius.circular(w * 0.16), boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 5, offset: Offset(0, 3))]),
        child: ClipRRect(
            borderRadius: BorderRadius.circular(w * 0.11),
            child: ColoredBox(
                color: color,
                child: Stack(children: [
                  Positioned.fill(child: CustomPaint(painter: _OvalPainter(wild ? palette : null))),
                  Center(child: symbol(wild ? Colors.white : color)),
                  Positioned(top: -w * 0.04, left: -w * 0.02, child: corner),
                  Positioned(bottom: -w * 0.04, right: -w * 0.02, child: RotatedBox(quarterTurns: 2, child: corner)),
                ]))));
  }
}

class _OvalPainter extends CustomPainter {
  final List<Color>? wheel;
  _OvalPainter(this.wheel);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(0.55);
    final r = Rect.fromCenter(center: Offset.zero, width: size.width * 0.66, height: size.height * 0.84);
    final w = wheel;
    if (w == null) {
      canvas.drawOval(r, Paint()..color = Colors.white);
    } else {
      for (var i = 0; i < 4; i++) {
        canvas.drawArc(r, i * pi / 2, pi / 2, true, Paint()..color = w[i]);
      }
    }
  }

  @override
  bool shouldRepaint(_OvalPainter old) => old.wheel != wheel;
}

/// Punggung kartu
class UnoBack extends StatelessWidget {
  final double w;
  const UnoBack({super.key, required this.w});
  @override
  Widget build(BuildContext context) => Container(
      width: w,
      height: w * 1.48,
      padding: EdgeInsets.all(w * 0.06),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(w * 0.16), boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 5, offset: Offset(0, 3))]),
      child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(color: _black, borderRadius: BorderRadius.circular(w * 0.11)),
          child: Transform.rotate(
              angle: -0.45,
              child: Container(
                  padding: EdgeInsets.symmetric(horizontal: w * 0.06),
                  decoration: BoxDecoration(color: const Color(0xffd8232f), borderRadius: BorderRadius.circular(w)),
                  child: Text('UNO', style: TextStyle(color: const Color(0xffffd54a), fontSize: w * 0.28, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic))))));
}

/// Layar permainan Uno: lawan di kiri, atas, kanan; kita di bawah.
class UnoView extends StatefulWidget {
  final GamePageState page;
  const UnoView({super.key, required this.page});
  @override
  State<UnoView> createState() => _UnoViewState();
}

class _UnoViewState extends State<UnoView> with SingleTickerProviderStateMixin {
  late final AnimationController loop = AnimationController(vsync: this, duration: const Duration(seconds: 8))..repeat();
  int lastFx = 0, serial = 0, bannerId = 0, playId = 0;
  String banner = '';
  final Map<int, List> flying = {}; // [jenis, pemain, kartu, urutan]
  Map? picking; // kartu yang sedang menunggu pilihan warna / target
  int? picked; // warna yang sudah dipilih
  List stack = []; // id kartu angka sama yang akan ditumpuk, urut dari bawah
  Object? dragging; // id kartu yang sedang digeser

  final Map<int, List> tags = {}; // pemain: [nomor, teks] tanda di atas profil
  GamePageState get page => widget.page;
  String tr(String id, String en) => page.tr(id, en);

  @override
  void initState() {
    super.initState();
    for (final Map e in page.s!['game']['fx']) {
      lastFx = max(lastFx, e['n'] as int);
    }
  }

  @override
  void didUpdateWidget(UnoView old) {
    super.didUpdateWidget(old);
    final Map? game = page.s?['game'];
    if (game == null || game['kind'] != 'Uno') return;
    for (final Map e in game['fx']) {
      if ((e['n'] as int) <= lastFx) continue;
      lastFx = e['n'];
      react(game, e);
    }
    if (stack.isNotEmpty && (game['turn'] != game['you'] || !(game['hand'] as List).any((c) => c['id'] == stack.first && c['ok'] == true))) {
      stack = [];
    }
    stack.removeWhere((id) => !(game['hand'] as List).any((c) => c['id'] == id));
    if (dragging != null && !(game['hand'] as List).any((c) => c['id'] == dragging)) dragging = null;
    final p = picking;
    if (p != null && (game['turn'] != game['you'] || !(game['hand'] as List).any((c) => c['id'] == p['id']))) {
      picking = null;
      picked = null;
    }
  }

  @override
  void dispose() {
    loop.dispose();
    super.dispose();
  }

  Map playerAt(Map game, int i) {
    final id = game['seats'][i];
    for (final Map p in page.s!['room']['players']) {
      if (p['id'] == id) return p;
    }
    return {'id': id, 'user': '?', 'pv': '', 'bot': false};
  }

  void react(Map game, Map e) {
    final int p = e['p'];
    String name(int i) => '${playerAt(game, i)['user']}';
    String? text;
    if (e['t'] == 'draw') tags[p] = [e['n'], '${tr('AMBIL', 'DRAW')} ${e['k']}'];
    if (e['t'] == 'skip') tags[p] = [e['n'], tr('LEWAT', 'SKIPPED')];
    switch (e['t']) {
      case 'play':
        playId = e['n'];
        flying[serial++] = ['play', p, e['card'], 0];
        final String v = e['card'][1];
        const plus = {'d1': '+1', 'd2': '+2', 'd4': '+4', 'd5': '+5', 'w2': '+2', 'w4': '+4', 'wr4': '+4', 'w6': '+6', 'w10': '+10'};
        text = plus[v];
        if (v == 'wcolor') text = 'DRAW COLOR!';
        break;
      case 'draw':
        for (var i = 0; i < min(e['k'] as int, 6); i++) {
          flying[serial++] = ['draw', p, null, i];
        }
        break;
      case 'skip':
        text = '${name(p)} SKIP!';
        break;
      case 'skipall':
        text = 'SKIP SEMUA!';
        break;
      case 'rev':
        text = 'REVERSE!';
        break;
      case 'flip':
        text = 'FLIP!';
        break;
      case 'uno':
        text = '${name(p)}: UNO!';
        break;
      case 'catch':
        text = '${name(p)} ${tr('tertangkap', 'caught')} +2';
        break;
      case 'swap':
        text = '${name(p)} ⇄ ${name(e['to'])}';
        break;
      case 'pass0':
        text = tr('Semua tangan digeser!', 'Hands passed!');
        break;
      case 'mercy':
        text = '${name(p)} ${tr('tersingkir!', 'is out!')}';
        break;
      case 'caught':
        text = tr('Bluff ketahuan!', 'Bluff caught!');
        break;
      case 'fair':
        text = tr('Tantangan gagal!', 'Challenge failed!');
        break;
      case 'shuffle':
        text = tr('Kartu dikocok ulang', 'Deck reshuffled');
        break;
    }
    if (text != null) {
      banner = text;
      bannerId++;
    }
  }

  void play(int id, [int? color, int? target]) {
    setState(() {
      picking = null;
      picked = null;
    });
    page.send({'a': 'u_play', 'i': id, 'color': color, 'p': target});
  }

  /// Kartu angka yang boleh ditumpuk. Hanya aktif kalau server mengirim 'multi'.
  bool stackable(Map game, Map card) {
    final String v = card['v'];
    if (game['multi'] != true || game['phase'] == 'drawn' || game['phase'] == 'stack') return false;
    if (game['mode'] == 'nomercy' && (v == '0' || v == '7')) return false;
    return RegExp(r'^\d$').hasMatch(v) && (game['hand'] as List).where((c) => c['v'] == v).length > 1;
  }

  /// Kartu ini kembaran dari kartu yang sedang dipilih.
  bool twin(Map game, Map card) => stack.isNotEmpty && (game['hand'] as List).any((c) => c['id'] == stack.first && c['v'] == card['v']);

  /// Ketuk hanya untuk memilih kartu angka kembar yang mau ditumpuk.
  void tapCard(Map game, Map card) {
    if (game['turn'] != game['you']) return;
    clickSound?.call();
    setState(() {
      if (twin(game, card) && card['id'] != stack.first) {
        stack.contains(card['id']) ? stack.remove(card['id']) : stack.add(card['id']);
      } else if (stack.isEmpty && card['ok'] == true && stackable(game, card)) {
        stack = [card['id']];
      } else {
        stack = [];
      }
    });
  }

  /// Kartu digeser ke meja.
  void playCard(Map game, Map card) {
    if (game['turn'] != game['you']) return;
    clickSound?.call();
    if (twin(game, card)) {
      final first = stack.first, more = stack.sublist(1);
      setState(() => stack = []);
      page.send({'a': 'u_play', 'i': first, 'more': more});
      return;
    }
    if (stack.isNotEmpty) setState(() => stack = []);
    if (card['ok'] != true) return;
    final target = card['target'] == true && (game['hand'] as List).length > 1;
    if (card['color'] == true || target) {
      setState(() {
        picking = {'id': card['id'], 'color': card['color'] == true, 'target': target};
        picked = null;
      });
    } else {
      play(card['id']);
    }
  }

  Widget handCard(Map game, Map card, bool mine, int side, double cw) {
    final bool isTwin = twin(game, card), can = mine && (card['ok'] == true || isTwin);
    final radius = BorderRadius.circular(cw * 0.16);
    final face = TweenAnimationBuilder<double>(
        key: ValueKey(side),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
        builder: (_, t, child) => Transform(alignment: Alignment.center, transform: Matrix4.identity()..translate(0.0, 30 * (1 - t))..rotateY((1 - t) * pi / 2), child: child),
        child: Container(
            foregroundDecoration: BoxDecoration(borderRadius: radius, color: mine && !can ? const Color(0x77000000) : null, border: isTwin ? Border.all(color: const Color(0xffffc21a), width: 3.5) : null),
            child: Stack(children: [
              UnoCard(c: card['c'], v: card['v'], side: side, w: cw),
              if (stack.contains(card['id']))
                Positioned(top: 4, right: 4, child: CircleAvatar(radius: 9, backgroundColor: const Color(0xffffc21a), child: Text('${stack.indexOf(card['id']) + 1}', style: const TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w900)))),
            ])));
    return Draggable<Map>(
        data: card,
        affinity: Axis.vertical, // geser ke atas = main, geser samping = gulir kartu
        maxSimultaneousDrags: can ? 1 : 0,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        onDragStarted: () => setState(() => dragging = card['id']),
        onDragEnd: (_) {
          if (mounted) setState(() => dragging = null);
        },
        feedback: FractionalTranslation(translation: const Offset(-0.5, -0.85), child: Material(type: MaterialType.transparency, child: UnoCard(c: card['c'], v: card['v'], side: side, w: cw * 1.12))),
        childWhenDragging: Opacity(opacity: 0.2, child: face),
        child: GestureDetector(onTap: () => tapCard(game, card), child: face));
  }

  /// Posisi kursi lawan, searah jarum jam mulai dari kiri kita.
  List<List> seatSpots(int m, double W, double H, double sh) {
    const plan = {1: [0, 1], 2: [1, 0], 3: [1, 1], 4: [1, 2], 5: [1, 3], 6: [2, 2], 7: [2, 3], 8: [2, 4], 9: [2, 5]};
    final int side = plan[m]![0], top = plan[m]![1];
    const lx = 108.0;
    final span = W - lx - 148;
    final double tw = top == 0 ? 100 : min(100.0, span / top);
    final ys = side == 1 ? [max(44.0, (H - sh) / 2 - 8)] : [46.0 + sh, 44.0];
    return [
      for (var i = 0; i < side; i++) [Rect.fromLTWH(0, ys[i], 100, sh), Arah.kanan],
      for (var i = 0; i < top; i++) [Rect.fromLTWH(lx + span * (i + 0.5) / top - tw / 2, 0, tw, sh), Arah.bawah],
      for (var i = 0; i < side; i++) [Rect.fromLTWH(W - 100, ys[side - 1 - i], 100, sh), Arah.kiri],
    ];
  }

  Widget seatWidget(Map game, int i, Rect r, Arah arah) {
    final Map p = playerAt(game, i);
    final bool turn = game['turn'] == i && game['over'] == null, out = game['out'][i], catchable = (game['catchable'] as List).contains(i);
    final int count = game['counts'][i];
    final List? backs = game['backs'] == null ? null : game['backs'][i];
    final body = Opacity(
        opacity: out ? 0.45 : 1,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
              height: 20,
              child: tags[i] == null
                  ? null
                  : TweenAnimationBuilder<double>(
                      key: ValueKey('tag${tags[i]![0]}'),
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 2500),
                      builder: (_, t, child) => Opacity(opacity: t < 1 ? 1 : 0, child: child),
                      child: FittedBox(child: actionTag(tags[i]![0], tags[i]![1])))),
          Stack(clipBehavior: Clip.none, children: [
            AnimatedScale(scale: turn ? 1.15 : 1, duration: const Duration(milliseconds: 250), child: page.avatar(p, 22, turn ? const Color(0xffffc21a) : Colors.white)),
            Positioned(
                right: -14,
                bottom: -2,
                child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(color: count == 1 ? danger : _black, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white)),
                    child: Text(out ? 'X' : '$count', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)))),
          ]),
          const SizedBox(height: 3),
          if (catchable)
            GestureDetector(
                onTap: () {
                  clickSound?.call();
                  page.send({'a': 'u_catch', 'p': i});
                },
                child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    decoration: BoxDecoration(color: danger, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white, width: 1.5)),
                    child: Text(tr('TANGKAP!', 'CATCH!'), style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900))))
          else
            namePlate('${p['user']}', turn),
          // kipas kartu lawan
          if (backs == null && i != game['you'])
            Padding(
                padding: const EdgeInsets.only(top: 3),
                child: SizedBox(
                    width: 20 + 11.0 * (min(count, 7) - 1).clamp(0, 6),
                    height: 34,
                    child: Stack(children: [
                      for (var k = 0; k < min(count, 7); k++) Positioned(left: k * 11.0, child: Transform.rotate(angle: (k - (min(count, 7) - 1) / 2) * 0.09, child: const UnoBack(w: 20))),
                    ]))),
          // mode Flip: sisi belakang kartu lawan kelihatan
          if (backs != null && backs.isNotEmpty && i != game['you']) backRow(backs, 1 - (game['side'] as int)),
        ]));
    return Positioned.fromRect(rect: r, child: withBubble(width: r.width, height: r.height, message: page.said(p['id']), arah: arah, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.topCenter, child: SizedBox(width: 100, child: body))));
  }

  /// Kartu lawan di mode Flip, ditumpuk sebagian supaya tetap besar.
  Widget backRow(List backs, int side) {
    const w = 22.0;
    final int n = min(backs.length, 8);
    final double step = n < 2 ? 0 : min(w + 1, (96 - w) / (n - 1));
    return SizedBox(
        width: w + step * (n - 1),
        height: w * 1.48,
        child: Stack(children: [
          for (var k = 0; k < n; k++) Positioned(left: k * step, child: UnoCard(c: backs[k][0], v: backs[k][1], side: side, w: w)),
        ]));
  }

  Widget overlay(Widget child) => Positioned.fill(child: Container(color: const Color(0x99101425), alignment: Alignment.center, child: SingleChildScrollView(child: SizedBox(width: 340, child: Box(child: child)))));

  Widget colorPicker(Map game, void Function(int) pick, {VoidCallback? cancel}) {
    final dark = game['side'] == 1;
    return overlay(Column(mainAxisSize: MainAxisSize.min, children: [
      Text(tr('Pilih warna', 'Pick a colour'), style: const TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 16)),
      const SizedBox(height: 10),
      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        for (var i = 0; i < 4; i++)
          GestureDetector(
              onTap: () {
                clickSound?.call();
                pick(i);
              },
              child: Container(
                  width: 68,
                  height: 68,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: (dark ? unoDark : unoLight)[i], borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white, width: 3)),
                  child: Text((dark ? _darkNames : _lightNames)[i], style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900)))),
      ]),
      if (cancel != null) Padding(padding: const EdgeInsets.only(top: 10), child: Btn(tr('Batal', 'Cancel'), onTap: cancel)),
    ]));
  }

  Widget targetPicker(Map game, void Function(int) pick, VoidCallback cancel) => overlay(Column(mainAxisSize: MainAxisSize.min, children: [
        Text(tr('Pilih pemain', 'Pick a player'), style: const TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
          for (var i = 0; i < (game['seats'] as List).length; i++)
            if (i != game['you'] && game['out'][i] != true) Btn('${playerAt(game, i)['user']} (${game['counts'][i]})', onTap: () => pick(i)),
        ]),
        const SizedBox(height: 10),
        Btn(tr('Batal', 'Cancel'), kind: Kind.danger, onTap: cancel),
      ]));

  @override
  Widget build(BuildContext context) {
    // layar lama masih sempat digambar saat berpindah
    final Map? game = page.s?['game'];
    if (game == null || game['kind'] != 'Uno') return const SizedBox();
    final int you = game['you'], turn = game['turn'], side = game['side'], n = (game['seats'] as List).length;
    final List hand = game['hand'];
    final String phase = game['phase'];
    final bool mine = turn == you && game['over'] == null, dark = side == 1, allWild = game['mode'] == 'allwild';
    final int color = game['color'];

    String status;
    if (game['over'] != null) {
      status = tr('Selesai', 'Finished');
    } else if (phase == 'stack') {
      status = mine ? tr('Balas atau ambil +${game['pending']}', 'Stack or draw +${game['pending']}') : '+${game['pending']}';
    } else if (mine) {
      status = stack.isNotEmpty
          ? tr('Pilih kartu emas, lalu geser ke atas', 'Pick gold cards, then swipe up')
          : phase == 'drawn'
              ? tr('Geser kartu barumu ke atas', 'Swipe your new card up')
              : tr('Giliran kamu • geser kartu ke atas', 'Your turn • swipe a card up');
    } else {
      status = '${tr('Giliran', 'Turn:')} ${playerAt(game, turn)['user']}';
    }

    return LayoutBuilder(builder: (_, box) {
      final W = box.maxWidth, H = box.maxHeight;
      final double sh = game['backs'] == null ? 112 : 120;
      final spots = seatSpots(n - 1, W, H, sh);
      final double cw = (H * 0.19).clamp(58.0, 72.0).toDouble(); // lebar kartu
      final meRect = Rect.fromLTWH(0, H - 86, 100, 84);
      final center = Offset(W / 2, max(sh + 68, (H - 30) / 2));
      final deckAt = center + Offset(-cw / 2 - 8, 0), pileAt = center + Offset(cw / 2 + 8, 0);
      final seatAt = <int, Offset>{you: Offset(W / 2, H - 45)};
      for (var k = 1; k < n; k++) {
        seatAt[(you + k) % n] = (spots[k - 1][0] as Rect).center;
      }

      // kartu di tangan: makin banyak makin rapat, kalau tetap tidak muat bisa digeser
      final handSpace = max(cw, W - 208);
      final double step = hand.length < 2 ? 0 : ((handSpace - cw) / (hand.length - 1)).clamp(cw * 0.46, cw + 4).toDouble();
      final handWidth = cw + step * max(0, hand.length - 1);

      return Container(decoration: gameBg, child: Stack(clipBehavior: Clip.none, children: [
        // meja
        Positioned(
            left: 46,
            right: 46,
            top: 34,
            bottom: 52,
            child: AnimatedContainer(
                duration: const Duration(milliseconds: 700),
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(120),
                    gradient: RadialGradient(radius: 1.1, colors: dark ? const [Color(0xff3d2560), Color(0xff170d28)] : const [Color(0xff237a52), Color(0xff0f4a32)]),
                    border: Border.all(color: const Color(0x33ffffff), width: 2)))),
        // arah giliran
        Positioned(
            left: center.dx - 100,
            top: center.dy - 100,
            width: 200,
            height: 200,
            child: IgnorePointer(
                child: AnimatedBuilder(
                    animation: loop,
                    builder: (_, child) => Transform.rotate(angle: loop.value * 2 * pi * (game['dir'] as int), child: child),
                    child: Icon(game['dir'] == 1 ? Icons.rotate_right : Icons.rotate_left, size: 190, color: const Color(0x22ffffff))))),
        // tumpukan ambil
        Positioned(
            left: deckAt.dx - cw / 2,
            top: deckAt.dy - cw * 0.74,
            child: GestureDetector(
                onTap: game['canDraw'] == true ? () => page.send({'a': 'u_draw'}) : null,
                child: Column(children: [
                  Stack(clipBehavior: Clip.none, children: [
                    Padding(padding: const EdgeInsets.only(left: 4, top: 4), child: UnoBack(w: cw)),
                    UnoBack(w: cw),
                  ]),
                  Text('${game['deck']}', style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w800)),
                ]))),
        // kartu buangan + warna aktif
        Positioned(
            left: pileAt.dx - cw / 2,
            top: pileAt.dy - cw * 0.74,
            child: Column(children: [
              AnimatedSwitcher(
                  duration: const Duration(milliseconds: 420),
                  switchInCurve: Curves.easeOutBack,
                  transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
                  child: KeyedSubtree(key: ValueKey('$playId-$side'), child: Transform.rotate(angle: (playId % 7 - 3) * 0.035, child: UnoCard(c: game['top'][0], v: game['top'][1], side: side, w: cw)))),
              const SizedBox(height: 3),
              if (!allWild)
                AnimatedContainer(
                    duration: const Duration(milliseconds: 350),
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 1),
                    decoration: BoxDecoration(color: color < 4 ? (dark ? unoDark : unoLight)[color] : _black, borderRadius: BorderRadius.circular(9), border: Border.all(color: Colors.white, width: 1.5)),
                    child: Text(color < 4 ? (dark ? _darkNames : _lightNames)[color] : '?', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900))),
            ])),
        Positioned(
            left: 90,
            right: 90,
            top: center.dy - 68,
            child: IgnorePointer(child: Text(status, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black54, blurRadius: 4)])))),
        // info mode & waktu
        Positioned(
            left: 0,
            top: 0,
            child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: line)),
                child: Column(children: [
                  Text(unoName(game['mode']), style: const TextStyle(color: ink, fontSize: 10, fontWeight: FontWeight.w800)),
                  Text('${game['left']}', style: TextStyle(color: game['left'] <= 8 ? danger : accent, fontSize: 16, fontWeight: FontWeight.w900)),
                ]))),
        // tombol kartu di tangan
        Positioned(
            left: 104,
            right: 104,
            bottom: 0,
            height: cw * 1.48 + 18,
            child: Center(
                child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                        width: handWidth,
                        height: cw * 1.48 + 18,
                        child: Stack(children: [
                          for (var i = 0; i < hand.length; i++)
                            AnimatedPositioned(
                                key: ValueKey('h${hand[i]['id']}'),
                                duration: const Duration(milliseconds: 280),
                                curve: Curves.easeOutCubic,
                                left: i * step,
                                top: stack.contains(hand[i]['id']) ? 0 : twin(game, hand[i]) || (mine && hand[i]['ok'] == true) ? 6 : 18,
                                child: handCard(game, hand[i], mine, side, cw)),
                        ]))))),
        for (var k = 1; k < n; k++) seatWidget(game, (you + k) % n, spots[k - 1][0] as Rect, spots[k - 1][1] as Arah),
        seatWidget(game, you, meRect, Arah.kanan),
        // UNO! + ambil / lewati
        Positioned(
            right: 0,
            bottom: 2,
            width: 92,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AnimatedBuilder(
                  animation: loop,
                  builder: (_, child) => Transform.scale(scale: game['canUno'] == true ? 1 + 0.09 * sin(loop.value * pi * 20).abs() : 1, child: child),
                  child: GestureDetector(
                      onTap: game['canUno'] == true
                          ? () {
                              clickSound?.call();
                              page.send({'a': 'u_uno'});
                            }
                          : null,
                      child: Container(
                          width: 58,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: game['canUno'] == true ? const Color(0xffd8232f) : const Color(0xffa9aebc), borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white, width: 2.5)),
                          child: const Text('UNO!', style: TextStyle(color: Color(0xffffe066), fontSize: 15, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic))))),
              const SizedBox(height: 5),
              if (game['canPass'] == true)
                Btn(tr('Lewati', 'Pass'), onTap: () => page.send({'a': 'u_pass'}))
              else if (!allWild)
                Btn(phase == 'stack' && mine ? '${tr('Ambil', 'Draw')} ${game['pending']}' : tr('Ambil', 'Draw'), kind: Kind.main, onTap: game['canDraw'] == true ? () => page.send({'a': 'u_draw'}) : null),
            ])),
        Positioned(top: 0, right: 0, child: page.toolbar()),
        // kartu terbang
        for (final f in flying.entries) flight(f.key, f.value, seatAt, deckAt, pileAt, side),
        // tulisan besar
        if (banner.isNotEmpty)
          Positioned(
              left: 0,
              right: 0,
              top: center.dy - 24,
              child: IgnorePointer(
                  child: TweenAnimationBuilder<double>(
                      key: ValueKey(bannerId),
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 1500),
                      builder: (_, t, child) => Opacity(opacity: (t < 0.7 ? 1.0 : (1 - t) / 0.3).clamp(0.0, 1.0).toDouble(), child: Transform.scale(scale: Curves.elasticOut.transform((t * 2).clamp(0.0, 1.0).toDouble()), child: child)),
                      child: Text(banner, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xffffe066), fontSize: 30, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black, blurRadius: 8, offset: Offset(0, 3))]))))),
        if (picking != null && picking!['color'] == true && picked == null)
          colorPicker(game, (c) {
            if (picking!['target'] == true) {
              setState(() => picked = c);
            } else {
              play(picking!['id'], c);
            }
          }, cancel: () => setState(() => picking = null))
        else if (picking != null && picking!['target'] == true)
          targetPicker(game, (t) => play(picking!['id'], picked, t), () => setState(() {
                picking = null;
                picked = null;
              }))
        else if (mine && (phase == 'color' || phase == 'roulette'))
          colorPicker(game, (c) => page.send({'a': 'u_color', 'color': c}))
        else if (mine && phase == 'challenge')
          overlay(Column(mainAxisSize: MainAxisSize.min, children: [
            Text(tr('Kamu kena kartu ambil!', 'You got a draw card!'), style: const TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 16)),
            const SizedBox(height: 6),
            Text(tr('Tantang kalau kamu curiga lawan masih punya warna sebelumnya.', 'Challenge if you think they still held the previous colour.'), textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 12)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: Btn(tr('Terima', 'Accept'), kind: Kind.main, onTap: () => page.send({'a': 'u_accept'}))),
              const SizedBox(width: 10),
              Expanded(child: Btn(tr('Tantang', 'Challenge'), kind: Kind.danger, onTap: () => page.send({'a': 'u_challenge'}))),
            ]),
          ])),
        if (dragging != null)
          Positioned(
              left: 0,
              right: 0,
              top: 0,
              bottom: cw * 1.48 + 18,
              child: DragTarget<Map>(
                  onAcceptWithDetails: (d) => playCard(page.s!['game'], d.data),
                  builder: (_, over, __) => AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      margin: const EdgeInsets.fromLTRB(46, 34, 46, 4),
                      decoration: BoxDecoration(
                          color: over.isEmpty ? const Color(0x00ffffff) : const Color(0x22ffffff),
                          borderRadius: BorderRadius.circular(100),
                          border: Border.all(color: over.isEmpty ? const Color(0x55ffc21a) : const Color(0xffffc21a), width: 3))))),
      ]));
    });
  }

  Widget flight(int id, List f, Map<int, Offset> seatAt, Offset deck, Offset pile, int side) {
    final bool played = f[0] == 'play';
    final Offset seat = seatAt[f[1]] ?? pile;
    final from = played ? seat : deck, to = played ? pile : seat;
    final total = 480 + 90 * (f[3] as int);
    return TweenAnimationBuilder<double>(
        key: ValueKey('f$id'),
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: total),
        curve: Interval(90 * (f[3] as int) / total, 1, curve: Curves.easeInOutCubic),
        onEnd: () {
          if (mounted) setState(() => flying.remove(id));
        },
        builder: (_, t, child) {
          final at = Offset.lerp(from, to, t)!;
          return Positioned(left: at.dx - 24, top: at.dy - 36 - sin(pi * t) * 40, child: IgnorePointer(child: Opacity(opacity: t == 0 || t == 1 ? 0 : 1, child: Transform.rotate(angle: (1 - t) * (played ? 2 : -2), child: child))));
        },
        child: played ? UnoCard(c: f[2][0], v: f[2][1], side: f[2][2], w: 48) : const UnoBack(w: 48));
  }
}
