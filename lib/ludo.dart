import 'dart:math';
import 'package:flutter/material.dart';
import 'game.dart';
import 'main.dart';
import 'ui.dart';

const _colors = [Color(0xffff4d5e), Color(0xff25c46a), Color(0xffffc21a), Color(0xff3d8bff)];
const _names = ['Merah', 'Hijau', 'Kuning', 'Biru'];

/// Warna tiap kursi sesuai jumlah pemain (2 pemain duduk berseberangan).
List<Color> ludoColors(int size) => [for (final c in size == 2 ? const [0, 2] : const [0, 1, 2, 3].take(size)) _colors[c]];

// ---- geometri papan 15 x 15 ----
final List<Offset> _track = () {
  final out = <Offset>[];
  void run(int x, int y, int dx, int dy, int n) {
    for (var i = 0; i < n; i++) {
      out.add(Offset(x + dx * i + 0.5, y + dy * i + 0.5));
    }
  }

  run(1, 6, 1, 0, 5);
  run(6, 5, 0, -1, 6);
  run(7, 0, 1, 0, 1);
  run(8, 0, 0, 1, 6);
  run(9, 6, 1, 0, 6);
  run(14, 7, 0, 1, 1);
  run(14, 8, -1, 0, 6);
  run(8, 9, 0, 1, 6);
  run(7, 14, -1, 0, 1);
  run(6, 14, 0, -1, 6);
  run(5, 8, -1, 0, 6);
  run(0, 7, 0, -1, 1);
  run(0, 6, 1, 0, 1);
  return out;
}();
const _homeStart = [Offset(1.5, 7.5), Offset(7.5, 1.5), Offset(13.5, 7.5), Offset(7.5, 13.5)];
const _homeStep = [Offset(1, 0), Offset(0, 1), Offset(-1, 0), Offset(0, -1)];
const _finish = [Offset(6.6, 7.5), Offset(7.5, 6.6), Offset(8.4, 7.5), Offset(7.5, 8.4)];
const _base = [Offset(0, 0), Offset(9, 0), Offset(9, 9), Offset(0, 9)];
const _spots = [Offset(2, 2), Offset(4, 2), Offset(2, 4), Offset(4, 4)];

/// Titik tengah bidak (satuan kotak) untuk warna, nomor bidak, dan kemajuan.
Offset _place(int color, int i, int p) {
  if (p < 0) return _base[color] + _spots[i];
  if (p >= 56) return _finish[color];
  if (p > 50) return _homeStart[color] + _homeStep[color] * (p - 51).toDouble();
  return _track[(color * 13 + p) % 52];
}

// putar papan supaya warna kita di kiri bawah
Offset _turned(Offset p, int quarter) {
  for (var i = 0; i < quarter; i++) {
    p = Offset(15 - p.dy, p.dx);
  }
  return p;
}

/// Layar permainan Ludo
class LudoView extends StatelessWidget {
  final GamePageState page;
  const LudoView({super.key, required this.page});

  @override
  Widget build(BuildContext context) {
    final Map game = page.s!['game'];
    final List players = page.s!['room']['players'], seats = game['seats'], colors = game['colors'], tokens = game['tokens'];
    final int turn = game['turn'], you = game['you'];
    final bool mine = turn == you && game['over'] == null;
    final bool canRoll = mine && game['phase'] == 'roll';
    final String hint = game['phase'] == 'pass'
        ? page.tr('Tidak bisa jalan', 'No moves')
        : canRoll
            ? page.tr('KOCOK!', 'ROLL!')
            : mine
                ? page.tr('Pilih bidak', 'Pick a token')
                : page.tr('Giliran ${_names[colors[turn]]}', 'Waiting');

    return Row(children: [
      SizedBox(
          width: 138,
          child: Column(children: [
            Expanded(
                child: ListView(padding: EdgeInsets.zero, children: [
              for (var i = 0; i < seats.length; i++)
                for (final p in players.where((p) => p['id'] == seats[i]))
                  page.playerCard(p,
                      turn: turn == i && game['over'] == null,
                      color: _colors[colors[i]],
                      info: '${_names[colors[i]]} • ${(tokens[i] as List).where((t) => t == 56).length}/4 finis'),
            ])),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [EmoButton('exit', page.goBack, size: 36), page.chatButton()]),
          ])),
      Expanded(
          child: _Board(
              colors: colors,
              tokens: tokens,
              turn: turn,
              movable: game['movable'],
              quarter: you < 0 ? 0 : (3 - (colors[you] as int)) % 4,
              onToken: (i) => page.send({'a': 'token', 'i': i}))),
      SizedBox(
          width: 92,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Die(value: game['dice'], rolls: game['rolls'], color: _colors[colors[turn]], active: canRoll, onTap: () => page.send({'a': 'roll'})),
            const SizedBox(height: 10),
            Text(hint, textAlign: TextAlign.center, style: TextStyle(color: canRoll ? gold : Colors.white, fontWeight: FontWeight.w900, fontSize: canRoll ? 18 : 12, shadows: const [Shadow(blurRadius: 8)])),
            if (game['over'] == null) Text('${game['left']}s', style: const TextStyle(color: Colors.white60, fontSize: 11)),
          ])),
    ]);
  }
}

