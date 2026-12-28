import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../ui.dart';
import '../linked.dart';
import 'account.dart';
import 'chat.dart';
import 'market.dart';

/// Cari orang, grup, dan saluran.
class FindPage extends StatefulWidget {
  const FindPage({super.key, this.initialTab = 0});
  final int initialTab;
  @override
  State<FindPage> createState() => _FindPageState();
}

class _FindPageState extends State<FindPage> {
  String q = '';
  List<dynamic> people = [], rooms = [];
  int request = 0;
  final input = TextEditingController();
  List<String> history = [];
  String get historyKey => 'history:${Api.me['id']}';

  Future<void> loadHistory() async {
    final p = await SharedPreferences.getInstance();
    if (mounted) setState(() => history = p.getStringList(historyKey) ?? []);
  }

  Future<void> saveHistory(List<String> items) async {
    setState(() => history = items.take(10).toList());
    (await SharedPreferences.getInstance()).setStringList(historyKey, history);
  }

  void remember() {
    if (q.isNotEmpty) saveHistory([q, ...history.where((h) => h != q)]);
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    search('');
    loadHistory();
  }

  Future<void> search(String text) async {
    q = text.trim();
    final mine = ++request;
    await attempt(context, () async {
      final p = await Api.get('/users?q=${Uri.encodeQueryComponent(q)}') as List<dynamic>;
      final r = await Api.get('/chats/search?q=${Uri.encodeQueryComponent(q)}') as List<dynamic>;
      if (mounted && mine == request) setState(() { people = p; rooms = r; });
    });
  }

  Future<void> create(String type) async {
    await open(context, CreateRoomPage(type: type));
    if (mounted) search(q);
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        initialIndex: widget.initialTab,
        child: Scaffold(
          appBar: AppBar(
            title: TextField(
              autofocus: true,
              controller: input,
              onChanged: (v) => setState(() { search(v); }),
              onSubmitted: (_) => remember(),
              decoration: const InputDecoration(
                  hintText: 'Cari...', filled: false, border: InputBorder.none),
            ),
            bottom: const TabBar(
                indicatorColor: green,
                tabs: [Tab(text: 'Orang'), Tab(text: 'Grup & Saluran')]),
          ),
          body: Column(children: [
            if (q.isEmpty && history.isNotEmpty) ...[
              ListTile(
                dense: true,
                title: const Text('Riwayat pencarian'),
                trailing: TextButton(onPressed: () => saveHistory([]), child: const Text('Hapus semua')),
              ),
              Wrap(spacing: 8, children: [
                for (final h in history)
                  InputChip(
                    label: Text(h),
                    onPressed: () { input.text = h; search(h); setState(() {}); },
                    onDeleted: () => saveHistory(history.where((x) => x != h).toList()),
                  ),
              ]),
            ],
            Expanded(child: TabBarView(children: [
            people.isEmpty
                ? const Empty(Icons.person_search, 'Ketik minimal 2 huruf nama atau username')
                : ListView(children: [
                    for (final u in people)
                      ListTile(
                        leading: Avatar('${u['name']}', '${u['photo']}'),
                        title: Text('${u['name']}'),
                        subtitle: Text('@${u['username']}'),
                        onTap: () { remember(); startChat(context, '${u['id']}'); },
                      ),
                  ]),
            ListView(children: [
              ListTile(leading: const Icon(Icons.group_add), title: const Text('Buat grup'), onTap: () => create('group')),
              ListTile(leading: const Icon(Icons.campaign), title: const Text('Buat saluran'), onTap: () => create('channel')),
              const Divider(),
              for (final c in rooms)
                ListTile(
                  leading: Avatar('${c['name']}', '${c['photo']}'),
                  title: Text('${c['name']}'),
                  subtitle: Text('${'${c['username']}'.isEmpty ? '' : '@${c['username']} · '}${c['type'] == 'channel' ? 'Saluran' : 'Grup'} · ${c['members']} anggota'),
                  onTap: () { remember(); open(context, ChatPage(c as Map<String, dynamic>)); },
                ),
            ]),
            ])),
          ]),
        ),
      );
}

Future<void> startChat(BuildContext context, String userId) async {
  await attempt(context, () async {
    final c = Map<String, dynamic>.from(await Api.post('/chats', {'type': 'dm', 'userId': userId}));
    if (context.mounted) await open(context, ChatPage(c));
  });
}

class CreateRoomPage extends StatefulWidget {
  const CreateRoomPage({super.key, required this.type, this.room});
  final String type;
  final Map<String, dynamic>? room; // diisi kalau mengedit
  @override
  State<CreateRoomPage> createState() => _CreateRoomPageState();
}

class _CreateRoomPageState extends State<CreateRoomPage> {
  late final name = TextEditingController(text: '${widget.room?['name'] ?? ''}');
  late final username = TextEditingController(text: '${widget.room?['username'] ?? ''}');
  late final about = TextEditingController(text: '${widget.room?['about'] ?? ''}');
  late String photo = '${widget.room?['photo'] ?? ''}';
  late bool public = widget.room == null || widget.room!['public'] == true;
  // kode undangan lama tidak dipakai sebagai username publik
  @override
  void initState() {
    super.initState();
    if (!public) username.clear();
  }
  bool busy = false;

