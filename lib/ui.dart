import 'package:flutter/material.dart';

import 'api.dart';

const green = Color(0xFF008A2B);
const deepGreen = Color(0xFF06351A);
const amber = Color(0xFFFFC233);

final themeMode = ValueNotifier<ThemeMode>(ThemeMode.light);

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(seedColor: green, brightness: b).copyWith(
    primary: dark ? const Color(0xFF4CD471) : green,
    onPrimary: dark ? deepGreen : Colors.white,
    surface: dark ? const Color(0xFF0E1A12) : Colors.white,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: const AppBarTheme(backgroundColor: green, foregroundColor: Colors.white, elevation: 0, scrolledUnderElevation: 0),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(backgroundColor: green, foregroundColor: Colors.white),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
  );
}

/// Ciri khas Digora: tepi tenda toko (dari logo) di bawah app bar.
class Awning extends StatelessWidget implements PreferredSizeWidget {
  const Awning({super.key});
  @override
  Size get preferredSize => const Size.fromHeight(10);
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(double.infinity, 10), painter: _AwningPainter(Theme.of(context).colorScheme.surface));
}

class _AwningPainter extends CustomPainter {
  _AwningPainter(this.back);
  final Color back;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = back);
    final n = (size.width / 30).ceil();
    final w = size.width / n;
    for (var i = 0; i < n; i++) {
      canvas.drawRRect(
        RRect.fromRectAndCorners(Rect.fromLTWH(i * w, 0, w, size.height),
            bottomLeft: Radius.circular(w / 2), bottomRight: Radius.circular(w / 2)),
        Paint()..color = green,
      );
    }
  }

  @override
  bool shouldRepaint(_AwningPainter old) => old.back != back;
}

AppBar digoraBar(String title, {List<Widget>? actions}) =>
    AppBar(title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)), actions: actions, bottom: const Awning());

/// Label harga berbentuk tag.
class PriceTag extends StatelessWidget {
  const PriceTag(this.price, {super.key, this.sold = false});
  final num price;
  final bool sold;
  @override
  Widget build(BuildContext context) => ClipPath(
        clipper: _TagClipper(),
        child: Container(
          color: sold ? Colors.grey.shade400 : amber,
          padding: const EdgeInsets.fromLTRB(22, 7, 14, 7),
          child: Text(sold ? 'TERJUAL' : rupiah(price), style: const TextStyle(color: deepGreen, fontWeight: FontWeight.w800)),
        ),
      );
}

class _TagClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..moveTo(12, 0)
    ..lineTo(s.width, 0)
    ..lineTo(s.width, s.height)
    ..lineTo(12, s.height)
    ..lineTo(0, s.height / 2)
    ..close();
  @override
  bool shouldReclip(_TagClipper old) => false;
}

class Avatar extends StatelessWidget {
  const Avatar(this.name, this.photo, {super.key, this.radius = 24});
  final String name;
  final String photo;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final color = HSLColor.fromAHSL(1, (name.hashCode % 360).toDouble(), .45, .42).toColor();
    return CircleAvatar(
      radius: radius,
      backgroundColor: color,
      backgroundImage: photo.isEmpty ? null : NetworkImage(mediaUrl(photo)),
      child: photo.isNotEmpty
          ? null
          : Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
              style: TextStyle(color: Colors.white, fontSize: radius * .8, fontWeight: FontWeight.w700)),
    );
  }
}

class Empty extends StatelessWidget {
  const Empty(this.icon, this.text, {super.key});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 56, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
          ]),
        ),
      );
}

void toast(BuildContext context, Object message) {
  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$message')));
}

/// Jalankan aksi; kalau gagal tampilkan pesannya.
Future<bool> attempt(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
    return true;
  } catch (e) {
    if (context.mounted) toast(context, e);
    return false;
  }
}

Future<T?> open<T>(BuildContext context, Widget page) => Navigator.push<T>(context, MaterialPageRoute(builder: (_) => page));

Future<bool> confirm(BuildContext context, String question, String yes) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(content: Text(question), actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(yes)),
      ]),
    ) ??
    false;

Future<String?> askText(BuildContext context, String title, {String hint = '', String initial = ''}) {
  var value = initial;
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: TextFormField(
          initialValue: initial, autofocus: true, decoration: InputDecoration(hintText: hint), onChanged: (v) => value = v),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(c, value.trim()), child: const Text('OK')),
      ],
    ),
  );
}

Future<void> report(BuildContext context, String type, String id) async {
  final reason = await askText(context, 'Lapor', hint: 'Contoh: penipuan, akun palsu');
  if (reason == null || reason.isEmpty || !context.mounted) return;
  await attempt(context, () async {
    await Api.post('/report', {'type': type, 'id': id, 'reason': reason});
    if (context.mounted) toast(context, 'Laporan terkirim ke admin');
  });
}

String rupiah(num v) => 'Rp ${v.toInt().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.')}';

String when(num ms) {
  if (ms <= 0) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(ms.toInt()), now = DateTime.now();
  String two(int n) => n.toString().padLeft(2, '0');
  if (d.year == now.year && d.month == now.month && d.day == now.day) return '${two(d.hour)}:${two(d.minute)}';
  return '${two(d.day)}/${two(d.month)}/${two(d.year % 100)}';
}

const defaultCategories = ['mobilelegends', 'freefire', 'pubg', 'roblox', 'jasa', 'lainnya'];

const _categoryStyles = <String, (String, IconData, Color)>{
  '': ('Semua', Icons.grid_view_rounded, green),
  'mobilelegends': ('Mobile Legends', Icons.shield_rounded, Color(0xFF2563EB)),
  'freefire': ('Free Fire', Icons.local_fire_department_rounded, Color(0xFFEA580C)),
  'pubg': ('PUBG', Icons.gps_fixed_rounded, Color(0xFFB45309)),
  'roblox': ('Roblox', Icons.widgets_rounded, Color(0xFFDC2626)),
  'jasa': ('Jasa', Icons.handyman_rounded, Color(0xFF7C3AED)),
  'lainnya': ('Lainnya', Icons.more_horiz_rounded, Color(0xFF475569)),
};

/// Kartu kategori berikon.
class CategoryTile extends StatelessWidget {
  const CategoryTile(this.category, {super.key, required this.selected, required this.onTap, this.count});
  final String category;
  final bool selected;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final style = _categoryStyles[category] ?? ('#$category', Icons.tag_rounded, const Color(0xFF0F766E));
    final color = style.$3;
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 86,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: selected ? color : color.withValues(alpha: .10),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(style.$2, color: selected ? Colors.white : color, size: 26),
          const SizedBox(height: 4),
          Text(style.$1,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: selected ? Colors.white : scheme.onSurface)),
          if (count != null)
            Text('$count post', style: TextStyle(fontSize: 10, color: selected ? Colors.white70 : scheme.onSurfaceVariant)),
        ]),
      ),
    );
  }
}