class Die extends StatefulWidget {
  final int value, rolls;
  final Color color;
  final bool active;
  final VoidCallback onTap;
  const Die({super.key, required this.value, required this.rolls, required this.color, required this.active, required this.onTap});
  @override
  State<Die> createState() => _DieState();
}

class _DieState extends State<Die> with TickerProviderStateMixin {
  late final AnimationController spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 650), value: 1);
  late final AnimationController idle = AnimationController(vsync: this, duration: const Duration(milliseconds: 600))..repeat(reverse: true);

  @override
  void didUpdateWidget(Die old) {
    super.didUpdateWidget(old);
    if (old.rolls != widget.rolls) spin.forward(from: 0);
  }

  @override
  void dispose() {
    spin.dispose();
    idle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
      onTap: widget.active
          ? () {
              clickSound?.call();
              widget.onTap();
            }
          : null,
      child: AnimatedBuilder(
          animation: Listenable.merge([spin, idle]),
          builder: (_, __) {
            final t = spin.value;
            final face = t < 0.8 ? 1 + (t * 17).floor() % 6 : max(1, widget.value);
            final scale = widget.active ? 1 + 0.08 * idle.value : 1.0;
            return Transform.translate(
                offset: Offset(0, -sin(pi * t) * 22),
                child: Transform.rotate(
                    angle: t < 1 ? t * pi * 4 : 0,
                    child: Transform.scale(
                        scale: scale,
                        child: Container(
                            width: 66,
                            height: 66,
                            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: widget.color.withOpacity(widget.active ? 0.95 : 0.55), blurRadius: widget.active ? 22 : 10, spreadRadius: 2)]),
                            child: CustomPaint(painter: _DiePainter(face, widget.color))))));
          }));
}

class _DiePainter extends CustomPainter {
  final int face;
  final Color color;
  _DiePainter(this.face, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16));
    canvas.drawRRect(box, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Colors.white, Color(0xffd5d0e4)]).createShader(Offset.zero & size));
    canvas.drawRRect(
        box,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = color);
    const spots = {
      1: [4],
      2: [0, 8],
      3: [0, 4, 8],
      4: [0, 2, 6, 8],
      5: [0, 2, 4, 6, 8],
      6: [0, 2, 3, 5, 6, 8]
    };
    for (final i in spots[face]!) {
      final at = Offset(size.width * (0.25 + 0.25 * (i % 3)), size.height * (0.25 + 0.25 * (i ~/ 3)));
      canvas.drawCircle(at, size.width * 0.085, Paint()..color = face == 1 ? color : ink);
    }
  }

  @override
  bool shouldRepaint(_DiePainter old) => old.face != face || old.color != color;
}

