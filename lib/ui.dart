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
    appBarTheme: AppBarTheme(backgroundColor: scheme.surface, foregroundColor: scheme.onSurface, elevation: 0, scrolledUnderElevation: 1),
    cardTheme: CardThemeData(elevation: 0, color: scheme.surfaceContainerHighest.withValues(alpha: .45)),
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
    AppBar(title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)), actions: actions);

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

/// Popup kecil di tengah layar, hilang sendiri.
void toast(BuildContext context, Object message) {
  if (!context.mounted) return;
  final entry = OverlayEntry(
    builder: (c) => IgnorePointer(
      child: SafeArea(
        child: Align(
        alignment: const Alignment(0, .7),
        child: Material(
          elevation: 8,
          borderRadius: BorderRadius.circular(18),
          color: Theme.of(c).colorScheme.surface,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('$message', textAlign: TextAlign.center),
              ]),
            ),
          ),
        ),
      ),
      ),
    ),
  );
  Overlay.of(context, rootOverlay: true).insert(entry);
  Future<void>.delayed(const Duration(seconds: 2), entry.remove);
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

const defaultCategories = [
  'mobilelegends', 'freefire', 'pubg', 'roblox', 'genshin', 'valorant', 'codm', 'efootball', 'fcmobile', 'clashofclans',
  'honorofkings', 'pointblank', 'steam', 'topup', 'voucher', 'joki', 'jasa', 'gadget', 'lainnya',
];

const _categoryNames = {
  '': 'Semua', 'mobilelegends': 'Mobile Legends', 'freefire': 'Free Fire', 'pubg': 'PUBG', 'roblox': 'Roblox',
  'genshin': 'Genshin Impact', 'valorant': 'Valorant', 'codm': 'COD Mobile', 'efootball': 'eFootball',
  'fcmobile': 'FC Mobile', 'clashofclans': 'Clash of Clans', 'honorofkings': 'Honor of Kings',
  'pointblank': 'Point Blank', 'steam': 'Steam', 'topup': 'Top Up', 'voucher': 'Voucher', 'joki': 'Joki',
  'jasa': 'Jasa', 'gadget': 'Gadget', 'lainnya': 'Lainnya',
};

/// Kategori teks saja.
class CategoryTile extends StatelessWidget {
  const CategoryTile(this.category, {super.key, required this.selected, required this.onTap});
  final String category;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ChoiceChip(
        label: Text(_categoryNames[category] ?? '#$category'),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => onTap(),
      );
}

/// Pilihan pertama tetap di kiri, sisanya bisa digeser.
class ChipRow extends StatelessWidget {
  const ChipRow({super.key, required this.first, required this.rest});
  final Widget first;
  final List<Widget> rest;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 52,
        child: Row(children: [
          const SizedBox(width: 12),
          first,
          const SizedBox(width: 8),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [for (final w in rest) Padding(padding: const EdgeInsets.only(right: 8), child: w)]),
            ),
          ),
        ]),
      );
}
