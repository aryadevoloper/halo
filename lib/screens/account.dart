import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../linked.dart';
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
            bottom: const TabBar(indicatorColor: green,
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

  Widget item(IconData icon, Color color, String label, Widget page) => ListTile(
        leading: CircleAvatar(radius: 17, backgroundColor: color, child: Icon(icon, size: 19, color: Colors.white)),
        title: Text(label),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          await open(context, page);
          if (mounted) setState(() => version++);
        },
      );

  @override
  Widget build(BuildContext context) {
    final me = Api.me;
    return Scaffold(
      appBar: digoraBar('Profil saya'),
      body: PostList(
        key: ValueKey(version),
        query: 'user=${me['id']}',
        header: Column(children: [
          ProfileHeader(me),
          Stats('${me['id']}'),
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Column(children: [
              item(Icons.edit, green, 'Edit profil', const ProfileFormPage()),
              item(Icons.bookmark, Colors.orange, 'Tersimpan', Scaffold(appBar: digoraBar('Tersimpan'), body: const PostList(query: 'saved=1'))),
              item(Icons.notifications, Colors.redAccent, 'Aktivitas', const ActivityPage()),
              item(Icons.folder, Colors.blue, 'Folder chat', const FoldersPage()),
              item(Icons.settings, Colors.blueGrey, 'Pengaturan', const SettingsPage()),
            ]),
          ),
          const ListTile(title: Text('Postingan saya', style: TextStyle(fontWeight: FontWeight.w800))),
        ]),
      ),
    );
  }
}

/// Kepala profil: foto besar, nama, lalu kartu info dan link.
class ProfileHeader extends StatelessWidget {
  const ProfileHeader(this.user, {super.key});
  final Map<String, dynamic> user;

  @override
  Widget build(BuildContext context) {
    final url = '$baseUrl/${user['username']}', photo = '${user['photo'] ?? ''}', bio = '${user['bio'] ?? ''}';
    final age = user['age'] as num? ?? 0;
    final facts = [
      if (user['gender'] == 'pria') 'Pria',
      if (user['gender'] == 'wanita') 'Wanita',
      if (age > 0) '$age tahun',
    ].join(', ');
    return Column(children: [
      const SizedBox(height: 8),
      GestureDetector(
        onTap: photo.isEmpty ? null : () => showDialog<void>(context: context, builder: (_) => Dialog(child: InteractiveViewer(child: Image.network(mediaUrl(photo))))),
        child: Avatar('${user['name']}', photo, radius: 62),
      ),
      const SizedBox(height: 12),
      Text('${user['name']}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
      Card(
        margin: const EdgeInsets.fromLTRB(12, 14, 12, 0),
        child: Column(children: [
          ListTile(title: Text('@${user['username']}'), subtitle: const Text('Username')),
          ListTile(
            title: Text(url, style: TextStyle(color: Theme.of(context).colorScheme.primary)),
            subtitle: const Text('Link profil, ketuk untuk salin'),
            trailing: const Icon(Icons.copy, size: 20),
            onTap: () {
              Clipboard.setData(ClipboardData(text: url));
              toast(context, 'Link disalin');
            },
          ),
          if (bio.isNotEmpty) ListTile(title: LinkedText(bio), subtitle: const Text('Bio')),
          if (facts.isNotEmpty) ListTile(title: Text(facts), subtitle: const Text('Info')),
        ]),
      ),
    ]);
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
        item(Icons.info_outline, 'Tentang Digora Market', () => showAboutDialog(context: context, applicationName: 'Digora Market', applicationVersion: '1.6.0')),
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
