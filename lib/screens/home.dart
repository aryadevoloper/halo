import 'package:flutter/material.dart';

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
  String filter = '';
  List<dynamic> chats = [];
  String? error;
  bool loaded = false;

  @override
  void initState() {
    super.initState();
    Api.tick.addListener(load);
    folders.addListener(redraw);
    loadFolders();
    load();
  }

  @override
  void dispose() {
    Api.tick.removeListener(load);
    folders.removeListener(redraw);
    super.dispose();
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

  Widget list(List<dynamic> items, String emptyText) {
    if (!loaded) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: load,
      child: items.isEmpty
          ? ListView(children: [const SizedBox(height: 80), Empty(Icons.forum_outlined, error ?? emptyText)])
          : ListView.builder(
              itemCount: items.length,
              itemBuilder: (_, i) => ChatTile(items[i] as Map<String, dynamic>, onReturn: load),
            ),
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

  /// Semua dan Belum dibaca tetap; Pribadi, Grup, dan folder bisa digeser.
  Widget filterBar(int unread) => Padding(
        padding: const EdgeInsets.fromLTRB(9, 10, 9, 6),
        child: SizedBox(
          height: 40,
          child: LayoutBuilder(builder: (_, box) {
            final unit = box.maxWidth / 4;
            return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(width: unit * .85, child: _filter('', 'Semua')),
              SizedBox(width: unit * 1.3, child: _filter('unread', 'Belum dibaca', count: unread)),
              Expanded(
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (final f in [('dm', 'Pribadi'), ('group', 'Grup'), for (final n in folders.value.keys) ('f:$n', n)])
                    SizedBox(width: unit * .925, child: _filter(f.$1, f.$2)),
                ]),
              ),
            ]);
          }),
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
    final unread = chats.fold<int>(0, (n, c) => n + (c['type'] != 'channel' && (c['unread'] as int) > 0 ? 1 : 0));

    Widget body;
    PreferredSizeWidget? bar;
    Widget? fab;
    switch (tab) {
      case 0:
        bar = digoraBar('Digora Market', actions: [
          IconButton(icon: const Icon(Icons.search), onPressed: () async { await open(context, const FindPage()); load(); }),
        ]);
        body = Column(children: [
          filterBar(unread),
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

    return Scaffold(
      appBar: bar,
      body: body,
      floatingActionButton: fab,
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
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

class ChatTile extends StatelessWidget {
  const ChatTile(this.chat, {super.key, required this.onReturn});
  final Map<String, dynamic> chat;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) {
    final unread = chat['unread'] as int;
    final icon = {'group': Icons.group, 'channel': Icons.campaign}[chat['type']];
    final last = '${chat['last']}';
    return ListTile(
      leading: Avatar('${chat['name']}', '${chat['photo']}', radius: 26),
      title: Row(children: [
        if (icon != null) Padding(padding: const EdgeInsets.only(right: 4), child: Icon(icon, size: 16)),
        Expanded(child: Text('${chat['name']}', maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700))),
      ]),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (chat['type'] != 'dm' && '${chat['username']}'.isNotEmpty)
          Text('@${chat['username']}',
              maxLines: 1, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 12, fontWeight: FontWeight.w600)),
        Text(last.isEmpty ? '${chat['members']} anggota' : last, maxLines: 1, overflow: TextOverflow.ellipsis),
      ]),
      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text(when(chat['lastAt'] as num), style: const TextStyle(fontSize: 12)),
        if (unread > 0) ...[const SizedBox(height: 4), Badge(label: Text('$unread'), backgroundColor: green)],
      ]),
      onTap: () async {
        await open(context, ChatPage(chat));
        onReturn();
      },
    );
  }
}
