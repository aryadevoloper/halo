import 'package:flutter/material.dart';
import 'game.dart';
import 'main.dart';
import 'table.dart';
import 'ui.dart';

/// Balok domino 3D: tebal di bawah, permukaan gading, titik timbul.
class Tile extends StatelessWidget {
  final int a, b;
  final double w;
  final bool flat, back;
  const Tile(this.a, this.b, {super.key, this.w = 30, this.flat = false, this.back = false});

  Widget half(int n) {
    const spots = [<int>[], [4], [2, 6], [2, 4, 6], [0, 2, 6, 8], [0, 2, 4, 6, 8], [0, 2, 3, 5, 6, 8]];
    return SizedBox(
        width: w,
        height: w,
        child: GridView.count(crossAxisCount: 3, padding: EdgeInsets.all(w * 0.1), physics: const NeverScrollableScrollPhysics(), children: [
          for (var i = 0; i < 9; i++)
            Center(child: spots[n].contains(i) ? Container(width: w * 0.19, height: w * 0.19, decoration: BoxDecoration(shape: BoxShape.circle, color: n == 1 ? danger : const Color(0xff1b1d2a))) : null)
        ]));
  }

  @override
  Widget build(BuildContext context) {
    final line = Container(width: flat ? 1.5 : w * 0.8, height: flat ? w * 0.8 : 1.5, color: const Color(0x66000000));
    final parts = back ? [SizedBox(width: flat ? w * 2 : w, height: flat ? w : w * 2)] : [half(a), line, half(b)];
    return Container(
        margin: const EdgeInsets.all(0.5),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(w * 0.16),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: back ? const [Color(0xffd8232f), Color(0xff7d0f18)] : const [Color(0xffffffff), Color(0xffe9dfc4)]),
            boxShadow: [BoxShadow(color: const Color(0xff9c8a63), offset: Offset(0, w * 0.13)), BoxShadow(color: const Color(0x66000000), blurRadius: 6, offset: Offset(0, w * 0.22))]),
        child: flat ? Row(mainAxisSize: MainAxisSize.min, children: parts) : Column(mainAxisSize: MainAxisSize.min, children: parts));
  }
}

/// Latar meja ala game, dipakai Domino & Uno.
const gameBg = BoxDecoration(borderRadius: BorderRadius.all(Radius.circular(18)), gradient: RadialGradient(radius: 1.2, colors: [Color(0xff24507a), Color(0xff0b1830)]));

Widget namePlate(String text, bool turn) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
    decoration: BoxDecoration(color: turn ? const Color(0xffffc21a) : const Color(0xdd0b1024), borderRadius: BorderRadius.circular(9), border: Border.all(color: const Color(0xffd9b978))),
    child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: turn ? const Color(0xff2b2416) : const Color(0xffffe9a8), fontSize: 11, fontWeight: FontWeight.w900)));

/// Tanda besar di atas profil (Lewat, Ambil, Skip), muncul dengan animasi pantul.
Widget actionTag(Object key, String text) => TweenAnimationBuilder<double>(
    key: ValueKey(key),
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 450),
    curve: Curves.easeOutBack,
    builder: (_, t, child) => Transform.scale(scale: t, child: child),
    child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
        decoration: BoxDecoration(gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xffff6a4d), Color(0xffc4141f)]), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white, width: 1.5)),
        child: Text(text, maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900))));

class DominoView extends StatefulWidget {
  final GamePageState page;
  const DominoView({super.key, required this.page});
  @override
  State<DominoView> createState() => _DominoViewState();
}

class _DominoViewState extends State<DominoView> {
  int? picking; // kartu diketuk yang bisa ke dua ujung
  Map? drag; // kartu yang sedang diseret
  int? peek; // angka yang sedang dilihat di bawah
  final Map<int, List> passes = {}; // kursi: [teks, sisa kartu, ronde]
  GamePageState get page => widget.page;

  @override
  void initState() {
    super.initState();
    note();
  }

  @override
  void didUpdateWidget(DominoView old) {
    super.didUpdateWidget(old);
    note();
  }

