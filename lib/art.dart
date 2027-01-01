import 'package:flutter/material.dart';

// Gradasi radial supaya bentuk terlihat bulat seperti 3D.
Paint ball(Rect r, Color light, Color dark) => Paint()
  ..shader = RadialGradient(
          center: const Alignment(-.35, -.45),
          radius: .85,
          colors: [light, dark])
      .createShader(r);

const orange1 = Color(0xFFFFC777), orange2 = Color(0xFFD9701C);
const cream1 = Color(0xFFFFFFFF), cream2 = Color(0xFFF1D5AE);

void oval(Canvas c, double x, double y, double w, double h,
    [Color a = orange1, Color b = orange2]) {
  final r = Rect.fromCenter(center: Offset(x, y), width: w, height: h);
  c.drawOval(r, ball(r, a, b));
}

Paint line(Color color, double width) => Paint()
  ..color = color
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..style = PaintingStyle.stroke;

class CatPainter extends CustomPainter {
  final bool asleep;
  const CatPainter({this.asleep = false});

  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 200, s.height / 220);
    oval(c, 100, 207, 130, 18, Colors.black26, Colors.transparent);
    // ekor
    c.drawPath(
        Path()
          ..moveTo(140, 180)
          ..cubicTo(200, 190, 195, 125, 170, 120),
        line(orange2, 20));
    oval(c, 100, 160, 100, 95);
    oval(c, 100, 170, 60, 68, cream1, cream2);
    oval(c, 75, 200, 36, 24, cream1, cream2);
    oval(c, 125, 200, 36, 24, cream1, cream2);
    for (final d in [-1.0, 1.0]) {
      final ear = Path()
        ..moveTo(100 + d * 72, 70)
        ..quadraticBezierTo(100 + d * 75, 0, 100 + d * 60, 10)
        ..lineTo(100 + d * 20, 35);
      c.drawPath(ear, Paint()..color = orange2);
      c.drawCircle(Offset(100 + d * 55, 35), 11,
          Paint()..color = const Color(0xFFFFA8A8));
    }
    oval(c, 100, 85, 150, 120);
    oval(c, 100, 112, 80, 48, cream1, cream2);
    for (final x in [82.0, 100.0, 118.0]) {
      c.drawLine(Offset(x, 30), Offset(x, 46), line(orange2, 6));
    }
    for (final x in [68.0, 132.0]) {
      if (asleep) {
        c.drawArc(Rect.fromLTWH(x - 13, 74, 26, 18), 0, 3.14, false,
            line(Colors.brown.shade800, 4));
      } else {
        oval(c, x, 86, 30, 36, const Color(0xFF6B4A2E), Colors.black);
        c.drawCircle(Offset(x - 5, 78), 6, Paint()..color = Colors.white);
        c.drawCircle(Offset(x + 6, 94), 3, Paint()..color = Colors.white);
      }
      oval(c, x < 100 ? 48 : 152, 110, 24, 14, const Color(0xAAFF8F8F),
          Colors.transparent);
    }
    oval(c, 100, 104, 14, 10, const Color(0xFFFFA0A0), const Color(0xFFD9606A));
    final mouth = line(Colors.brown, 2.5);
    c.drawArc(const Rect.fromLTWH(88, 105, 12, 12), 0, 3.14, false, mouth);
    c.drawArc(const Rect.fromLTWH(100, 105, 12, 12), 0, 3.14, false, mouth);
  }

  @override
  bool shouldRepaint(CatPainter old) => old.asleep != asleep;
}

class EggPainter extends CustomPainter {
  const EggPainter();
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 150, s.height / 190);
    for (final d in [-1.0, 1.0]) {
      c.drawPath(
          Path()
            ..moveTo(75 + d * 55, 60)
            ..lineTo(75 + d * 48, 5)
            ..lineTo(75 + d * 12, 22),
          Paint()..color = orange2);
    }
    final shape = Path()
      ..moveTo(75, 10)
      ..cubicTo(125, 10, 148, 90, 145, 120)
      ..cubicTo(140, 210, 10, 210, 5, 120)
      ..cubicTo(2, 90, 25, 10, 75, 10);
    c.drawPath(shape, ball(const Rect.fromLTWH(0, 0, 150, 190), cream1, cream2));
    for (final y in [50.0, 66.0, 82.0]) {
      c.drawLine(Offset(112, y), Offset(132, y + 8), line(orange2, 7));
    }
    // jejak kaki
    oval(c, 70, 130, 38, 32);
    for (final o in const [Offset(45, 108), Offset(62, 95), Offset(82, 95), Offset(98, 110)]) {
      oval(c, o.dx, o.dy, 15, 17);
    }
  }

  @override
  bool shouldRepaint(EggPainter old) => false;
}

class BedPainter extends CustomPainter {
  const BedPainter();
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    oval(c, w / 2, h * .6, w, h * .8, const Color(0xFFFFB3C8), const Color(0xFFC94F78));
    oval(c, w / 2, h * .5, w * .75, h * .45, cream1, const Color(0xFFFFCFDD));
  }

  @override
  bool shouldRepaint(BedPainter old) => false;
}

class TubPainter extends CustomPainter {
  const TubPainter();
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final tub = RRect.fromLTRBAndCorners(10, h * .35, w - 10, h,
        bottomLeft: const Radius.circular(70), bottomRight: const Radius.circular(70));
    c.drawRRect(tub, ball(tub.outerRect, cream1, const Color(0xFFB9CBE0)));
    for (var i = 0; i < 12; i++) {
      oval(c, 22 + i * (w - 44) / 11, h * .35 - (i % 3) * 8, 36, 36, cream1,
          const Color(0xFFBFE6FF));
    }
  }

  @override
  bool shouldRepaint(TubPainter old) => false;
}
