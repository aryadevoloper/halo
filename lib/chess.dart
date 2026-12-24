import 'package:flutter/material.dart';
import 'main.dart';
import 'board.dart';
import 'game.dart';
import 'table.dart';
import 'ui.dart';

/// Layar permainan catur
class ChessView extends StatefulWidget {
  final GamePageState page;
  const ChessView({super.key, required this.page});
  @override
  State<ChessView> createState() => _ChessViewState();
}

class _ChessViewState extends State<ChessView> {
  bool tilt = true;

  Future<void> move(Map game, int from, int to) async {
    final page = widget.page;
    final piece = (game['pieces'] as List).firstWhere((p) => p[2] == from)[1].toString().toLowerCase();
    String promo = 'q';
    if (piece == 'p' && (to < 8 || to >= 56)) {
      final mine = game['you'] == 'w';
      final picked = await popup<String>(context,
          title: page.tr('Pilih promosi', 'Promote to'),
          width: 320,
          builder: (c) => Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                for (final q in const ['q', 'r', 'b', 'n'])
                  GestureDetector(
                      onTap: () => Navigator.pop(c, q),
                      child: Container(
                          width: 56,
                          height: 72,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(12), border: Border.all(color: line)),
                          child: CustomPaint(painter: PiecePainter(mine ? q.toUpperCase() : q)))),
              ]));
      if (picked == null || !mounted) return;
      promo = picked;
    }
    page.send({'a': 'move', 'f': from, 't': to, 'promo': promo});
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    final Map game = page.s!['game'];
    final List players = page.s!['room']['players'];
    final Map? over = game['over'];
    final Map mine = players.firstWhere((p) => p['id'] == page.myId);
    // setelah lawan keluar hanya tersisa satu pemain
    final others = players.where((p) => p['id'] != page.myId).toList();

    Widget card(Map p, Arah arah) {
      final white = p['id'] == game['white'];
      final turn = over == null && game['turn'] == (white ? 'w' : 'b');
      return page.seat(p, turn: turn, color: white ? line : ink, info: white ? page.tr('Bidak putih', 'White') : page.tr('Bidak hitam', 'Black'), arah: arah);
    }

    final check = game['check'] >= 0;
    final status = over != null
        ? page.tr('Selesai', 'Finished')
        : check
            ? 'Skak'
            : page.widget.local && game['turn'] == game['you']
                ? (game['turn'] == 'w' ? 'Giliran putih' : 'Giliran hitam')
                : game['turn'] == game['you']
                ? page.tr('Giliran kamu', 'Your turn')
                : page.tr('Giliran lawan', "Opponent's turn");

    // lawan di atas papan, kita di bawah; papan digambar dulu supaya gelembung tidak tertutup
    return Stack(children: [
      Positioned.fill(top: 56, bottom: 56, child: ChessBoard(pieces: game['pieces'], legal: game['legal'], last: game['last'], check: game['check'], flipped: !page.widget.local && game['you'] == 'b', tilt: tilt, onMove: (f, t) => move(game, f, t))),
      if (!page.widget.local && others.isNotEmpty) Positioned(top: 0, left: 0, right: 0, child: Center(child: card(others.first, Arah.kanan))),
      if (!page.widget.local) Positioned(bottom: 0, left: 0, right: 0, child: Center(child: card(mine, Arah.kanan))),
      if (!page.widget.local) Positioned(
          top: 0,
          left: 0,
          width: 120,
          child: Box(
              padding: const EdgeInsets.all(8),
              child: Column(children: [
                Text(status, textAlign: TextAlign.center, style: TextStyle(color: check ? danger : ink, fontWeight: FontWeight.w800, fontSize: 13)),
                if (!page.widget.local) Text('${game['left']}', style: TextStyle(color: game['left'] <= 15 ? danger : accent, fontWeight: FontWeight.w900, fontSize: 28)),
              ]))),
      Positioned(
          top: 0,
          right: 0,
          child: page.toolbar([
            IconBtn(tilt ? Icons.crop_square : Icons.view_in_ar_outlined, onTap: () => setState(() => tilt = !tilt)),
            IconBtn(Icons.flag_outlined,
                onTap: over != null
                    ? null
                    : () async {
                        if (await page.confirm(page.tr('Menyerah?', 'Resign?'), page.tr('Lawan akan menang.', 'Your opponent wins.'))) page.send({'a': 'resign'});
                      }),
          ])),
    ]);
  }
}
