import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Bar loading miring bergaya game, dengan kilau yang bergerak.
class HoldBar extends StatefulWidget {
  final double value; // 0..1
  const HoldBar({super.key, required this.value});

  @override
  State<HoldBar> createState() => _HoldBarState();
}

class _HoldBarState extends State<HoldBar> with SingleTickerProviderStateMixin {
  late final AnimationController _shine =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();

  @override
  void dispose() {
    _shine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = math.max(0.0, math.min(1.0, widget.value));
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.skewX(-0.45),
      child: Container(
        height: 16,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: const Color(0xAA000814),
          border: Border.all(color: C.blueLight, width: 1.5),
          boxShadow: [BoxShadow(color: C.blue.withAlpha(130), blurRadius: 14)],
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            return Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: box.maxWidth * v,
                height: double.infinity,
                child: ClipRect(
                  child: Stack(
                    children: [
                      const Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: [C.blue, C.blueLight]),
                          ),
                        ),
                      ),
                      AnimatedBuilder(
                        animation: _shine,
                        builder: (context, _) => Align(
                          alignment: Alignment(-1.6 + 3.2 * _shine.value, 0),
                          child: Container(width: 36, color: Colors.white.withAlpha(95)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