  @override
  void dispose() {
    name.dispose();
    username.dispose();
    about.dispose();
    super.dispose();
  }

  Future<void> save() async {
    setState(() => busy = true);
    await attempt(context, () async {
      final body = {'type': widget.type, 'name': name.text.trim(), 'username': username.text.trim().toLowerCase(), 'about': about.text.trim(), 'photo': photo, 'public': public};
      final path = widget.room == null ? '/chats' : '/chats/${widget.room!['id']}';
      final c = Map<String, dynamic>.from(await Api.post(path, body));
      if (!mounted) return;
      if (widget.room == null) {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ChatPage(c)));
      } else {
        Navigator.pop(context, c);
      }
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.type == 'channel' ? 'saluran' : 'grup';
    return Scaffold(
      appBar: digoraBar('${widget.room == null ? 'Buat' : 'Edit'} $label'),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Center(
          child: GestureDetector(
            onTap: () => attempt(context, () async {
              final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 640, imageQuality: 75);
              if (x == null) return;
              final url = await Api.upload(await x.readAsBytes());
              if (mounted) setState(() => photo = url);
            }),
            child: photo.isEmpty
                ? const CircleAvatar(radius: 48, child: Icon(Icons.add_a_photo))
                : Avatar(name.text, photo, radius: 48),
          ),
        ),
        const SizedBox(height: 20),
        TextField(controller: name, maxLength: 40, decoration: InputDecoration(labelText: 'Nama $label')),
        if (public) TextField(controller: username, maxLength: 20, autocorrect: false,
            decoration: InputDecoration(labelText: 'Username $label', prefixText: '@', helperText: 'Huruf, angka, atau _')),
        TextField(controller: about, maxLength: 200, maxLines: 3, decoration: const InputDecoration(labelText: 'Deskripsi')),
        SwitchListTile(
          title: const Text('Publik'),
          subtitle: const Text('Mati = privat, link undangan dibuat otomatis'),
          value: public,
          onChanged: (v) => setState(() => public = v),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: busy ? null : save, child: const Text('Simpan')),
      ]),
    );
  }
}

class RoomInfoPage extends StatefulWidget {
  const RoomInfoPage(this.chat, {super.key});
  final Map<String, dynamic> chat;
  @override
  State<RoomInfoPage> createState() => _RoomInfoPageState();
}

