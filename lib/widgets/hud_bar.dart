import 'package:flutter/material.dart';
import '../services/native_bridge.dart';
import '../theme.dart';

/// Bar status gaya X-Boost: ikon kecil + angka, tanpa kotak.
/// Urutan: CPU, RAM | suhu, baterai, jaringan | ROM, Hz.
class HudBar extends StatelessWidget {
  final DeviceStats stats;
  const HudBar({super.key, required this.stats});

  @override
  Widget build(BuildContext context) {
    final cpu = stats.cpu;
    final ramPct = stats.totalMb == 0
        ? 0
        : ((1 - stats.availMb / stats.totalMb) * 100).round();
    final hot = stats.tempC >= 42;
    final lowBat = stats.battery <= 15 && !stats.charging;
    final wifi = stats.net != 'Seluler' && stats.net != 'Offline';

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        _item(const _ChipIcon('CPU'), cpu < 0 ? '--' : '$cpu %'),
        _gap(),
        _item(const _ChipIcon('RAM'), '$ramPct %'),
        _sep(),
        _item(
            Icon(Icons.thermostat, size: 20, color: hot ? XColors.warn : Colors.white),
            '${stats.tempC.round()} °C',
            color: hot ? XColors.warn : Colors.white),
        _gap(),
        _item(_Battery(level: stats.battery, charging: stats.charging, low: lowBat),
            '${stats.battery} %',
            color: lowBat ? XColors.warn : Colors.white),
        _gap(),
        _item(
            Icon(
                wifi
                    ? Icons.wifi
                    : (stats.net == 'Offline' ? Icons.wifi_off : Icons.signal_cellular_alt),
                size: 19,
                color: Colors.white),
            stats.net),
        _sep(),
        _item(const Icon(Icons.storage_rounded, size: 18, color: Colors.white),
            '${stats.romFreeGb.toStringAsFixed(0)} G'),
        _gap(),
        _item(const _ChipIcon('Hz'),
            stats.hz <= 0 ? '--' : stats.hz.round().toString()),
      ]),
    );
  }

  Widget _item(Widget icon, String text, {Color color = Colors.white}) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      icon,
      const SizedBox(width: 5),
      Text(text,
          style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 15,
              shadows: const [Shadow(color: Colors.black, blurRadius: 4)])),
    ]);
  }

  Widget _gap() => const SizedBox(width: 13);

  Widget _sep() => Container(
        width: 1.2,
        height: 18,
        margin: const EdgeInsets.symmetric(horizontal: 12),
        color: XColors.primary.withOpacity(0.7),
      );
}

/// Ikon chip kecil berlabel (CPU / RAM / Hz), seperti pada foto referensi.
class _ChipIcon extends StatelessWidget {
  final String label;
  const _ChipIcon(this.label);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 28,
      height: 24,
      child: CustomPaint(
        painter: _PinsPainter(),
        child: Center(
          child: Container(
            width: 20,
            height: 16,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFF1A0508),
              borderRadius: BorderRadius.circular(3),
              border: Border.all(color: XColors.glow, width: 1.2),
            ),
            child: Text(label,
                style: const TextStyle(
                    fontSize: 7, fontWeight: FontWeight.w900, color: Colors.white, height: 1)),
          ),
        ),
      ),
    );
  }
}

class _PinsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = XColors.glow
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    for (final fy in [0.3, 0.5, 0.7]) {
      canvas.drawLine(Offset(0, s.height * fy), Offset(4, s.height * fy), p);
      canvas.drawLine(Offset(s.width - 4, s.height * fy), Offset(s.width, s.height * fy), p);
    }
    for (final fx in [0.3, 0.5, 0.7]) {
      canvas.drawLine(Offset(s.width * fx, 0), Offset(s.width * fx, 3), p);
      canvas.drawLine(Offset(s.width * fx, s.height - 3), Offset(s.width * fx, s.height), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Ikon baterai outline yang terisi sesuai level.
class _Battery extends StatelessWidget {
  final int level;
  final bool charging;
  final bool low;
  const _Battery({required this.level, required this.charging, required this.low});

  @override
  Widget build(BuildContext context) {
    final c = low ? XColors.warn : (charging ? XColors.good : Colors.white);
    final f = (level.clamp(0, 100)) / 100;
    return SizedBox(
      width: 13,
      height: 22,
      child: Column(children: [
        Container(width: 5, height: 2, color: c),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: c, width: 1.4),
              borderRadius: BorderRadius.circular(2.5),
            ),
            padding: const EdgeInsets.all(1.5),
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
              heightFactor: f < 0.08 ? 0.08 : f,
              widthFactor: 1,
              child: Container(color: c),
            ),
          ),
        ),
      ]),
    );
  }
}
