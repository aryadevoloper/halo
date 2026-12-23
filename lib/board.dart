import 'dart:math';
import 'package:flutter/material.dart';

/// Papan catur miring (perspektif) dengan bidak berdiri dan animasi.
class ChessBoard extends StatefulWidget {
  final List pieces; // [id, huruf, kotak]
  final List legal; // [dari, ke]
  final List? last;
  final int check;
  final bool flipped, tilt;
  final void Function(int from, int to) onMove;
  const ChessBoard({super.key, required this.pieces, required this.legal, required this.last, required this.check, required this.flipped, required this.tilt, required this.onMove});
  @override
  State<ChessBoard> createState() => _ChessBoardState();
}

/// Rumus proyeksi: (u, v) dalam satuan kotak <-> piksel layar.
class Projection {
  final double cx, top, w, h, k;
  const Projection(this.cx, this.top, this.w, this.h, this.k);

  double depth(double v) => k * (v / 8) / (1 - (1 - k) * (v / 8));
  double cell(double v) => w * (k + (1 - k) * depth(v)) / 8;
  Offset point(double u, double v) => Offset(cx + (u - 4) * cell(v), top + depth(v) * h);

  Point<int>? square(Offset p) {
    final s = (p.dy - top) / h;
    if (s < 0 || s >= 1) return null;
    final v = 8 * s / (k + (1 - k) * s);
    final u = (p.dx - cx) / (w * (k + (1 - k) * s) / 8) + 4;
    if (u < 0 || u >= 8) return null;
    return Point(u.floor(), v.floor());
  }

  Path quad(double u, double v) {
    final a = point(u, v), b = point(u + 1, v), c = point(u + 1, v + 1), d = point(u, v + 1);
    return Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy)
      ..lineTo(c.dx, c.dy)
      ..lineTo(d.dx, d.dy)
      ..close();
  }
}

class _ChessBoardState extends State<ChessBoard> with SingleTickerProviderStateMixin {
  late final AnimationController pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  int? selected;
  int serial = 0;
  final Map<int, List> ghosts = {}; // bidak yang baru dimakan

  @override
  void didUpdateWidget(ChessBoard old) {
    super.didUpdateWidget(old);
    final alive = {for (final p in widget.pieces) p[0]};
    for (final p in old.pieces) {
      if (!alive.contains(p[0])) ghosts[serial++] = p;
    }
    if (!widget.legal.any((m) => m[0] == selected)) selected = null;
  }

  @override
  void dispose() {
    pulse.dispose();
    super.dispose();
  }

  int col(int sq) => widget.flipped ? 7 - sq % 8 : sq % 8;
  int row(int sq) => widget.flipped ? 7 - sq ~/ 8 : sq ~/ 8;

  void touch(Offset at, Projection pr) {
    final hit = pr.square(at);
    if (hit == null) return setState(() => selected = null);
    final sq = widget.flipped ? (7 - hit.y) * 8 + (7 - hit.x) : hit.y * 8 + hit.x;
    final from = selected;
    if (from != null && widget.legal.any((m) => m[0] == from && m[1] == sq)) {
      setState(() => selected = null);
      widget.onMove(from, sq);
    } else {
      setState(() => selected = widget.legal.any((m) => m[0] == sq) ? sq : null);
    }
  }

