import 'package:flutter/material.dart';
import '../services/native_bridge.dart';
import '../theme.dart';
import 'home_screen.dart';

class PermissionScreen extends StatefulWidget {
  const PermissionScreen({super.key});

  @override
  State<PermissionScreen> createState() => _PermissionScreenState();
}

class _Item {
  final String key, title, desc;
  final IconData icon;
  const _Item(this.key, this.title, this.desc, this.icon);
}

const _items = [
  _Item('overlay', 'Tampil di atas aplikasi lain',
      'Untuk menampilkan FPS dan CPU di atas game.', Icons.layers),
  _Item('dnd', 'Akses Jangan Ganggu',
      'Untuk memblokir notifikasi yang mengganggu saat bermain.',
      Icons.do_not_disturb_on),
  _Item('usage', 'Akses penggunaan aplikasi',
      'Untuk mendeteksi game yang berjalan agar boost berhenti otomatis.',
      Icons.data_usage),
  _Item('notif', 'Notifikasi',
      'Untuk layanan boost yang berjalan di latar belakang.',
      Icons.notifications_active),
];

class _PermissionScreenState extends State<PermissionScreen>
    with WidgetsBindingObserver {
  Map<String, bool> _p = {};
  bool _went = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final p = await NativeBridge.permissions();
    if (!mounted) return;
    setState(() => _p = p);
    if (p.isNotEmpty && p.values.every((e) => e) && !_went) {
      _went = true;
      Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const HomeScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final granted = _items.where((i) => _p[i.key] == true).length;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const Icon(Icons.bolt, color: XColors.primary, size: 30),
                const SizedBox(width: 8),
                const Text('Izin yang dibutuhkan',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                const Spacer(),
                Text('$granted/${_items.length}',
                    style: const TextStyle(color: XColors.textDim)),
              ]),
              const SizedBox(height: 4),
              const Text('Aktifkan semuanya agar fokus game berjalan penuh.',
                  style: TextStyle(color: XColors.textDim)),
              const SizedBox(height: 14),
              Expanded(
                child: GridView.count(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 3.4,
                  children: _items.map(_tile).toList(),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => const HomeScreen())),
                  child: const Text('Lanjut tanpa semua izin'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tile(_Item i) {
    final ok = _p[i.key] == true;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: XColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: ok ? XColors.good.withOpacity(0.6) : XColors.surface2),
      ),
      child: Row(children: [
        Icon(i.icon, color: ok ? XColors.good : XColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(i.title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              Text(i.desc,
                  style: const TextStyle(color: XColors.textDim, fontSize: 11),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        const SizedBox(width: 8),
        ok
            ? const Icon(Icons.check_circle, color: XColors.good)
            : FilledButton(
                onPressed: () async {
                  await NativeBridge.openPermission(i.key);
                  _refresh();
                },
                child: const Text('Izinkan'),
              ),
      ]),
    );
  }
}
