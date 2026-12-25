import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../ui.dart';
import 'auth.dart';
import 'folders.dart';
import 'market.dart';
import 'rooms.dart';

/// Jumlah followers, mengikuti, dan like. Follow = kontak tersimpan.
class Stats extends StatefulWidget {
  const Stats(this.id, {super.key, this.followButton = false, this.below});
  final Widget? below;
  final String id;
  final bool followButton;
  @override
  State<Stats> createState() => _StatsState();
}

class _StatsState extends State<Stats> {
  Map<String, dynamic> s = {};

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    await attempt(context, () async {
      final r = Map<String, dynamic>.from(await Api.get('/stats?id=${widget.id}'));
      if (mounted) setState(() => s = r);
    });
  }

  Widget number(String label, String key, [String? type]) => Expanded(
        child: InkWell(
          onTap: type == null
              ? null
              : () async {
                  await open(context, FollowsPage(widget.id, type, label));
                  if (mounted) load();
                },
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(children: [
              Text('${s[key] ?? '-'}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              Text(label),
            ]),
          ),
        ),
      );

  Future<void> toggle() async {
    await attempt(context, () async => Api.post('/follow', {'id': widget.id, 'on': s['followed'] != true}));
    if (mounted) load();
  }

  @override
  Widget build(BuildContext context) {
    final line = Theme.of(context).colorScheme.outlineVariant;
    final followed = s['followed'] == true;
    const size = Size.fromHeight(44);
    return Column(children: [
      Container(
        margin: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        decoration: BoxDecoration(border: Border.symmetric(horizontal: BorderSide(color: line))),
        child: IntrinsicHeight(
          child: Row(children: [
            number('Followers', 'followers', 'followers'),
            VerticalDivider(width: 1, indent: 10, endIndent: 10, color: line),
            number('Mengikuti', 'following', 'following'),
            VerticalDivider(width: 1, indent: 10, endIndent: 10, color: line),
            number('Like', 'likes'),
          ]),
        ),
      ),
      if (widget.below != null) widget.below!,
      if (widget.followButton)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Row(children: [
            Expanded(
              child: followed
                  ? OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: size), onPressed: toggle, child: const Text('Batal ikut'))
                  : FilledButton(style: FilledButton.styleFrom(minimumSize: size), onPressed: s.isEmpty ? null : toggle, child: const Text('Ikuti')),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: size),
                onPressed: () => startChat(context, widget.id),
                icon: const Icon(Icons.chat_bubble_outline, size: 18),
                label: const Text('Chat'),
              ),
            ),
          ]),
        ),
    ]);
  }
}

class FollowsPage extends StatefulWidget {
  const FollowsPage(this.id, this.type, this.title, {super.key});
  final String id, type, title;
  @override
  State<FollowsPage> createState() => _FollowsPageState();
}

class _FollowsPageState extends State<FollowsPage> {
  late final future = Api.get('/follows?id=${widget.id}&type=${widget.type}');

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: digoraBar(widget.title),
        body: FutureBuilder<dynamic>(
          future: future,
          builder: (_, snap) {
            if (snap.hasError) return Empty(Icons.error_outline, '${snap.error}');
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final list = snap.data as List<dynamic>;
            if (list.isEmpty) return const Empty(Icons.people_outline, 'Belum ada akun');
            return ListView(children: [
              for (final u in list)
                ListTile(
                  leading: Avatar('${u['name']}', '${u['photo']}'),
                  title: Text('${u['name']}'),
                  subtitle: Text('@${u['username']}'),
                  onTap: u['id'] == Api.me['id'] ? null : () => open(context, UserPage('${u['id']}', initial: u as Map<String, dynamic>)),
                ),
            ]);
          },
        ),
      );
}

