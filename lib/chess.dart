import 'package:flutter/material.dart';
import 'main.dart';
import 'board.dart';
import 'game.dart';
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

    Widget card(Map p) {
      final white = p['id'] == game['white'];
      final turn = over == null && game['turn'] == (white ? 'w' : 'b');
      return page.playerCard(p, turn: turn, color: white ? line : ink, info: white ? page.tr('Bidak putih', 'White') : page.tr('Bidak hitam', 'Black'));
    }

    final check = game['check'] >= 0;
    final status = over != null
        ? page.tr('Selesai', 'Finished')
        : check
            ? 'Skak'
            : game['turn'] == game['you']
                ? page.tr('Giliran kamu', 'Your turn')
                : page.tr('Giliran lawan', "Opponent's turn");

    return page.frame(
        players: [
          if (others.isNotEmpty) card(others.first),
          const SizedBox(height: 14),
          card(mine),
        ],
        board: ChessBoard(pieces: game['pieces'], legal: game['legal'], last: game['last'], check: game['check'], flipped: game['you'] == 'b', tilt: tilt, onMove: (f, t) => move(game, f, t)),
        side: [
          Text(status, textAlign: TextAlign.center, style: TextStyle(color: check ? danger : ink, fontWeight: FontWeight.w800, fontSize: 13)),
          Text('${game['left']}', textAlign: TextAlign.center, style: TextStyle(color: game['left'] <= 15 ? danger : accent, fontWeight: FontWeight.w900, fontSize: 30)),
          const SizedBox(height: 4),
          page.chatButton(),
          const SizedBox(height: 6),
          Btn(tilt ? page.tr('Papan datar', 'Flat board') : page.tr('Papan miring', 'Tilted board'), onTap: () => setState(() => tilt = !tilt)),
          const SizedBox(height: 6),
          Btn(page.tr('Menyerah', 'Resign'),
              icon: Icons.flag_outlined,
              onTap: over != null
                  ? null
                  : () async {
                      if (await page.confirm(page.tr('Menyerah?', 'Resign?'), page.tr('Lawan akan menang.', 'Your opponent wins.'))) page.send({'a': 'resign'});
                    }),
          const SizedBox(height: 6),
          Btn(page.tr('Keluar', 'Leave'), icon: Icons.logout, kind: Kind.danger, onTap: page.goBack),
        ]);
  }
}