  Rect place(int sq, Projection pr) {
    final c = pr.cell(row(sq) + 0.5);
    final foot = pr.point(col(sq) + 0.5, row(sq) + 0.84);
    final height = c * (widget.tilt ? 1.3 : 0.92), width = height / 1.3;
    return Rect.fromLTWH(foot.dx - width / 2, foot.dy - height, width, height);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        final k = widget.tilt ? 0.76 : 1.0;
        final ratio = widget.tilt ? 0.82 : 1.0; // tinggi papan / lebar
        final head = widget.tilt ? 0.09 : 0.0; // ruang untuk kepala bidak belakang
        const edge = 14.0;
        final w = min(box.maxWidth - 8, (box.maxHeight - edge - 8) / (ratio + head));
        if (w <= 0) return const SizedBox();
        final pr = Projection(box.maxWidth / 2, (box.maxHeight - w * (ratio + head) - edge) / 2 + w * head, w, w * ratio, k);
        final sorted = List.of(widget.pieces)..sort((a, b) => row(a[2]).compareTo(row(b[2])));
        return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => touch(d.localPosition, pr),
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(child: CustomPaint(painter: _BoardPainter(this, pr, pulse))),
              for (final p in sorted) piece(p, pr),
              for (final g in ghosts.entries) ghost(g.key, g.value, pr),
            ]));
      });

  Widget piece(List p, Projection pr) {
    final int sq = p[2];
    final r = place(sq, pr);
    return AnimatedPositioned(
        key: ValueKey('p${p[0]}'),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeInOutCubic,
        left: r.left,
        top: r.top,
        width: r.width,
        height: r.height,
        child: IgnorePointer(
            child: TweenAnimationBuilder<double>(
                key: ValueKey(sq), // tiap pindah kotak, bidak melompat
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 420),
                builder: (_, t, child) => Transform.translate(offset: Offset(0, -sin(pi * t) * r.height * 0.35), child: child),
                child: AnimatedSlide(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutBack,
                    offset: Offset(0, selected == sq ? -0.18 : 0),
                    child: CustomPaint(size: Size.infinite, painter: PiecePainter(p[1]))))));
  }

  Widget ghost(int key, List p, Projection pr) {
    final r = place(p[2], pr);
    return Positioned.fromRect(
        key: ValueKey('g$key'),
        rect: r,
        child: IgnorePointer(
            child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 650),
                curve: Curves.easeIn,
                onEnd: () => setState(() => ghosts.remove(key)),
                builder: (_, t, child) => Opacity(
                    opacity: 1 - t,
                    child: Transform.translate(offset: Offset(r.width * t, -r.height * 1.2 * t), child: Transform.rotate(angle: 4 * t, child: child))),
                child: CustomPaint(size: Size.infinite, painter: PiecePainter(p[1])))));
  }
}

class _BoardPainter extends CustomPainter {
  final _ChessBoardState s;
  final Projection pr;
  final Animation<double> pulse;
  _BoardPainter(this.s, this.pr, this.pulse) : super(repaint: pulse);

  @override
  void paint(Canvas canvas, Size size) {
    final a = pr.point(0, 0), b = pr.point(8, 0), c = pr.point(8, 8), d = pr.point(0, 8);
    final outline = Path()
      ..moveTo(a.dx - 4, a.dy - 4)
      ..lineTo(b.dx + 4, b.dy - 4)
      ..lineTo(c.dx + 5, c.dy + 4)
      ..lineTo(d.dx - 5, d.dy + 4)
      ..close();
    canvas.drawShadow(outline.shift(const Offset(0, 10)), const Color(0x66101425), 9, false);
    // tebal papan
    final side = Path()
      ..moveTo(d.dx - 5, d.dy + 4)
      ..lineTo(c.dx + 5, c.dy + 4)
      ..lineTo(c.dx + 2, c.dy + 15)
      ..lineTo(d.dx - 2, d.dy + 15)
      ..close();
    canvas.drawPath(side, Paint()..color = const Color(0xffc3c8d6));
    canvas.drawPath(outline, Paint()..color = const Color(0xffffffff));
    canvas.drawPath(outline, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xffc3c8d6));

    for (var v = 0; v < 8; v++) {
      for (var u = 0; u < 8; u++) {
        canvas.drawPath(pr.quad(u.toDouble(), v.toDouble()), Paint()..color = (u + v).isEven ? const Color(0xfff1f3f8) : const Color(0xff93a0bd));
      }
    }

    Path quad(int sq) => pr.quad(s.col(sq).toDouble(), s.row(sq).toDouble());
    final w = s.widget;
    for (final sq in w.last ?? const []) {
      canvas.drawPath(quad(sq), Paint()..color = const Color(0x88ffe14d));
    }
    if (w.check >= 0) canvas.drawPath(quad(w.check), Paint()..color = Colors.red.withOpacity(0.45 + 0.4 * pulse.value));
    final from = s.selected;
    if (from == null) return;
    canvas.drawPath(quad(from), Paint()..color = const Color(0xaa4caf50));
    for (final m in w.legal.where((m) => m[0] == from)) {
      final int sq = m[1];
      final center = pr.point(s.col(sq) + 0.5, s.row(sq) + 0.5);
      final cell = pr.cell(s.row(sq) + 0.5);
      final capture = w.pieces.any((p) => p[2] == sq);
      final r = cell * (capture ? 0.44 : 0.14 + 0.05 * pulse.value);
      canvas.drawOval(
          Rect.fromCenter(center: center, width: r * 2, height: r * 2 * (w.tilt ? 0.75 : 1)),
          Paint()
            ..color = const Color(0xcc1b7f3a)
            ..style = capture ? PaintingStyle.stroke : PaintingStyle.fill
            ..strokeWidth = 4);
    }
  }

  @override
  bool shouldRepaint(_BoardPainter old) => true;
}

