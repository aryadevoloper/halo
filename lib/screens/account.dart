import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../ui.dart';
import 'auth.dart';
import 'market.dart';

class AccountPage extends StatefulWidget {
  const AccountPage({super.key});
  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  Future<void> setDark(bool on) async {
    themeMode.value = on ? ThemeMode.dark : ThemeMode.light;
    final p = await SharedPreferences.getInstance();
    await p.setBool('dark', on);
    if (mounted) setState(() {});
  }

  Widget item(IconData icon, String title, VoidCallback onTap) =>
      ListTile(leading: Icon(icon), title: Text(title), trailing: const Icon(Icons.chevron_right), onTap: onTap);

  @override
  Widget build(BuildContext context) {
    final me = Api.me;
    return Scaffold(
      appBar: digoraBar('Akun'),
      body: ListView(children: [
        const SizedBox(height: 16),
        Center(child: Avatar('${me['name']}', '${me['photo'] ?? ''}', radius: 52)),
        const SizedBox(height: 10),
        Center(child: Text('${me['name']}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
        Center(child: Text('@${me['username']}')),
        Center(child: Text('${me['email']}')),
        const SizedBox(height: 12),
        item(Icons.edit_outlined, 'Edit profil', () async {
          await open(context, const ProfileFormPage());
          if (mounted) setState(() {});
        }),
        item(Icons.sell_outlined, 'Postingan saya', () => open(context, Scaffold(appBar: digoraBar('Postingan saya'), body: PostList(query: 'user=${me['id']}')))),
        item(Icons.block, 'Akun diblokir', () => open(context, const BlockedPage())),
        SwitchListTile(
          secondary: const Icon(Icons.dark_mode_outlined),
          title: const Text('Mode gelap'),
          value: themeMode.value == ThemeMode.dark,
          onChanged: setDark,
        ),
        item(Icons.shield_outlined, 'Tips jual beli aman', () => showDialog<void>(
              context: context,
              builder: (_) => const AlertDialog(
                title: Text('Jual beli aman'),
                content: Text('• Jangan berikan kode OTP ke siapa pun.\n'
                    '• Cek profil dan postingan penjual.\n'
                    '• Untuk harga besar, pakai rekber yang kamu percaya.\n'
                    '• Ganti email dan password akun game setelah membeli.\n'
                    '• Laporkan akun yang mencurigakan.'),
              ),
            )),
        item(Icons.info_outline, 'Tentang Digora', () => showAboutDialog(context: context, applicationName: 'Digora', applicationVersion: '1.1.0')),
        const Divider(),
        item(Icons.logout, 'Keluar', () async {
          if (!await confirm(context, 'Keluar dari akun ini?', 'Keluar')) return;
          try {
            await Api.post('/logout');
          } catch (_) {}
          await Api.clear();
        }),
        item(Icons.delete_forever_outlined, 'Hapus akun', () async {
          if (!await confirm(context, 'Hapus akun permanen? Postingan, chat pribadi, serta grup dan saluran milikmu ikut terhapus.', 'Hapus')) return;
          if (!context.mounted) return;
          await attempt(context, () async {
            await Api.post('/me/delete');
            await Api.clear();
          });
        }),
      ]),
    );
  }
}

class BlockedPage extends StatefulWidget {
  const BlockedPage({super.key});
  @override
  State<BlockedPage> createState() => _BlockedPageState();
}

class _BlockedPageState extends State<BlockedPage> {
  List<dynamic> list = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    await attempt(context, () async {
      final r = await Api.get('/blocked') as List<dynamic>;
      if (mounted) setState(() => list = r);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: digoraBar('Akun diblokir'),
        body: list.isEmpty
            ? const Empty(Icons.block, 'Tidak ada akun yang diblokir')
            : ListView(children: [
                for (final u in list)
                  ListTile(
                    leading: Avatar('${u['name']}', '${u['photo']}'),
                    title: Text('${u['name']}'),
                    trailing: TextButton(
                      onPressed: () async {
                        await attempt(context, () async {
                          await Api.setMe(Map<String, dynamic>.from(await Api.post('/block', {'id': u['id'], 'on': false})));
                        });
                        await load();
                      },
                      child: const Text('Buka'),
                    ),
                  ),
              ]),
      );
}