class _Board extends StatefulWidget {
  final List colors, tokens, movable;
  final int turn, quarter;
  final void Function(int) onToken;
  const _Board({required this.colors, required this.tokens, required this.turn, required this.movable, required this.quarter, required this.onToken});
  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> with SingleTickerProviderStateMixin {
  late final AnimationController pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..repeat(reverse: true);
  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  Offset at(int player, int i) => _turned(_place(widget.colors[player], i, widget.tokens[player][i]), widget.quarter);

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        final size = min(box.maxWidth, box.maxHeight) - 6;
        if (size <= 0) return const SizedBox();
        final cell = size / 15;
        // bidak yang menumpuk di satu kotak digeser sedikit
        final groups = <String, List<String>>{};
        for (var p = 0; p < widget.tokens.length; p++) {
          for (var i = 0; i < 4; i++) {
            groups.putIfAbsent('${at(p, i)}', () => []).add('$p-$i');
          }
        }
        final items = <List<int>>[
          for (var p = 0; p < widget.tokens.length; p++)
            for (var i = 0; i < 4; i++) [p, i]
        ]..sort((a, b) => at(a[0], a[1]).dy.compareTo(at(b[0], b[1]).dy));

        return Center(
            child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0008)
                  ..rotateX(-0.28),
                child: GestureDetector(
                    onTapUp: (d) {
                      final tap = d.localPosition / cell;
                      int? best;
                      var near = 1.3;
                      for (final i in widget.movable) {
                        final dist = (at(widget.turn, i) - tap).distance;
                        if (dist < near) {
                          near = dist;
                          best = i;
                        }
                      }
                      if (best != null) widget.onToken(best);
                    },
                    child: SizedBox(
                        width: size,
                        height: size,
                        child: Stack(clipBehavior: Clip.none, children: [
                          Positioned.fill(child: CustomPaint(painter: _LudoPainter(widget.colors, widget.quarter))),
                          for (final t in items)
                            Builder(
                                key: ValueKey('${t[0]}-${t[1]}'),
                                builder: (_) {
                                  final group = groups['${at(t[0], t[1])}']!;
                                  final k = group.indexOf('${t[0]}-${t[1]}');
                                  final many = group.length > 1 && widget.tokens[t[0]][t[1]] >= 0;
                                  return _Token(
                                      color: widget.colors[t[0]],
                                      index: t[1],
                                      progress: widget.tokens[t[0]][t[1]],
                                      quarter: widget.quarter,
                                      cell: cell,
                                      shift: many ? Offset((k % 3 - 1) * 0.22, (k ~/ 3) * 0.2) : Offset.zero,
                                      scale: many ? 0.78 : 1,
                                      glow: t[0] == widget.turn && widget.movable.contains(t[1]) ? pulse : null);
                                }),
                        ])))));
      });
}

/// Satu bidak; berjalan kotak demi kotak saat kemajuannya berubah.
class _Token extends StatefulWidget {
  final int color, index, progress, quarter;
  final double cell, scale;
  final Offset shift;
  final Animation<double>? glow;
  const _Token({required this.color, required this.index, required this.progress, required this.quarter, required this.cell, required this.shift, required this.scale, required this.glow});
  @override
  State<_Token> createState() => _TokenState();
}

class _TokenState extends State<_Token> with SingleTickerProviderStateMixin {
  late final AnimationController walk = AnimationController(vsync: this, value: 1);
  late List<Offset> path = [point(widget.progress)];

  Offset point(int p) => _turned(_place(widget.color, widget.index, p), widget.quarter);

  @override
  void didUpdateWidget(_Token old) {
    super.didUpdateWidget(old);
    final from = old.progress, to = widget.progress;
    if (from == to && old.quarter == widget.quarter) return;
    if (from >= 0 && to > from) {
      path = [for (var p = from; p <= to; p++) point(p)];
      walk.duration = Duration(milliseconds: 160 * (to - from));
    } else {
      path = [point(from), point(to)];
      walk.duration = const Duration(milliseconds: 550);
    }
    walk.forward(from: 0);
  }

  @override
  void dispose() {
    walk.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: Listenable.merge([walk, if (widget.glow != null) widget.glow!]),
      builder: (_, __) {
        final steps = path.length - 1;
        Offset now = path.last;
        double hop = 0;
        if (steps > 0 && walk.value < 1) {
          final t = walk.value * steps;
          final i = t.floor().clamp(0, steps - 1).toInt();
          now = Offset.lerp(path[i], path[i + 1], t - i)!;
          hop = sin(pi * (t - i)) * 0.55;
        }
        final c = widget.cell;
        final lift = widget.glow == null ? 0.0 : widget.glow!.value * 0.18;
        final w = c * 1.05 * widget.scale, h = c * 1.5 * widget.scale;
        final foot = (now + widget.shift) * c + Offset(0, c * 0.36);
        return Positioned(
            left: foot.dx - w / 2,
            top: foot.dy - h,
            width: w,
            height: h,
            child: IgnorePointer(child: CustomPaint(painter: _PinPainter(_colors[widget.color], hop + lift, widget.glow?.value))));
      });
}

