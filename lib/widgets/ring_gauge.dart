import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme.dart';

/// Gauge melingkar bergaya neon merah (CPU, RAM, FPS, ROM).
class RingGauge extends StatelessWidget {
  final double value; // 0..1
  final String text;
  final String label;
  final Color color;
  final double size;

  const RingGauge({
    super.key,
    required this.value,
    required this.text,
    required this.label,
    this.color = XColors.primary,
    this.size = 58,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(value.clamp(0.0, 1.0).toDouble(), color),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(text,
                  style: TextStyle(
                      fontSize: size * 0.27,
                      fontWeight: FontWeight.w800,
                      fontStyle: FontStyle.italic,
                      height: 1.05)),
              Text(label,
                  style: TextStyle(
                      fontSize: size * 0.16, color: XColors.textDim, height: 1.0)),
            ],
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double v;
  final Color color;
  _RingPainter(this.v, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 4;
    final rect = Rect.fromCircle(center: c, radius: r);

    canvas.drawCircle(
        c, r + 3, Paint()..color = color.withOpacity(0.10)..style = PaintingStyle.stroke..strokeWidth = 1);
    canvas.drawCircle(
        c, r, Paint()..color = Colors.white.withOpacity(0.10)..style = PaintingStyle.stroke..strokeWidth = 5);

    if (v <= 0) return;
    final sweep = 2 * math.pi * v;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: 2 * math.pi,
        colors: [color.withOpacity(0.35), color, color],
        stops: const [0.0, 0.8, 1.0],
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect);
    canvas.drawArc(rect, -math.pi / 2, sweep, false, arc);
    // glow tipis
    canvas.drawArc(
        rect,
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..color = color.withOpacity(0.25)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.v != v || o.color != color;
}
