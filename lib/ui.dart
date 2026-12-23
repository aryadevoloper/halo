import 'package:flutter/material.dart';
import 'emoji.dart';
import 'main.dart';

/// Diisi dari main.dart supaya semua tombol bersuara klik.
VoidCallback? clickSound;
const ink = Color(0xff1e0b36);

/// Kotak kaca premium
class Glass extends StatelessWidget {
  final Widget child;
  final Color? glow;
  final EdgeInsets padding;
  final double radius;
  const Glass({super.key, required this.child, this.glow, this.padding = const EdgeInsets.all(12), this.radius = 22});
  @override
  Widget build(BuildContext context) => AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [themes[theme.value].top.withOpacity(0.96), ungu.withOpacity(0.97)]),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: glow ?? Colors.white.withOpacity(0.18), width: glow == null ? 1.2 : 2.4),
          boxShadow: [BoxShadow(color: glow?.withOpacity(0.5) ?? Colors.black54, blurRadius: glow == null ? 14 : 18, offset: const Offset(0, 5))]),
      // Material supaya Switch, TextField dan efek sentuh jalan di dalam kotak
      child: Material(type: MaterialType.transparency, child: Padding(padding: padding, child: child)));
}

enum Tone { gold, green, red, blue, dark }

const _tones = {
  Tone.gold: [Color(0xffffe97a), Color(0xffffa200), Color(0xff9a5200)],
  Tone.green: [Color(0xff8dfb8d), Color(0xff1fae52), Color(0xff0c6b2e)],
  Tone.red: [Color(0xffff8a94), Color(0xffd92b45), Color(0xff851024)],
  Tone.blue: [Color(0xff8fd3ff), Color(0xff2f74e6), Color(0xff174292)],
  Tone.dark: [Color(0xff6b5a8c), Color(0xff382a55), Color(0xff1a102e)],
};

/// Tombol 3D yang masuk saat ditekan
class GameButton extends StatefulWidget {
  final String label;
  final String? emoji;
  final VoidCallback? onTap;
  final Tone tone;
  final double height;
  const GameButton(this.label, {super.key, this.emoji, required this.onTap, this.tone = Tone.gold, this.height = 42});
  @override
  State<GameButton> createState() => _GameButtonState();
}

class _GameButtonState extends State<GameButton> {
  bool down = false;
  @override
  Widget build(BuildContext context) {
    final off = widget.onTap == null;
    final c = _tones[off ? Tone.dark : widget.tone]!;
    final text = widget.tone == Tone.gold && !off ? ink : Colors.white;
    return GestureDetector(
        onTapDown: (_) => setState(() => down = true),
        onTapCancel: () => setState(() => down = false),
        onTapUp: (_) => setState(() => down = false),
        onTap: off
            ? null
            : () {
                clickSound?.call();
                widget.onTap!();
              },
        child: Opacity(
            opacity: off ? 0.6 : 1,
            child: AnimatedContainer(
                duration: const Duration(milliseconds: 80),
                height: widget.height,
                margin: EdgeInsets.only(top: down ? 4 : 0, bottom: down ? 0 : 4),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c[0], c[1]]),
                    borderRadius: BorderRadius.circular(widget.height / 2),
                    border: Border.all(color: Colors.white.withOpacity(0.45)),
                    boxShadow: [BoxShadow(color: c[2], offset: Offset(0, down ? 0 : 4))]),
                child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (widget.emoji != null) ...[Emo(widget.emoji!, widget.height * 0.6), const SizedBox(width: 6)],
                  Flexible(child: Text(widget.label, overflow: TextOverflow.ellipsis, style: TextStyle(color: text, fontWeight: FontWeight.w900, fontSize: widget.height * 0.34, letterSpacing: 0.4))),
                ]))));
  }
}

/// Tombol bulat berisi emoji 3D
class EmoButton extends StatelessWidget {
  final String emoji;
  final VoidCallback? onTap;
  final double size;
  final int badge;
  const EmoButton(this.emoji, this.onTap, {super.key, this.size = 42, this.badge = 0});
  @override
  Widget build(BuildContext context) => GestureDetector(
      onTap: onTap == null
          ? null
          : () {
              clickSound?.call();
              onTap!();
            },
      child: Opacity(
          opacity: onTap == null ? 0.4 : 1,
          child: Badge(
              isLabelVisible: badge > 0,
              label: Text('$badge'),
              child: Container(
                  width: size,
                  height: size,
                  margin: const EdgeInsets.all(2),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [themes[theme.value].top, ungu]),
                      border: Border.all(color: gold.withOpacity(0.8), width: 1.5),
                      boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 3))]),
                  child: Emo(emoji, size * 0.6)))));
}

InputDecoration fancyInput(String hint, String emoji) => InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: Colors.white38),
    counterText: '',
    isDense: true,
    filled: true,
    fillColor: Colors.black45,
    prefixIcon: Padding(padding: const EdgeInsets.all(9), child: Emo(emoji, 22)),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: Colors.white24)),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide(color: gold, width: 2)));

/// Dialog premium dengan judul + emoji
Future<T?> popup<T>(BuildContext context, {required String emoji, required String title, required Widget Function(BuildContext) builder, double width = 380}) => showDialog<T>(
    context: context,
    barrierColor: Colors.black.withOpacity(0.7),
    builder: (c) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(10),
        child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.7, end: 1),
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutBack,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: SizedBox(
                width: width,
                child: Glass(
                    glow: gold,
                    child: SingleChildScrollView(
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Row(children: [
                        Emo(emoji, 34),
                        const SizedBox(width: 8),
                        Expanded(child: Text(title, style: TextStyle(color: gold, fontSize: 19, fontWeight: FontWeight.w900))),
                        IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.close, color: Colors.white70), onPressed: () => Navigator.pop(c)),
                      ]),
                      const SizedBox(height: 8),
                      builder(c),
                    ])))))));