  void note() {
    final Map? g = page.s?['game'];
    if (g == null || g['kind'] != 'Domino Gaple' || g['passed'] < 0 || (g['chain'] as List).isEmpty) return;
    final int i = g['passed'];
    final a = g['chain'].first[0], b = g['chain'].last[1];
    passes[i] = [a == b ? 'LEWAT $a' : 'LEWAT $a · $b', g['counts'][i], g['deal']];
  }

  void put(int id, int side) {
    setState(() {
      picking = null;
      drag = null;
    });
    clickSound?.call();
    page.send({'a': 'd_play', 'i': id, 'side': side});
  }

  Map playerAt(Map game, int i) => (page.s!['room']['players'] as List).firstWhere((p) => p['id'] == game['seats'][i], orElse: () => {'id': '', 'user': '?', 'pv': '', 'bot': false});

  Widget seat(Map game, int i, double w, {bool side = false, bool top = false}) {
    final Map p = playerAt(game, i);
    final bool turn = game['turn'] == i && game['phase'] == 'play';
    final List? open = game['reveal'] == null ? null : game['reveal'][i];
    final List? pass = passes[i];
    final cards = <Widget>[
      if (i != game['you'])
        if (open != null)
          for (final c in open) Tile(c[0], c[1], w: w, flat: side)
        else
          for (var k = 0; k < game['counts'][i]; k++) Tile(0, 0, w: w, back: true, flat: side)
    ];
    final who = SizedBox(
        width: 78,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(height: 20, child: pass != null && pass[1] == game['counts'][i] && pass[2] == game['deal'] ? FittedBox(child: actionTag('$i${pass[0]}${pass[1]}', pass[0])) : null),
          page.avatar(p, 16, turn ? const Color(0xffffc21a) : game['partner'] == true && i % 2 == game['you'] % 2 ? accent : Colors.white),
          namePlate('${p['user']} (${game['counts'][i]})', turn),
        ]));
    final body = side
        ? Column(mainAxisSize: MainAxisSize.min, children: [who, const SizedBox(height: 3), ...cards])
        : Row(mainAxisSize: MainAxisSize.min, children: [who, ...cards]);
    final Map? said = page.said(p['id']);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (said != null && !top) actionTag(said['n'], '${said['text']}'),
      body,
      if (said != null && top) actionTag(said['n'], '${said['text']}'),
    ]);
  }

  /// Tujuh kartu berangka n: terang = masih di lawan, abu-abu = sudah dipasang / punyamu.
  Widget peekPanel(int n, List chain, List hand) => Positioned.fill(
      child: GestureDetector(
          onTap: () => setState(() => peek = null),
          child: Container(
              color: const Color(0x99000000),
              alignment: Alignment.center,
              padding: const EdgeInsets.all(16),
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    namePlate('Angka $n  •  terang = masih di lawan', false),
                    const SizedBox(height: 12),
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      for (var m = 0; m < 7; m++)
                        () {
                          final bool placed = chain.any((c) => (c[0] == n && c[1] == m) || (c[0] == m && c[1] == n));
                          final bool mineToo = hand.any((c) => (c['a'] == n && c['b'] == m) || (c['a'] == m && c['b'] == n));
                          final tile = Tile(n, m, w: 34);
                          return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: Column(children: [
                                placed || mineToo ? Opacity(opacity: 0.35, child: ColorFiltered(colorFilter: const ColorFilter.mode(Color(0xff808080), BlendMode.modulate), child: tile)) : tile,
                                const SizedBox(height: 8),
                                Text(placed ? 'dipasang' : mineToo ? 'punyamu' : 'ada', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                              ]));
                        }()
                    ]),
                  ])))));

  /// Rangkaian: mendatar dari tengah, di tepi belok tegak 2 kartu lalu balik arah.
  Widget board(Map game, Map? active) {
    final List chain = game['chain'];
    if (chain.isEmpty) return const SizedBox();
    const double edge = 7, u = 24;
    final tiles = <List>[]; // [Rect, a, b, rebah]
    final ends = <int, Rect>{};
    final int first = game['first'];
    final List f = chain[first];
    final double half = f[0] == f[1] ? 0.5 : 1;
    tiles.add([Rect.fromLTWH(-half, f[0] == f[1] ? -1 : -0.5, half * 2, f[0] == f[1] ? 2 : 1), f[0], f[1], f[0] != f[1]]);
    void arm(Iterable list, int s) {
      int dir = s == 1 ? 1 : -1, v = 0;
      final int sy = dir;
      double x = dir * half, y = 0;
      for (final t in list) {
        final int inn = t[1 - s], out = t[s];
        final bool dbl = inn == out;
        final double len = dbl ? 1 : 2;
        if (v == 0 && (x + dir * len).abs() > edge) v = 2;
        if (v > 0) {
          final top = (sy > 0 ? y - 0.5 : y - 1.5) + (2 - v) * 2 * sy;
          tiles.add([Rect.fromLTWH(dir > 0 ? x : x - 1, top, 1, 2), sy > 0 ? inn : out, sy > 0 ? out : inn, false]);
          if (--v == 0) {
            y += 3 * sy;
            dir = -dir;
          }
        } else {
          tiles.add([Rect.fromLTWH(dir > 0 ? x : x - len, dbl ? y - 1 : y - 0.5, len, dbl ? 2 : 1), dir > 0 ? inn : out, dir > 0 ? out : inn, !dbl]);
          x += dir * len;
        }
      }
      final down = v > 0 || (x + dir * 2).abs() > edge;
      ends[s] = Rect.fromCenter(center: down ? Offset(x + dir * 0.5, y + sy * ((v > 0 ? 2 - v : 0) * 2 + 0.9)) : Offset(x + dir * 0.9, y), width: 1.7, height: 1.7);
    }

    arm(chain.sublist(first + 1), 1);
    arm(chain.sublist(0, first).reversed, 0);
    Rect area = tiles.first[0];
    for (final t in tiles) {
      area = area.expandToInclude(t[0]);
    }
    for (final r in ends.values) {
      area = area.expandToInclude(r);
    }
    Positioned at(Rect r, Widget child) => Positioned(left: (r.left - area.left) * u, top: (r.top - area.top) * u, width: r.width * u, height: r.height * u, child: child);
    return SizedBox(
        width: area.width * u,
        height: area.height * u,
        child: Stack(children: [
          for (final t in tiles) at(t[0], FittedBox(fit: BoxFit.fill, child: Tile(t[1], t[2], w: 40, flat: t[3]))),
          if (active != null)
            for (final s in (active['sides'] as List))
              at(
                  ends[s]!,
                  DragTarget<Map>(
                      onWillAcceptWithDetails: (d) => (d.data['sides'] as List).contains(s),
                      onAcceptWithDetails: (d) => put(d.data['id'], s),
                      builder: (_, over, __) => GestureDetector(
                          onTap: () => put(active['id'], s),
                          child: Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: over.isEmpty ? const Color(0x77ffc21a) : const Color(0xffffc21a), borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white, width: 2)),
                              child: Text('${s == 0 ? chain.first[0] : chain.last[1]}', style: const TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 18)))))),
        ]));
  }

  @override
  Widget build(BuildContext context) {
    final Map? game = page.s?['game'];
    if (game == null || game['kind'] != 'Domino Gaple') return const SizedBox();
    final int you = game['you'], turn = game['turn'];
    final List hand = game['hand'], chain = game['chain'];
    final bool mine = turn == you && game['over'] == null && game['phase'] == 'play';
    final String status = game['phase'] == 'end'
        ? '${game['winSeat'] >= 0 ? '${playerAt(game, game['winSeat'])['user']} ' : ''}${game['note']}'
        : mine ? page.tr('Seret kartumu ke meja', 'Drag a tile to the table') : '${page.tr('Giliran', 'Turn:')} ${playerAt(game, turn)['user']}';
    Map? active = drag;
    for (final Map c in hand) {
      if (active == null && c['id'] == picking) active = c;
    }
    if (!mine) active = null;
    // drop di mana saja di meja cukup kalau arahnya tidak perlu dipilih
    bool free(Map c) => (c['sides'] as List).isNotEmpty && ((c['sides'] as List).length == 1 || chain.isEmpty || chain.first[0] == chain.last[1]);
    int left(int n) => 7 - chain.where((c) => c[0] == n || c[1] == n).length - hand.where((c) => c['a'] == n || c['b'] == n).length;
    return LayoutBuilder(builder: (_, box) {
      final double w = ((box.maxHeight - 170) / 7).clamp(18.0, 30.0).toDouble(), th = w * 2;
      return Container(decoration: gameBg, child: Stack(children: [
      Positioned(
          left: 82,
          right: 82,
          top: th + 24,
          bottom: th + 42,
          child: DragTarget<Map>(
              onWillAcceptWithDetails: (d) => free(d.data),
              onAcceptWithDetails: (d) => put(d.data['id'], d.data['sides'].first),
              builder: (_, over, __) => Container(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 20),
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: const RadialGradient(radius: 0.9, colors: [Color(0xff23a06b), Color(0xff0c5a3b)]),
                      border: Border.all(color: over.isEmpty ? const Color(0xffd9b978) : const Color(0xffffc21a), width: 5),
                      boxShadow: const [BoxShadow(color: Color(0x55101425), blurRadius: 16, offset: Offset(0, 6))]),
                  child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: board(game, active)))))),
      Positioned(left: 90, right: 90, bottom: th + 48, child: IgnorePointer(child: Text(status, textAlign: TextAlign.center, maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900)))),
      Positioned(left: 0, top: 36, bottom: 66, width: 80, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: seat(game, (you + 1) % 4, w, side: true)))),
      Positioned(left: 80, right: 130, top: 0, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: seat(game, (you + 2) % 4, w, top: true)))),
      Positioned(right: 0, top: 36, bottom: 66, width: 80, child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: seat(game, (you + 3) % 4, w, side: true)))),
      Positioned(left: 0, bottom: 0, child: seat(game, you, w)),
      Positioned(left: 0, top: 0, child: Box(padding: const EdgeInsets.all(6), child: Text(game['partner'] == true ? 'Kita ${game['scores'][you % 2]}  Lawan ${game['scores'][1 - you % 2]}\n${game['left']} dtk' : 'Single\n${game['left']} dtk', style: const TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w900)))),
      Positioned(top: 0, right: 0, child: page.toolbar()),
      Positioned(
          left: 82,
          right: 82,
          bottom: 30,
          child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final Map c in hand) handTile(c, mine, free(c), w),
              ]))),
      // sisa tiap angka di tangan lawan (belum dipasang, tanpa kartuku)
      Positioned(
          left: 82,
          right: 82,
          bottom: 2,
          child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (var n = 0; n < 7; n++)
                  GestureDetector(
                      onTap: () {
                        clickSound?.call();
                        setState(() => peek = n);
                      },
                      child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: left(n) == 0 ? const Color(0xff6b7080) : const Color(0xffffe9a8), borderRadius: BorderRadius.circular(9), border: Border.all(color: const Color(0xffd9b978), width: 1.5)),
                          child: Text('[$n] sisa ${left(n)}', style: const TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w900))))
              ]))),
      if (peek != null) peekPanel(peek!, chain, hand),
    ]));
    });
  }

  Widget handTile(Map c, bool mine, bool free, double w) {
    final bool ok = mine && (c['sides'] as List).isNotEmpty;
    final tile = Padding(padding: EdgeInsets.only(bottom: ok ? 8 : 0, left: 2, right: 2), child: Opacity(opacity: mine && !ok ? 0.5 : 1, child: Tile(c['a'], c['b'], w: w)));
    if (!ok) return tile;
    return Draggable<Map>(
        key: ValueKey(c['id']),
        data: c,
        onDragStarted: () => setState(() => drag = c),
        onDragEnd: (_) {
          if (mounted) setState(() => drag = null);
        },
        feedback: Material(type: MaterialType.transparency, child: Tile(c['a'], c['b'], w: 34)),
        childWhenDragging: Opacity(opacity: 0.25, child: tile),
        child: GestureDetector(onTap: () => free ? put(c['id'], c['sides'].first) : setState(() => picking = c['id']), child: tile));
  }
}