/// Bidak digambar sendiri (bidang 100 x 130) supaya sama di semua HP.
class PiecePainter extends CustomPainter {
  final String piece;
  const PiecePainter(this.piece);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 130);
    final white = piece == piece.toUpperCase();
    final body = Paint()
      ..shader = LinearGradient(colors: white ? const [Color(0xffffffff), Color(0xffdfe3ec)] : const [Color(0xff555c72), Color(0xff171a27)]).createShader(const Rect.fromLTWH(15, 0, 70, 130));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round
      ..color = white ? const Color(0xff2b3044) : const Color(0xffd5d9e6);

    void draw(Path p) {
      canvas.drawPath(p, body);
      canvas.drawPath(p, line);
    }

    Path poly(List<double> xy) {
      final p = Path()..moveTo(xy[0], xy[1]);
      for (var i = 2; i < xy.length; i += 2) {
        p.lineTo(xy[i], xy[i + 1]);
      }
      return p..close();
    }

    void ball(double x, double y, double r) => draw(Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r)));
    void slab(double x, double y, double w, double h) => draw(Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), const Radius.circular(6))));

    canvas.drawOval(const Rect.fromLTWH(10, 114, 80, 20), Paint()..color = Colors.black38);

    switch (piece.toLowerCase()) {
      case 'p':
        draw(poly([40, 66, 60, 66, 72, 108, 28, 108]));
        slab(34, 60, 32, 10);
        ball(50, 46, 17);
        break;
      case 'r':
        draw(poly([33, 52, 67, 52, 72, 108, 28, 108]));
        draw(poly([24, 24, 36, 24, 36, 34, 44, 34, 44, 24, 56, 24, 56, 34, 64, 34, 64, 24, 76, 24, 73, 54, 27, 54]));
        break;
      case 'n':
        draw(Path()
          ..moveTo(29, 108)
          ..quadraticBezierTo(30, 82, 50, 62)
          ..lineTo(26, 68)
          ..quadraticBezierTo(14, 66, 20, 54)
          ..lineTo(42, 30)
          ..lineTo(46, 14)
          ..lineTo(56, 26)
          ..quadraticBezierTo(86, 36, 74, 108)
          ..close());
        canvas.drawCircle(const Offset(48, 40), 3.5, Paint()..color = line.color);
        break;
      case 'b':
        draw(poly([39, 70, 61, 70, 71, 108, 29, 108]));
        draw(Path()
          ..moveTo(50, 18)
          ..cubicTo(78, 38, 70, 62, 60, 72)
          ..lineTo(40, 72)
          ..cubicTo(30, 62, 22, 38, 50, 18)
          ..close());
        ball(50, 15, 7);
        canvas.drawLine(const Offset(44, 52), const Offset(60, 34), line);
        break;
      case 'q':
        draw(poly([37, 58, 63, 58, 73, 108, 27, 108]));
        draw(poly([30, 60, 18, 22, 36, 40, 38, 14, 50, 36, 62, 14, 64, 40, 82, 22, 70, 60]));
        for (final o in const [Offset(18, 20), Offset(38, 12), Offset(62, 12), Offset(82, 20)]) {
          ball(o.dx, o.dy, 6);
        }
        break;
      case 'k':
        draw(poly([36, 58, 64, 58, 74, 108, 26, 108]));
        draw(poly([29, 34, 71, 34, 65, 60, 35, 60]));
        draw(poly([45, 4, 55, 4, 55, 13, 65, 13, 65, 23, 55, 23, 55, 34, 45, 34, 45, 23, 35, 23, 35, 13, 45, 13]));
        break;
    }
    slab(23, 104, 54, 12);
    slab(17, 113, 66, 12);
  }

  @override
  bool shouldRepaint(PiecePainter old) => old.piece != piece;
}
