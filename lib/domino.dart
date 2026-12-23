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
    final parts = back ? [SizedBox(width: w, height: w * 2 + 1.5)] : [half(a), line, half(b)];
    return Container(
        margin: const EdgeInsets.all(1.5),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(w * 0.16),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: back ? const [Color(0xffd8232f), Color(0xff7d0f18)] : const [Color(0xffffffff), Color(0xffe9dfc4)]),
            boxShadow: [BoxShadow(color: const Color(0xff9c8a63), offset: Offset(0, w * 0.13)), BoxShadow(color: const Color(0x66000000), blurRadius: 6, offset: Offset(0, w * 0.22))]),
        child: flat ? Row(mainAxisSize: MainAxisSize.min, children: parts) : Column(mainAxisSize: MainAxisSize.min, children: parts));
  }
}

class DominoView extends StatefulWidget {
  final GamePageState page;
  const DominoView({super.key, required this.page});
  @override
  State<DominoView> createState() => _DominoViewState();
}

class _DominoViewState extends State<DominoView> {
  int? picking; // kartu yang bisa masuk kiri atau kanan
  GamePageState get page => widget.page;

  void put(int id, int side) {
    setState(() => picking = null);
    page.send({'a': 'd_play', 'i': id, 'side': side});
  }

  Map playerAt(Map game, int i) => (page.s!['room']['players'] as List).firstWhere((p) => p['id'] == game['seats'][i], orElse: () => {'id': '', 'user': '?', 'pv': '', 'bot': false});

  Widget seat(Map game, int i, Arah arah) {
    final Map p = playerAt(game, i);
    final bool turn = game['turn'] == i && game['phase'] == 'play';
    final bool mate = game['partner'] == true && i % 2 == game['you'] % 2;
    final List? open = game['reveal'] == null || i == game['you'] ? null : game['reveal'][i];
    return withBubble(
        width: 100,
        height: 100,
        message: page.said(p['id']),
        arah: arah,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          page.avatar(p, 20, turn ? const Color(0xffffc21a) : mate ? accent : Colors.white),
          Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(color: turn ? const Color(0xffffc21a) : Colors.white, borderRadius: BorderRadius.circular(8)),
              child: Text(game['passed'] == i ? 'Lewat!' : '${p['user']} (${game['counts'][i]})', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w800))),
          const SizedBox(height: 3),
          if (i != game['you'])
            FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (open != null) for (final c in open) Tile(c[0], c[1], w: 13) else for (var k = 0; k < game['counts'][i]; k++) const Tile(0, 0, w: 9, back: true)
            ])),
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
        : mine ? page.tr('Giliran kamu', 'Your turn') : '${page.tr('Giliran', 'Turn:')} ${playerAt(game, turn)['user']}';
    Map? chosen;
    for (final Map c in hand) {
      if (c['id'] == picking && (c['sides'] as List).length > 1) chosen = c;
    }
    return Stack(children: [
      Positioned(
          left: 46,
          right: 46,
          top: 34,
          bottom: 52,
          child: Container(
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(120),
                  gradient: const RadialGradient(radius: 1.1, colors: [Color(0xff2f9d68), Color(0xff0f5236)]),
                  border: Border.all(color: const Color(0xffd9b978), width: 5),
                  boxShadow: const [BoxShadow(color: Color(0x55101425), blurRadius: 16, offset: Offset(0, 6))]))),
      // rangkaian kartu, meja dimiringkan supaya terasa 3D
      Positioned(
          left: 108,
          right: 108,
          top: 108,
          bottom: 96,
          child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()..setEntry(3, 2, 0.0012)..rotateX(-0.35),
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 6, children: [
                        for (final c in chain) Tile(c[0], c[1], w: 24, flat: c[0] != c[1])
                      ]))))),
      Positioned(left: 110, right: 110, bottom: 100, child: Text(status, textAlign: TextAlign.center, maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900))),
      Positioned(left: 0, top: 60, child: seat(game, (you + 1) % 4, Arah.kanan)),
      Positioned(left: 0, right: 0, top: 0, child: Center(child: seat(game, (you + 2) % 4, Arah.bawah))),
      Positioned(right: 0, top: 60, child: seat(game, (you + 3) % 4, Arah.kiri)),
      Positioned(left: 0, bottom: 0, child: seat(game, you, Arah.kanan)),
      Positioned(
          left: 0,
          top: 0,
          child: Box(
              padding: const EdgeInsets.all(6),
              child: Text(game['partner'] == true ? 'Kita ${game['scores'][you % 2]}  Lawan ${game['scores'][1 - you % 2]}\n${game['left']} dtk' : 'Single\n${game['left']} dtk', style: const TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w900)))),
      Positioned(top: 0, right: 0, child: page.toolbar()),
      Positioned(
          left: 104,
          right: 8,
          bottom: 8,
          child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final Map c in hand)
                  GestureDetector(
                      onTap: () {
                        final List s = c['sides'];
                        if (s.isEmpty) return page.toast(page.tr('Kartu itu tidak bisa dimainkan', "You can't play that card"));
                        clickSound?.call();
                        s.length > 1 && chain.first[0] != chain.last[1] ? setState(() => picking = c['id']) : put(c['id'], s.first);
                      },
                      child: Padding(padding: EdgeInsets.only(bottom: (c['sides'] as List).isEmpty ? 0 : 12, left: 2, right: 2), child: Tile(c['a'], c['b'], w: 34)))
              ]))),
      if (chosen != null && mine)
        Positioned(
            left: 0,
            right: 0,
            bottom: 100,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Btn('Kiri (${chain.first[0]})', kind: Kind.main, onTap: () => put(chosen!['id'], 0)),
              const SizedBox(width: 12),
              Btn('Kanan (${chain.last[1]})', kind: Kind.main, onTap: () => put(chosen!['id'], 1)),
            ])),
    ]);
  }
}
