import 'dart:async';

import 'package:flutter/material.dart';

import 'package:app_links/app_links.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../ui.dart';
import 'account.dart';
import 'chat.dart';
import 'folders.dart';
import 'market.dart';
import 'rooms.dart';
import 'story.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0;
  final pager = PageController();
  final selected = <String>{};

  void select(String id) => setState(() => selected.contains(id) ? selected.remove(id) : selected.add(id));

  Future<void> bulk(String action) async {
    final ids = selected.toList();
    if (action == 'hide' && !await confirm(context, 'Hapus ${ids.length} chat untuk saya?', 'Hapus')) return;
    if (!mounted) return;
    setState(selected.clear);
    for (final id in ids) {
      if (action == 'hide') {
        await attempt(context, () async => Api.post('/chats/$id/hide'));
      } else if (!marked(action, id)) {
        toggleMark(action, id);
      } else if (ids.length == 1) {
        toggleMark(action, id);
      }
    }
    load();
  }
  String filter = '';
  List<dynamic> chats = [];
  String? error;
  bool loaded = false;

  @override
  void initState() {
    super.initState();
    Api.tick.addListener(load);
    folders.addListener(redraw);
    marks.addListener(redraw);
    loadFolders();
    links = AppLinks().uriLinkStream.listen(openLink);
    load();
    // segarkan status online/offline
    presence = Timer.periodic(const Duration(seconds: 30), (_) => load());
  }

  @override
  void dispose() {
    presence?.cancel();
    pager.dispose();
    Api.tick.removeListener(load);
    folders.removeListener(redraw);
    marks.removeListener(redraw);
    links?.cancel();
    super.dispose();
  }

  StreamSubscription<Uri>? links;
  Timer? presence;

  Future<void> openLink(Uri uri) async {
    if (uri.scheme != 'digora' || uri.pathSegments.isEmpty) return;
    await attempt(context, () async {
      final r = await Api.get('/resolve?u=${Uri.encodeQueryComponent(uri.pathSegments.first)}');
      if (!mounted) return;
      final u = r['user'] as Map<String, dynamic>?;
      if (u != null && u['id'] == Api.me['id']) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        pager.jumpToPage(3);
        return;
      }
      if (u != null && uri.host == 'chat') return startChat(context, '${u['id']}');
      await open(context, u != null ? UserPage('${u['id']}', initial: u) : ChatPage(r['chat'] as Map<String, dynamic>));
    });
  }

  Future<void> toggleDark() async {
    final on = themeMode.value != ThemeMode.dark;
    themeMode.value = on ? ThemeMode.dark : ThemeMode.light;
    (await SharedPreferences.getInstance()).setBool('dark', on);
  }

  Future<void> pickMenu(String v) async {
    if (v == 'dark') return toggleDark();
    if (v == 'archive') {
      await open(context, const ArchivePage());
      return load();
    }
    if (v == 'unread') return setState(() => filter = 'unread');
    await open(context, CreateRoomPage(type: v));
    load();
  }

  void redraw() => setState(() {});

  Future<void> load() async {
    try {
      final r = await Api.get('/chats') as List<dynamic>;
      if (mounted) setState(() { chats = r; error = null; loaded = true; });
    } catch (e) {
      if (mounted) setState(() { error = '$e'; loaded = true; });
    }
  }

  Widget list(List<dynamic> all, String emptyText) {
    if (!loaded) return const Center(child: CircularProgressIndicator());
    final items = all.where((c) => !marked('archive', c['id'])).toList();
    items.sort((a, b) {
      final pa = marked('pin', a['id']), pb = marked('pin', b['id']);
      if (pa != pb) return pa ? -1 : 1;
      return (b['lastAt'] as num).compareTo(a['lastAt'] as num);
    });
    final inFolder = tab == 0 && filter.startsWith('f:') ? filter.substring(2) : null;
    Widget tile(dynamic c) => ChatTile(c as Map<String, dynamic>, onReturn: load, folder: inFolder,
        selecting: selected.isNotEmpty, checked: selected.contains('${c['id']}'), onSelect: () => select('${c['id']}'));
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(children: [
        if (items.isEmpty) ...[const SizedBox(height: 80), Empty(Icons.forum_outlined, error ?? emptyText)],
        for (final c in items) tile(c),
      ]),
    );
  }

  Widget _filter(String value, String label, {int count = 0}) {
    final selected = filter == value || (value.isEmpty && filter.startsWith('f:') && !folders.value.containsKey(filter.substring(2)));
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Material(
        color: selected ? scheme.primary : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => setState(() => filter = value),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(count > 0 ? '$label $count' : label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: selected ? scheme.onPrimary : scheme.onSurfaceVariant)),
            ),
          ),
        ),
      ),
    );
  }

  /// Semua tetap; Pribadi, Grup, dan folder bisa digeser; + di paling kanan.
  Widget filterBar() => Padding(
        padding: const EdgeInsets.fromLTRB(9, 10, 4, 6),
        child: SizedBox(
          height: 40,
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(width: 80, child: _filter('', 'Semua')),
            Expanded(
              child: LayoutBuilder(
                builder: (_, box) => ListView(scrollDirection: Axis.horizontal, children: [
                  for (final f in [('dm', 'Pribadi'), ('group', 'Grup'), for (final n in folders.value.keys) ('f:$n', n)])
                    SizedBox(width: box.maxWidth / 2, child: _filter(f.$1, f.$2)),
                ]),
              ),
            ),
            IconButton(tooltip: 'Tambah folder', padding: EdgeInsets.zero, icon: const Icon(Icons.add), onPressed: () => const FoldersPage().add(context)),
          ]),
        ),
      );

  Future<void> createMenu() async {
    final type = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.group_add), title: const Text('Buat grup'), onTap: () => Navigator.pop(c, 'group')),
          ListTile(leading: const Icon(Icons.campaign), title: const Text('Buat saluran'), onTap: () => Navigator.pop(c, 'channel')),
        ]),
      ),
    );
    if (type == null || !mounted) return;
    await open(context, CreateRoomPage(type: type));
    load();
  }

  @override
  Widget build(BuildContext context) {
    final folder = filter.startsWith('f:') ? folders.value[filter.substring(2)] : null;
    final talks = chats.where((c) {
      if (c['type'] == 'channel') return false;
      if (folder != null) return folder.contains(c['id']);
      if (filter == 'unread') return (c['unread'] as int) > 0;
      if (filter == 'dm' || filter == 'group') return c['type'] == filter;
      return true;
    }).toList();
    final channels = chats.where((c) => c['type'] == 'channel').toList();
    final unread = chats.fold<int>(0, (n, c) => n + (c['type'] != 'channel' && (c['unread'] as int) > 0 && !marked('mute', c['id']) && !marked('archive', c['id']) ? 1 : 0));

    Widget page(int i) {
    Widget body;
    PreferredSizeWidget? bar;
    Widget? fab;
    switch (i) {
      case 0:
        bar = digoraBar('Digora Market', actions: [
          IconButton(icon: const Icon(Icons.search), onPressed: () async { await open(context, const FindPage()); load(); }),
          IconButton(tooltip: 'Arsip', icon: const Icon(Icons.archive_outlined), onPressed: () => pickMenu('archive')),
          PopupMenuButton<String>(
            onSelected: pickMenu,
            itemBuilder: (_) => [
              PopupMenuItem(value: 'dark', child: Text(themeMode.value == ThemeMode.dark ? 'Mode terang' : 'Mode gelap')),
              const PopupMenuItem(value: 'unread', child: Text('Belum dibaca')),
              const PopupMenuItem(value: 'group', child: Text('Buat grup')),
              const PopupMenuItem(value: 'channel', child: Text('Buat saluran')),
            ],
          ),
        ]);
        body = Column(children: [
          filterBar(),
          Expanded(child: list(talks, 'Belum ada chat.\nCari orang lewat ikon cari di atas.')),
        ]);
        fab = FloatingActionButton(onPressed: createMenu, child: const Icon(Icons.add));
      case 1:
        bar = digoraBar('Status & Saluran', actions: [
          IconButton(icon: const Icon(Icons.search), onPressed: () async { await open(context, const FindPage(initialTab: 1)); load(); }),
        ]);
        body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const StoryBar(),
          const Divider(),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text('Saluran', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ),
          Expanded(child: list(channels, 'Belum ikut saluran.\nCari saluran atau buat sendiri.')),
        ]);
        fab = FloatingActionButton(
          onPressed: () async { await open(context, const CreateRoomPage(type: 'channel')); load(); },
          child: const Icon(Icons.add),
        );
      case 2:
        body = const MarketPage();
      default:
        body = const AccountPage();
    }

    if (selected.isNotEmpty && i == tab) {
      bar = AppBar(
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(selected.clear)),
        title: Text('${selected.length}'),
        actions: [
          IconButton(icon: const Icon(Icons.push_pin_outlined), onPressed: () => bulk('pin')),
          IconButton(icon: const Icon(Icons.volume_off_outlined), onPressed: () => bulk('mute')),
          IconButton(icon: const Icon(Icons.archive_outlined), onPressed: () => bulk('archive')),
          IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => bulk('hide')),
          if (selected.length == 1)
            IconButton(
              icon: const Icon(Icons.more_vert),
              onPressed: () async {
                final found = chats.where((c) => '${c['id']}' == selected.first).toList();
                setState(selected.clear);
                if (found.isEmpty) return;
                await chatMenu(context, found.first as Map<String, dynamic>, folder == null ? null : filter.substring(2));
                load();
              },
            ),
        ],
      );
    }

      return Scaffold(appBar: bar, body: body, floatingActionButton: fab);
    }

    return Scaffold(
      // halaman ikut jari saat digeser
      body: PageView(
        controller: pager,
        physics: selected.isNotEmpty ? const NeverScrollableScrollPhysics() : null,
        onPageChanged: (i) => setState(() { selected.clear(); tab = i; }),
        children: [for (var i = 0; i < 4; i++) _Keep(page(i))],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => (i - tab).abs() > 1
            ? pager.jumpToPage(i)
            : pager.animateToPage(i, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic),
        destinations: [
          NavigationDestination(
            icon: Badge(isLabelVisible: unread > 0, label: Text('$unread'), child: const Icon(Icons.chat_bubble_outline)),
            selectedIcon: const Icon(Icons.chat_bubble),
            label: 'Chat',
          ),
          const NavigationDestination(icon: Icon(Icons.donut_large_outlined), selectedIcon: Icon(Icons.donut_large), label: 'Status'),
          const NavigationDestination(icon: Icon(Icons.storefront_outlined), selectedIcon: Icon(Icons.storefront), label: 'Pasar'),
          const NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Akun'),
        ],
      ),
    );
  }
}

