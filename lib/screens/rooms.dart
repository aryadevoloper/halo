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
              style: const TextStyle(color: Colors.white),
              cursorColor: Colors.white,
              decoration: const InputDecoration(
                  hintText: 'Cari...', hintStyle: TextStyle(color: Colors.white70), filled: false, border: InputBorder.none),
            ),
            bottom: const TabBar(
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                indicatorColor: amber,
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

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: digoraBar('Info', actions: [
          if (owner)
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () async {
                final c = await open<Map<String, dynamic>>(context, CreateRoomPage(type: '${chat['type']}', room: chat));
                if (c != null && mounted) setState(() => chat = c);
              },
            )
          else
            IconButton(icon: const Icon(Icons.flag_outlined), onPressed: () => report(context, 'chat', '${chat['id']}')),
        ]),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Center(child: Avatar('${chat['name']}', '${chat['photo']}', radius: 52)),
          const SizedBox(height: 12),
          Text('${chat['name']}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          if ('${chat['username']}'.isNotEmpty)
            Center(child: SelectableText(chat['public'] == true ? '@${chat['username']}' : 'Privat', style: TextStyle(color: Theme.of(context).colorScheme.primary))),
          if ('${chat['about']}'.isNotEmpty) Padding(padding: const EdgeInsets.all(8), child: Text('${chat['about']}', textAlign: TextAlign.center)),
          const Divider(),
          if ('${chat['username']}'.isNotEmpty)
            ListTile(leading: const Icon(Icons.link), title: const Text('Bagikan link'), subtitle: Text('$baseUrl/${chat['username']}'), onTap: () => share('${chat['username']}')),
          if (owner && chat['type'] == 'group')
            SwitchListTile(
              secondary: const Icon(Icons.lock_outline),
              title: const Text('Hanya pemilik yang bisa kirim pesan'),
              value: chat['locked'] == true,
              onChanged: (v) => attempt(context, () async {
                final c = Map<String, dynamic>.from(await Api.post('/chats/${chat['id']}', {'locked': v}));
                if (mounted) setState(() => chat = c);
              }),
            ),
          if (chat['joined'] == true) Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: Text('${members.length} anggota')),
          if (owner)
            ListTile(
              leading: const Icon(Icons.person_add),
              title: const Text('Tambah anggota'),
              onTap: () async {
                final u = await askText(context, 'Tambah anggota', hint: 'username');
                if (u != null && u.isNotEmpty) await member(u, false);
              },
            ),
          for (final u in members)
            ListTile(
              onLongPress: !owner || u['id'] == Api.me['id']
                  ? null
                  : () async {
                      if (!await confirm(context, 'Jadikan ${u['name']} pemilik?', 'Ya') || !context.mounted) return;
                      final ok = await attempt(context, () async => Api.post('/chats/${chat['id']}/members', {'username': u['username'], 'owner': true}));
                      if (ok && mounted) Navigator.of(context).popUntil((r) => r.isFirst);
                    },
              leading: Avatar('${u['name']}', '${u['photo']}'),
              title: Text('${u['name']}'),
              subtitle: Text(u['id'] == chat['owner'] ? 'Pemilik' : '@${u['username']}'),
              onTap: u['id'] == Api.me['id'] ? null : () => open(context, UserPage('${u['id']}', initial: u as Map<String, dynamic>)),
              trailing: owner && u['id'] != chat['owner']
                  ? PopupMenuButton<String>(
                      onSelected: (v) async {
                        if (v == 'remove') return member('${u['username']}', true);
                        if (!await confirm(context, 'Transfer kepemilikan ke ${u['name']}?', 'Transfer') || !context.mounted) return;
                        final ok = await attempt(context, () async => Api.post('/chats/${chat['id']}/members', {'username': u['username'], 'owner': true}));
                        if (ok && context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'owner', child: Text('Transfer pemilik')),
                        PopupMenuItem(value: 'remove', child: Text('Keluarkan')),
                      ],
                    )
                  : null,
            ),
          const Divider(),
          if (chat['joined'] == true)
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: Text(owner ? 'Hapus' : 'Keluar', style: const TextStyle(color: Colors.red)),
              onTap: () => owner ? quit('delete', 'Hapus beserta semua pesannya?') : quit('leave', 'Keluar dari sini?'),
            ),
        ]),
      );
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
    final facts = [
      if (u['gender'] == 'pria') 'Pria',
      if (u['gender'] == 'wanita') 'Wanita',
      if ((u['age'] as num) > 0) '${u['age']} tahun',
    ].join(' · ');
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
        header: Column(children: [
          const SizedBox(height: 16),
          GestureDetector(
            onTap: () {
              if ('${u['photo']}'.isEmpty) return;
              showDialog<void>(context: context, builder: (_) => Dialog(child: InteractiveViewer(child: Image.network(mediaUrl('${u['photo']}')))));
            },
            child: Avatar('${u['name']}', '${u['photo']}', radius: 52),
          ),
          const SizedBox(height: 10),
          Text('${u['name']}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          Text('@${u['username']}', style: const TextStyle(color: Colors.grey)),
          Stats(widget.id,
              followButton: true,
              below: '${u['bio']}'.isEmpty
                  ? null
                  : Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: LinkedText('${u['bio']}', align: TextAlign.center))),
          if (facts.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 6), child: Text(facts, style: const TextStyle(color: Colors.grey))),
          const Divider(height: 24),
        ]),
      ),
    );
  }
}