class _PinPainter extends CustomPainter {
  final Color color;
  final double lift;
  final double? glow;
  _PinPainter(this.color, this.lift, this.glow);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawOval(Rect.fromLTWH(w * 0.1, h * 0.82, w * 0.8, h * 0.18), Paint()..color = Colors.black38);
    if (glow != null) {
      canvas.drawOval(
          Rect.fromCenter(center: Offset(w / 2, h * 0.9), width: w * (1.05 + 0.25 * glow!), height: h * (0.28 + 0.07 * glow!)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..color = Colors.white);
    }
    canvas.translate(0, -lift * h * 0.45);
    final paint = Paint()..shader = RadialGradient(center: const Alignment(-0.4, -0.5), radius: 0.9, colors: [Color.lerp(color, Colors.white, 0.6)!, color, Color.lerp(color, Colors.black, 0.45)!]).createShader(Offset.zero & size);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = Colors.white;
    final body = Path()
      ..moveTo(w * 0.36, h * 0.42)
      ..quadraticBezierTo(w * 0.34, h * 0.68, w * 0.14, h * 0.84)
      ..quadraticBezierTo(w * 0.5, h * 1.02, w * 0.86, h * 0.84)
      ..quadraticBezierTo(w * 0.66, h * 0.68, w * 0.64, h * 0.42)
      ..close();
    canvas.drawPath(body, paint);
    canvas.drawPath(body, line);
    final head = Offset(w * 0.5, h * 0.3);
    canvas.drawCircle(head, w * 0.29, paint);
    canvas.drawCircle(head, w * 0.29, line);
    canvas.drawCircle(head + Offset(-w * 0.09, -w * 0.1), w * 0.07, Paint()..color = Colors.white70);
  }

  @override
  bool shouldRepaint(_PinPainter old) => true;
}

class _LudoPainter extends CustomPainter {
  final List colors;
  final int quarter;
  _LudoPainter(this.colors, this.quarter);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.width / 15;
    final all = Offset.zero & size;
    canvas.drawShadow(Path()..addRRect(RRect.fromRectAndRadius(all.inflate(3), const Radius.circular(14))), Colors.black, 14, false);
    canvas.drawRRect(RRect.fromRectAndRadius(all.inflate(4), const Radius.circular(14)), Paint()..color = gold);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(quarter * pi / 2);
    canvas.translate(-size.width / 2, -size.height / 2);
    canvas.drawRect(all, Paint()..color = const Color(0xfffdf8ee));

    Paint fill(Color color) => Paint()..color = color;
    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x55000000);
    Rect cellAt(Offset center) => Rect.fromCenter(center: center * c, width: c, height: c);
    void square(Offset center, Color color) {
      canvas.drawRect(cellAt(center), fill(color));
      canvas.drawRect(cellAt(center), grid);
    }

    for (var k = 0; k < 4; k++) {
      final active = colors.contains(k);
      final color = active ? _colors[k] : Color.lerp(_colors[k], Colors.grey, 0.6)!;
      final home = Rect.fromLTWH(_base[k].dx * c, _base[k].dy * c, 6 * c, 6 * c);
      canvas.drawRect(home, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(color, Colors.white, 0.25)!, color]).createShader(home));
      canvas.drawRRect(RRect.fromRectAndRadius(home.deflate(c * 0.8), Radius.circular(c)), fill(Colors.white));
      for (final s in _spots) {
        final at = (_base[k] + s) * c;
        canvas.drawCircle(at, c * 0.62, fill(color));
        canvas.drawCircle(at, c * 0.42, fill(Color.lerp(color, Colors.white, 0.55)!));
      }
    }
    for (var i = 0; i < 52; i++) {
      square(_track[i], i % 13 == 0 ? _colors[i ~/ 13] : Colors.white);
    }
    for (var k = 0; k < 4; k++) {
      for (var j = 0; j < 5; j++) {
        square(_homeStart[k] + _homeStep[k] * j.toDouble(), _colors[k]);
      }
    }
    // bintang = kotak aman
    for (var i = 0; i < 52; i++) {
      if (i % 13 != 0 && i % 13 != 8) continue;
      final o = _track[i] * c;
      final star = Path();
      for (var n = 0; n < 10; n++) {
        final r = n.isEven ? c * 0.38 : c * 0.16;
        final a = -pi / 2 + n * pi / 5;
        final pt = o + Offset(cos(a) * r, sin(a) * r);
        n == 0 ? star.moveTo(pt.dx, pt.dy) : star.lineTo(pt.dx, pt.dy);
      }
      canvas.drawPath(star..close(), fill(i % 13 == 0 ? Colors.white : const Color(0xffb9b2c9)));
    }
    // segitiga tengah
    final mid = Offset(7.5, 7.5) * c;
    final corners = [Offset(6, 6) * c, Offset(9, 6) * c, Offset(9, 9) * c, Offset(6, 9) * c];
    const sides = [
      [3, 0],
      [0, 1],
      [1, 2],
      [2, 3]
    ];
    for (var k = 0; k < 4; k++) {
      final a = corners[sides[k][0]], b = corners[sides[k][1]];
      final tri = Path()
        ..moveTo(mid.dx, mid.dy)
        ..lineTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..close();
      canvas.drawPath(tri, fill(_colors[k]));
      canvas.drawPath(tri, grid);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LudoPainter old) => old.quarter != quarter || '${old.colors}' != '$colors';
}
