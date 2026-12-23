import 'package:flutter/material.dart';
import 'board.dart';
import 'game.dart';
import 'main.dart';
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
          emoji: 'crown',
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
                          decoration: BoxDecoration(color: const Color(0x66ffffff), borderRadius: BorderRadius.circular(12)),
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

    Widget card(Map p) {
      final white = p['id'] == game['white'];
      final turn = over == null && game['turn'] == (white ? 'w' : 'b');
      return page.playerCard(p, turn: turn, color: white ? Colors.white : const Color(0xff1b1626), info: white ? page.tr('Putih', 'White') : page.tr('Hitam', 'Black'), left: game['left']);
    }

    final status = over != null
        ? '${over['reason']}'
        : game['check'] >= 0
            ? 'SKAK!'
            : game['turn'] == game['you']
                ? page.tr('GILIRAN KAMU', 'YOUR TURN')
                : page.tr('Giliran lawan', "Opponent's turn");

    return Row(children: [
      SizedBox(
          width: 150,
          child: Column(children: [
            if (others.isNotEmpty) card(others.first),
            Expanded(
                child: Center(
                    child: SingleChildScrollView(
                        child: Column(children: [
              Wrap(alignment: WrapAlignment.center, children: [
                EmoButton('exit', page.goBack, size: 36),
                EmoButton(
                    'flag',
                    over != null
                        ? null
                        : () async {
                            if (await page.confirm('flag', page.tr('Menyerah?', 'Resign?'), page.tr('Lawan akan menang.', 'Your opponent wins.'))) page.send({'a': 'resign'});
                          },
                    size: 36),
                EmoButton('eyes', () => setState(() => tilt = !tilt), size: 36),
                page.chatButton(),
              ]),
              const SizedBox(height: 4),
              Text(status,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: game['check'] >= 0 ? Colors.redAccent : gold, fontWeight: FontWeight.w900, fontSize: 13, shadows: const [Shadow(blurRadius: 8)])),
            ])))),
            card(mine),
          ])),
      Expanded(
          child: ChessBoard(
              pieces: game['pieces'], legal: game['legal'], last: game['last'], check: game['check'], flipped: game['you'] == 'b', tilt: tilt, onMove: (f, t) => move(game, f, t))),
    ]);
  }
}
