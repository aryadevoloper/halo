import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/native_bridge.dart';
import '../theme.dart';

class GameCard extends StatelessWidget {
  final InstalledApp app;
  final bool selected;
  final bool added; // (dipakai untuk hapus lewat tekan lama)
  final bool busy;
  final String playTime; // contoh: 0s, 12m, 1j 5m
  final double glow; // 0..1 denyut cahaya
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback onStart;

  const GameCard({
    super.key,
    required this.app,
    required this.selected,
    required this.added,
    required this.busy,
    required this.playTime,
    required this.glow,
    required this.onTap,
    required this.onStart,
    this.onLongPress,
  });

  static const double _strip = 24; // tinggi merah = setengah tinggi tombol
  static const double _btnH = 48;

  @override
  Widget build(BuildContext context) {
    final icon = app.icon;
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Stack(clipBehavior: Clip.none, children: [
          // kartu
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: selected ? XColors.primary : XColors.surface2,
                    width: selected ? 2 : 1),
                boxShadow: selected
                    ? [
                        BoxShadow(
                            color: XColors.primary.withOpacity(0.25 + 0.25 * glow),
                            blurRadius: 16 + 8 * glow)
                      ]
                    : null,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(fit: StackFit.expand, children: [
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF3A0A12), Color(0xFF0C0305)],
                      ),
                    ),
                  ),
                  if (icon != null)
                    Opacity(
                      opacity: 0.5,
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                        child: Transform.scale(
                          scale: 3.4,
                          child: Image.memory(icon, fit: BoxFit.cover, gaplessPlayback: true),
                        ),
                      ),
                    ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, XColors.bg.withOpacity(0.7)],
                      ),
                    ),
                  ),
                  Align(
                    alignment: const Alignment(0, -0.35),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: icon != null
                          ? Image.memory(icon, width: 84, height: 84, gaplessPlayback: true)
                          : const Icon(Icons.sports_esports, size: 72, color: XColors.primary),
                    ),
                  ),
                  // waktu main, di atas strip merah
                  Positioned(
                    left: 12,
                    bottom: _strip + 4,
                    child: Text('WAKTU $playTime',
                        style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: Colors.white70,
                            shadows: [Shadow(color: Colors.black, blurRadius: 4)])),
                  ),
                  // strip merah tipis; berhenti di tengah tombol Mulai
                  Positioned(
                    left: 0,
                    bottom: 0,
                    right: selected ? 56 : 0,
                    height: _strip,
                    child: ClipPath(
                      clipper: _SlantClipper(selected ? 14 : 0),
                      child: Container(
                        padding: const EdgeInsets.only(left: 12, right: 18),
                        alignment: Alignment.centerLeft,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [
                            XColors.primaryDeep.withOpacity(0.95),
                            XColors.primary,
                          ]),
                        ),
                        child: Text(app.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
          // tombol Mulai: separuh di atas merah, separuh menembus keluar
          if (selected)
            Positioned(
              right: 10,
              bottom: 2 + (_strip - _btnH) / 2,
              child: _startButton(),
            ),
        ]),
      ),
    );
  }

  Widget _startButton() {
    return GestureDetector(
      onTap: busy ? null : onStart,
      child: Transform(
        transform: Matrix4.skewX(-0.22),
        child: Container(
          height: _btnH,
          padding: const EdgeInsets.symmetric(horizontal: 22),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            boxShadow: [
              BoxShadow(color: XColors.primary.withOpacity(0.7), blurRadius: 14),
              BoxShadow(color: Colors.white.withOpacity(0.3), blurRadius: 8),
            ],
          ),
          child: busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5, color: XColors.primary))
              : const Text('Mulai',
                  style: TextStyle(
                      color: XColors.primaryDeep, fontWeight: FontWeight.w900, fontSize: 17)),
        ),
      ),
    );
  }
}

/// Potong sisi kanan miring (sejajar tombol Mulai).
class _SlantClipper extends CustomClipper<Path> {
  final double slant;
  _SlantClipper(this.slant);

  @override
  Path getClip(Size s) => Path()
    ..moveTo(0, 0)
    ..lineTo(s.width, 0)
    ..lineTo(s.width - slant, s.height)
    ..lineTo(0, s.height)
    ..close();

  @override
  bool shouldReclip(_SlantClipper o) => o.slant != slant;
}