class ActivityPage extends StatelessWidget {
  const ActivityPage({super.key});
  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Aktivitas'),
            bottom: const TabBar(labelColor: Colors.white, unselectedLabelColor: Colors.white70, indicatorColor: amber,
                tabs: [Tab(text: 'Notifikasi'), Tab(text: 'Disukai'), Tab(text: 'Komentarku')]),
          ),
          body: TabBarView(children: [
            FutureBuilder<dynamic>(
              future: Api.get('/notifications'),
              builder: (context, snap) {
                if (snap.hasError) return Empty(Icons.error_outline, '${snap.error}');
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final list = snap.data as List<dynamic>;
                if (list.isEmpty) return const Empty(Icons.notifications_none, 'Belum ada notifikasi');
                return ListView(children: [
                  for (final a in list)
                    ListTile(
                      leading: Avatar('${a['user']['name']}', '${a['user']['photo']}'),
                      title: Text('${a['user']['name']} ${a['text']}'),
                      subtitle: Text(when(a['at'] as num)),
                      onTap: () => showModalBottomSheet<int>(context: context, isScrollControlled: true, builder: (_) => Comments('${a['post']}')),
                    ),
                ]);
              },
            ),
            const PostList(query: 'liked=1'),
            FutureBuilder<dynamic>(
              future: Api.get('/activity'),
              builder: (_, snap) {
                if (snap.hasError) return Empty(Icons.error_outline, '${snap.error}');
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final list = snap.data as List<dynamic>;
                if (list.isEmpty) return const Empty(Icons.mode_comment_outlined, 'Belum ada komentar');
                return ListView(children: [
                  for (final a in list)
                    ListTile(
                      title: Text('${a['text']}'),
                      subtitle: Text('Di postingan ${a['post']['user']['name']} · ${when(a['at'] as num)}'),
                      onTap: () => showModalBottomSheet<int>(
                          context: context, isScrollControlled: true, builder: (_) => Comments('${a['post']['id']}')),
                    ),
                ]);
              },
            ),
          ]),
        ),
      );
}

class AccountPage extends StatefulWidget {
  const AccountPage({super.key});
  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  int version = 0;

  Widget shortcut(IconData icon, String label, Widget page) => Expanded(
        child: OutlinedButton.icon(
          icon: Icon(icon),
          label: Text(label),
          onPressed: () async {
            await open(context, page);
            if (mounted) setState(() => version++);
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    final me = Api.me;
    return Scaffold(
      appBar: digoraBar('Akun', actions: [
        IconButton(
          tooltip: 'Salin link profil',
          icon: const Icon(Icons.share_outlined),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: '$baseUrl/${me['username']}'));
            toast(context, 'Link disalin');
          },
        ),
        IconButton(
          tooltip: 'Pengaturan',
          icon: const Icon(Icons.settings_outlined),
          onPressed: () async {
            await open(context, const SettingsPage());
            if (mounted) setState(() => version++);
          },
        ),
      ]),
      body: PostList(
        key: ValueKey(version),
        query: 'user=${me['id']}',
        header: Column(children: [
          const SizedBox(height: 16),
          Avatar('${me['name']}', '${me['photo'] ?? ''}', radius: 48),
          const SizedBox(height: 10),
          Text('${me['name']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          Text('@${me['username']}', style: const TextStyle(color: Colors.grey)),
          Stats('${me['id']}'),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
            child: Text('${me['bio'] ?? ''}'.isEmpty ? 'Belum ada bio. Isi di Pengaturan.' : '${me['bio']}', textAlign: TextAlign.center),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              shortcut(Icons.history, 'Aktivitas', const ActivityPage()),
              const SizedBox(width: 8),
              shortcut(Icons.bookmark_border, 'Simpan', Scaffold(appBar: digoraBar('Simpan'), body: const PostList(query: 'saved=1'))),
            ]),
          ),
          const Divider(height: 24),
        ]),
      ),
    );
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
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
    return Scaffold(
      appBar: digoraBar('Pengaturan'),
      body: ListView(children: [
        item(Icons.edit_outlined, 'Edit profil', () async {
          await open(context, const ProfileFormPage());
          if (mounted) setState(() {});
        }),
        item(Icons.folder_outlined, 'Folder chat', () => open(context, const FoldersPage())),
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
        item(Icons.info_outline, 'Tentang Digora Market', () => showAboutDialog(context: context, applicationName: 'Digora Market', applicationVersion: '1.2.0')),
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
