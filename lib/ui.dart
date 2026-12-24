import 'dart:async';
import 'package:flutter/material.dart';
import 'main.dart';

// Satu konsep untuk seluruh aplikasi: latar krem-emas, kotak & tombol putih, satu warna aksen.
const bg = Color(0xfffcf1de);
const ink = Color(0xff2b2416);
const muted = Color(0xff7d7260);
const line = Color(0xffeadcbc);
const soft = Color(0xfffbf5e8);
const danger = Color(0xffd63447);
const good = Color(0xff178a50);

/// Diisi dari main.dart supaya semua tombol bersuara klik.
VoidCallback? clickSound;

const _shadow = [BoxShadow(color: Color(0x14101a33), blurRadius: 12, offset: Offset(0, 4))];

/// Kotak putih
class Box extends StatelessWidget {
  final Widget child;
  final Color? active;
  final EdgeInsets padding;
  const Box({super.key, required this.child, this.active, this.padding = const EdgeInsets.all(12)});
  @override
  Widget build(BuildContext context) => AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: active ?? line, width: active == null ? 1 : 2), boxShadow: _shadow),
      child: Material(type: MaterialType.transparency, child: Padding(padding: padding, child: child)));
}

enum Kind { main, plain, danger }

/// Satu-satunya bentuk tombol: putih, sudut 12, tinggi 40.
class Btn extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final Kind kind;
  final int badge;
  const Btn(this.label, {super.key, this.icon, required this.onTap, this.kind = Kind.plain, this.badge = 0});
  @override
  State<Btn> createState() => _BtnState();
}

class _BtnState extends State<Btn> {
  bool down = false;
  @override
  Widget build(BuildContext context) {
    final off = widget.onTap == null;
    final color = off
        ? const Color(0xffa9aebc)
        : widget.kind == Kind.main
            ? accent
            : widget.kind == Kind.danger
                ? danger
                : ink;
    final border = off || widget.kind == Kind.plain ? line : color;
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
        child: AnimatedScale(
            scale: down ? 0.96 : 1,
            duration: const Duration(milliseconds: 80),
            child: Stack(clipBehavior: Clip.none, fit: StackFit.passthrough, children: [
              Container(
                    height: 40,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                        color: down ? soft : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: border, width: widget.kind == Kind.plain ? 1.2 : 1.8),
                        boxShadow: off || down ? null : _shadow),
                    child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                      if (widget.icon != null) Icon(widget.icon, size: 19, color: color),
                      if (widget.icon != null && widget.label.isNotEmpty) const SizedBox(width: 7),
                      if (widget.label.isNotEmpty) Flexible(child: Text(widget.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13))),
                    ])),
              if (widget.badge > 0) Positioned(top: -5, right: -5, child: Badge(label: Text('${widget.badge}'))),
            ])));
  }
}

InputDecoration input(String hint, IconData icon) => InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: muted, fontSize: 13),
    counterText: '',
    isDense: true,
    filled: true,
    fillColor: Colors.white,
    prefixIcon: Icon(icon, size: 19, color: muted),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: line, width: 1.2)),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: accent, width: 1.8)));

/// Dialog putih dengan judul
Future<T?> popup<T>(BuildContext context, {required String title, required Widget Function(BuildContext) builder, double width = 380}) => showDialog<T>(
    context: context,
    barrierColor: const Color(0x8a101425),
    builder: (c) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(10),
        child: SizedBox(
            width: width,
            child: Box(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(children: [
                    Expanded(child: Text(title, style: const TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w800))),
                    IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.close, color: muted), onPressed: () => Navigator.pop(c)),
                  ]),
                  const SizedBox(height: 8),
                  builder(c),
                ]))))));

OverlayEntry? _tip;
Timer? _tipTimer;

/// Pesan kecil di atas layar, hilang sendiri dan tidak menghalangi sentuhan.
void tip(BuildContext context, String text) {
  _tipTimer?.cancel();
  _tip?.remove();
  final entry = OverlayEntry(
      builder: (_) => Positioned(
          top: 6,
          left: 0,
          right: 0,
          child: IgnorePointer(
              child: Center(
                  child: Material(
                      type: MaterialType.transparency,
                      child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(color: const Color(0xdd101425), borderRadius: BorderRadius.circular(20)),
                          child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)))))))) ;
  _tip = entry;
  Overlay.of(context, rootOverlay: true).insert(entry);
  _tipTimer = Timer(const Duration(milliseconds: 1600), () {
    entry.remove();
    if (_tip == entry) _tip = null;
  });
}