class _Keep extends StatefulWidget {
  const _Keep(this.child);
  final Widget child;
  @override
  State<_Keep> createState() => _KeepState();
}

class _KeepState extends State<_Keep> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class ArchivePage extends StatefulWidget {
  const ArchivePage({super.key});
  @override
  State<ArchivePage> createState() => _ArchivePageState();
}

class _ArchivePageState extends State<ArchivePage> {
  List<dynamic>? chats;

  @override
  void initState() {
    super.initState();
    Api.tick.addListener(load);
    marks.addListener(load);
    load();
  }

  @override
  void dispose() {
    Api.tick.removeListener(load);
    marks.removeListener(load);
    super.dispose();
  }

  Future<void> load() async {
    await attempt(context, () async {
      final r = await Api.get('/chats') as List<dynamic>;
      if (mounted) setState(() => chats = r.where((c) => marked('archive', c['id'])).toList());
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: digoraBar('Arsip'),
        body: chats == null
            ? const Center(child: CircularProgressIndicator())
            : chats!.isEmpty
                ? const Empty(Icons.archive_outlined, 'Arsip kosong.\nTekan lama sebuah chat lalu pilih ikon arsip.')
                : ListView(children: [
                    for (final c in chats!)
                      ChatTile(c as Map<String, dynamic>, onReturn: load, selecting: false, checked: false,
                          onSelect: () => chatMenu(context, c, null)),
                  ]),
      );
}

class ChatTile extends StatelessWidget {
  const ChatTile(this.chat, {super.key, required this.onReturn, this.folder, required this.selecting, required this.checked, required this.onSelect});
  final bool selecting, checked;
  final VoidCallback onSelect;
  final String? folder;
  final Map<String, dynamic> chat;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) {
    final unread = chat['unread'] as int;
    final icon = {'group': Icons.group, 'channel': Icons.campaign}[chat['type']];
    final last = '${chat['last']}';
    final user = chat['user'] as Map<String, dynamic>?;
    final fresh = unread > 0 ? const TextStyle(color: green, fontWeight: FontWeight.w700) : null;
    return ListTile(
      selected: checked,
      selectedTileColor: green.withValues(alpha: .15),
      leading: GestureDetector(
        onTap: () async {
          if (selecting) return onSelect();
          await openProfile(context, chat);
          onReturn();
        },
        child: Stack(children: [
          Avatar('${chat['name']}', '${chat['photo']}', radius: 26),
          if (user != null)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: user['online'] == true ? green : Colors.grey,
                  shape: BoxShape.circle,
                  border: Border.all(color: Theme.of(context).colorScheme.surface, width: 2),
                ),
              ),
            ),
        ]),
      ),
      onLongPress: onSelect,
      title: Row(children: [
        if (icon != null) Padding(padding: const EdgeInsets.only(right: 4), child: Icon(icon, size: 16)),
        Expanded(child: Text('${chat['name']}', maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700))),
      ]),
      subtitle: Text(last.isEmpty ? '${chat['members']} anggota' : last,
          maxLines: 1, overflow: TextOverflow.ellipsis, style: fresh),
      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text(when(chat['lastAt'] as num), style: TextStyle(fontSize: 12, color: unread > 0 ? green : null)),
        if (marked('pin', chat['id']) || marked('mute', chat['id']))
          Row(mainAxisSize: MainAxisSize.min, children: [
            if (marked('pin', chat['id'])) const Icon(Icons.push_pin, size: 14),
            if (marked('mute', chat['id'])) const Icon(Icons.volume_off, size: 14),
          ]),
        if (unread > 0) ...[const SizedBox(height: 4), Badge(label: Text('$unread'), backgroundColor: green)],
      ]),
      onTap: () async {
        if (selecting) return onSelect();
        await open(context, ChatPage(chat));
        onReturn();
      },
    );
  }
}

