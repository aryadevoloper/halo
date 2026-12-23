import 'package:flutter/material.dart';
import 'main.dart';
import 'ui.dart';

/// Arah gelembung pesan dari profil.
enum Arah { kanan, kiri, atas, bawah, dalam }

/// Tombol ikon kecil untuk pojok kanan atas.
class IconBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final int badge;
  final Color color;
  const IconBtn(this.icon, {super.key, required this.onTap, this.badge = 0, this.color = ink});

  @override
  Widget build(BuildContext context) => GestureDetector(
      onTap: onTap == null
          ? null
          : () {
              clickSound?.call();
              onTap!();
            },
      child: Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Stack(clipBehavior: Clip.none, children: [
            Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: line, width: 1.2), boxShadow: const [BoxShadow(color: Color(0x22101a33), blurRadius: 8, offset: Offset(0, 3))]),
                child: Icon(icon, size: 20, color: onTap == null ? const Color(0xffa9aebc) : color)),
            if (badge > 0) Positioned(top: -4, right: -4, child: Badge(label: Text('$badge'))),
          ])));
}

/// Gelembung pesan yang muncul dengan animasi.
class Bubble extends StatelessWidget {
  final String text;
  const Bubble({super.key, required this.text});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutBack,
      builder: (_, v, child) => Transform.scale(scale: v, child: child),
      child: Material(
          type: MaterialType.transparency,
          child: Container(
              constraints: const BoxConstraints(maxWidth: 150),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: accent, width: 1.5), boxShadow: const [BoxShadow(color: Color(0x33101425), blurRadius: 8, offset: Offset(0, 3))]),
              child: Text(text, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ink, fontSize: 11, fontWeight: FontWeight.w700)))));
}

/// Bungkus profil berukuran tetap supaya gelembungnya menempel di sampingnya.
Widget withBubble({required Widget child, required double width, required double height, required Map? message, required Arah arah}) {
  Widget? bubble;
  if (message != null) {
    final b = Bubble(key: ValueKey(message['n']), text: '${message['text']}');
    switch (arah) {
      case Arah.kanan:
        bubble = Positioned(left: width + 4, top: 2, width: 150, child: Align(alignment: Alignment.centerLeft, child: b));
        break;
      case Arah.kiri:
        bubble = Positioned(right: width + 4, top: 2, width: 150, child: Align(alignment: Alignment.centerRight, child: b));
        break;
      case Arah.atas:
        bubble = Positioned(left: -30, right: -30, bottom: height + 2, child: Center(child: b));
        break;
      case Arah.bawah:
        bubble = Positioned(left: -30, right: -30, top: height + 2, child: Center(child: b));
        break;
      case Arah.dalam:
        bubble = Positioned(left: 2, right: 2, top: 6, child: Center(child: b));
        break;
    }
  }
  return SizedBox(width: width, height: height, child: Stack(clipBehavior: Clip.none, children: [Positioned.fill(child: child), if (bubble != null) bubble]));
}
