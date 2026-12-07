import 'package:flutter/material.dart';
import '../services/native_bridge.dart';
import '../theme.dart';

/// Tombol "i" di pojok bawah: kredit pembuat.
Future<void> showCreditDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: XColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: XColors.primary, width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Image.asset('assets/images/xlogo.png', height: 70),
          const SizedBox(height: 8),
          Image.asset('assets/images/xboost_wordmark.png', height: 34),
          const SizedBox(height: 14),
          const Text('Dibuat oleh',
              style: TextStyle(fontSize: 12, color: XColors.textDim)),
          const SizedBox(height: 2),
          const Text(kDeveloper,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          GestureDetector(
            onTap: () => NativeBridge.openUrl(kWebsiteUrl),
            child: const Text(kWebsite,
                style: TextStyle(
                    color: XColors.glow,
                    decoration: TextDecoration.underline,
                    decorationColor: XColors.glow)),
          ),
          const SizedBox(height: 6),
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('Tutup')),
        ]),
      ),
    ),
  );
}

/// Tombol pengaturan: status izin + penjelasan cara kerja CPU dan FPS.
Future<void> showSettingsDialog(BuildContext context) {
  return showDialog<void>(context: context, builder: (_) => const _SettingsDialog());
}

class _SettingsDialog extends StatefulWidget {
  const _SettingsDialog();

  @override
  State<_SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<_SettingsDialog> with WidgetsBindingObserver {
  Map<String, bool> _p = {};

  static const _items = [
    ['overlay', 'Tampil di atas aplikasi lain', 'Untuk overlay FPS dan CPU di atas game.'],
    ['dnd', 'Akses Jangan Ganggu', 'Memblokir notifikasi saat bermain.'],
    ['usage', 'Akses penggunaan aplikasi', 'Overlay berhenti sendiri saat game ditutup, dan hitung waktu main.'],
    ['notif', 'Notifikasi', 'Untuk layanan boost yang berjalan.'],
  ];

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
    if (mounted) setState(() => _p = p);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: XColors.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 60, vertical: 16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: XColors.primary, width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Pengaturan',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            for (final i in _items) _row(i[0], i[1], i[2]),
            const Divider(height: 22),
            const Text('Cara kerja (tanpa root, tanpa Shizuku)',
                style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text(
              'FPS: dihitung dari berapa kali layar diperbarui tiap detik lewat rekam layar '
              'resmi Android. Gambar tidak disimpan dan tidak dikirim, hanya dihitung. '
              'Android akan menampilkan jendela izin setiap kali Mulai ditekan: pilih '
              '"Seluruh layar" lalu "Mulai sekarang". Kalau ditolak, FPS tampil "--".\n\n'
              'CPU: dibaca dari beban sistem kalau HP mengizinkan, kalau tidak dari '
              'perkiraan kecepatan clock tiap core. Jadi angkanya perkiraan. Di beberapa '
              'HP tetap "--".',
              style: TextStyle(fontSize: 12, color: XColors.textDim, height: 1.35),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                  onPressed: () => Navigator.pop(context), child: const Text('Tutup')),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _row(String key, String title, String desc) {
    final ok = _p[key] == true;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Icon(ok ? Icons.check_circle : Icons.radio_button_unchecked,
            color: ok ? XColors.good : XColors.primary, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(desc, style: const TextStyle(fontSize: 11, color: XColors.textDim)),
          ]),
        ),
        if (!ok)
          FilledButton(
            onPressed: () async {
              await NativeBridge.openPermission(key);
              _refresh();
            },
            child: const Text('Izinkan'),
          ),
      ]),
    );
  }
}