Future<void> openProfile(BuildContext context, Map<String, dynamic> chat) async {
  final u = chat['user'] as Map<String, dynamic>?;
  await open(context, u != null ? UserPage('${u['id']}', initial: u) : RoomInfoPage(chat));
}

Future<void> chatMenu(BuildContext context, Map<String, dynamic> chat, String? folder) async {
  final id = '${chat['id']}', type = chat['type'], u = chat['user'] as Map<String, dynamic>?;
  final owner = chat['owner'] == Api.me['id'];
  final blocked = u != null && (Api.me['blocked'] as List<dynamic>? ?? []).contains(u['id']);
  final options = [
    ('pin', Icons.push_pin_outlined, marked('pin', id) ? 'Lepas semat' : 'Sematkan'),
    ('archive', Icons.archive_outlined, marked('archive', id) ? 'Keluarkan dari arsip' : 'Arsipkan'),
    ('mute', Icons.volume_off_outlined, marked('mute', id) ? 'Bunyikan' : 'Bisukan'),
    if (folder == null) ('folder', Icons.create_new_folder_outlined, 'Tambah ke folder')
    else ('unfolder', Icons.folder_delete_outlined, 'Hapus dari folder'),
    if (u != null) ('block', Icons.block, blocked ? 'Buka blokir' : 'Blokir pengguna'),
    ('report', Icons.flag_outlined, 'Laporkan'),
    ('hide', Icons.delete_outline, 'Hapus untuk saya'),
    if (type != 'dm') owner ? ('delete', Icons.delete_forever, 'Hapus untuk semua') : ('leave', Icons.logout, 'Keluar'),
  ];
  final v = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final o in options) ListTile(leading: Icon(o.$2), title: Text(o.$3), onTap: () => Navigator.pop(c, o.$1)),
        ]),
      ),
    ),
  );
  if (v == null || !context.mounted) return;
  if (v == 'pin' || v == 'archive' || v == 'mute') return toggleMark(v, id);
  if (v == 'folder') return addToFolder(context, id);
  if (v == 'unfolder') return removeFromFolder(folder!, id);
  if (v == 'report') return report(context, u != null ? 'user' : 'chat', u != null ? '${u['id']}' : id);
  if (v == 'block') {
    await attempt(context, () async => Api.setMe(Map<String, dynamic>.from(await Api.post('/block', {'id': u!['id'], 'on': !blocked}))));
    return;
  }
  final label = options.firstWhere((o) => o.$1 == v).$3;
  if (!await confirm(context, '$label: ${chat['name']}?', 'Ya') || !context.mounted) return;
  await attempt(context, () async => Api.post('/chats/$id/$v'));
}