class _RoomInfoPageState extends State<RoomInfoPage> {
  late Map<String, dynamic> chat = widget.chat;
  List<dynamic> members = [];
  bool get owner => chat['owner'] == Api.me['id'];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (chat['joined'] != true) return;
    await attempt(context, () async {
      final m = await Api.get('/chats/${chat['id']}/members') as List<dynamic>;
      if (mounted) setState(() => members = m);
    });
  }

  Future<void> member(String username, bool remove) async {
    await attempt(context, () async => Api.post('/chats/${chat['id']}/members', {'username': username, 'remove': remove}));
    await load();
  }

  Future<void> quit(String action, String question) async {
    if (!await confirm(context, question, action == 'delete' ? 'Hapus' : 'Keluar') || !mounted) return;
    final ok = await attempt(context, () async => Api.post('/chats/${chat['id']}/$action'));
    if (ok && mounted) Navigator.of(context).popUntil((r) => r.isFirst);
  }

  void share(String username) {
    Clipboard.setData(ClipboardData(text: '$baseUrl/$username'));
    toast(context, 'Link disalin');
  }

  bool get admin => chat['isAdmin'] == true;

  Future<void> set(String key, bool value) async {
    await attempt(context, () async {
      final c = Map<String, dynamic>.from(await Api.post('/chats/${chat['id']}', {key: value}));
      if (mounted) setState(() => chat = c);
    });
  }

  Future<void> add() async {
    final u = await askText(context, 'Tambah anggota', hint: 'username');
    if (u != null && u.isNotEmpty) await member(u, false);
  }

  Widget round(IconData icon, String label, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 92,
          child: Card(child: Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Column(children: [Icon(icon, color: green), const SizedBox(height: 4), Text(label)]))),
        ),
      );

  Widget permission(String key, String title, bool value) => SwitchListTile(title: Text(title), value: value, onChanged: (v) => set(key, key == 'locked' ? !v : v));

  @override
  Widget build(BuildContext context) {
    final group = chat['type'] == 'group';
    final admins = List<String>.from(chat['admins'] ?? []);
    final link = '$baseUrl/${chat['username']}';
    return Scaffold(
      appBar: digoraBar(group ? 'Info grup' : 'Info saluran', actions: [
        if (admin || (group && chat['editByAll'] == true && chat['joined'] == true))
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () async {
              final c = await open<Map<String, dynamic>>(context, CreateRoomPage(type: '${chat['type']}', room: chat));
              if (c != null && mounted) setState(() => chat = c);
            },
          ),
      ]),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Center(child: Avatar('${chat['name']}', '${chat['photo']}', radius: 60)),
        const SizedBox(height: 12),
        Text('${chat['name']}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
        Text('${group ? 'Grup' : 'Saluran'}, ${chat['members']} ${group ? 'anggota' : 'pengikut'}', textAlign: TextAlign.center),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if ('${chat['username']}'.isNotEmpty) round(Icons.link, 'Link', () => share('${chat['username']}')),
          if (admin || (group && chat['addByAll'] == true)) round(Icons.person_add, 'Tambah', add),
        ]),
        Card(
          child: Column(children: [
            if ('${chat['about']}'.isNotEmpty) ListTile(title: LinkedText('${chat['about']}'), subtitle: const Text('Deskripsi')),
            if ('${chat['username']}'.isNotEmpty) ListTile(title: Text(link), subtitle: Text(chat['public'] == true ? 'Link publik' : 'Link undangan'), onTap: () => share('${chat['username']}')),
          ]),
        ),
        if (admin && group)
          Card(
            child: Column(children: [
              const ListTile(title: Text('Izin anggota', style: TextStyle(fontWeight: FontWeight.w800))),
              permission('locked', 'Kirim pesan', chat['locked'] != true),
              permission('editByAll', 'Ubah info grup', chat['editByAll'] == true),
              permission('addByAll', 'Tambah anggota', chat['addByAll'] == true),
            ]),
          ),
        if (chat['joined'] == true)
          Card(
            child: Column(children: [
              ListTile(title: Text(group || admin ? '${members.length} ${group ? 'anggota' : 'pengikut'}' : 'Admin', style: const TextStyle(fontWeight: FontWeight.w800))),
              for (final u in members)
                ListTile(
                  leading: Avatar('${u['name']}', '${u['photo']}'),
                  title: Text('${u['name']}'),
                  subtitle: Text('@${u['username']}'),
                  onTap: u['id'] == Api.me['id'] ? null : () => open(context, UserPage('${u['id']}', initial: u as Map<String, dynamic>)),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (u['id'] == chat['owner'] || admins.contains(u['id']))
                      Text(u['id'] == chat['owner'] ? 'Pemilik' : 'Admin', style: const TextStyle(color: green, fontSize: 12)),
                    if (admin && u['id'] != chat['owner'] && u['id'] != Api.me['id'])
                      PopupMenuButton<String>(
                        onSelected: (v) async {
                          if (v == 'remove') return member('${u['username']}', true);
                          await attempt(context, () async => Api.post('/chats/${chat['id']}/members', {'username': u['username'], 'admin': v == 'admin'}));
                          if (mounted) setState(() => chat = {...chat, 'admins': v == 'admin' ? [...admins, u['id']] : admins.where((a) => a != u['id']).toList()});
                        },
                        itemBuilder: (_) => [
                          if (admins.contains(u['id'])) const PopupMenuItem(value: 'unadmin', child: Text('Berhentikan sebagai admin'))
                          else const PopupMenuItem(value: 'admin', child: Text('Jadikan admin')),
                          const PopupMenuItem(value: 'remove', child: Text('Keluarkan')),
                        ],
                      ),
                  ]),
                ),
            ]),
          ),
        if (chat['joined'] == true)
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: Text(owner ? 'Hapus ${group ? 'grup' : 'saluran'}' : 'Keluar', style: const TextStyle(color: Colors.red)),
            onTap: () => owner ? quit('delete', 'Hapus beserta semua pesannya?') : quit('leave', 'Keluar dari sini?'),
          ),
        if (!owner)
          ListTile(leading: const Icon(Icons.flag, color: Colors.red), title: const Text('Laporkan', style: TextStyle(color: Colors.red)), onTap: () => report(context, 'chat', '${chat['id']}')),
      ]),
    );
  }
}

class UserPage extends StatefulWidget {
  const UserPage(this.id, {super.key, required this.initial});
  final String id;
  final Map<String, dynamic> initial;
  @override
  State<UserPage> createState() => _UserPageState();
}

class _UserPageState extends State<UserPage> {
  bool get blocked => (Api.me['blocked'] as List<dynamic>? ?? []).contains(widget.id);

  Future<void> toggleBlock() async {
    await attempt(context, () async {
      await Api.setMe(Map<String, dynamic>.from(await Api.post('/block', {'id': widget.id, 'on': !blocked})));
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final u = widget.initial;
    return Scaffold(
      appBar: digoraBar('Profil', actions: [
        IconButton(
          icon: const Icon(Icons.share_outlined),
          tooltip: 'Salin link profil',
          onPressed: () {
            Clipboard.setData(ClipboardData(text: '$baseUrl/${u['username']}'));
            toast(context, 'Link disalin');
          },
        ),
        IconButton(icon: const Icon(Icons.flag_outlined), onPressed: () => report(context, 'user', widget.id)),
        IconButton(icon: Icon(blocked ? Icons.lock_open : Icons.block), tooltip: blocked ? 'Buka blokir' : 'Blokir', onPressed: toggleBlock),
      ]),
      body: PostList(
        query: 'user=${widget.id}',
        header: Column(children: [ProfileHeader(u), Stats(widget.id, followButton: true), const SizedBox(height: 10)]),
      ),
    );
  }
}
