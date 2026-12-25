import 'package:flutter/material.dart';

import '../api.dart';
import '../ui.dart';
import 'account.dart';
import 'chat.dart';
import 'market.dart';
import 'rooms.dart';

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
    load();
  }

  @override
  void dispose() {
    Api.tick.removeListener(load);
    super.dispose();
  }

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

  Widget _filterTab(String value, String label, IconData icon) {
    final selected = filter == value;
    final scheme = Theme.of(context).colorScheme;
    final unread = chats.where((c) => c['type'] != 'channel' && (value.isEmpty || c['type'] == value) && (c['unread'] as int) > 0).length;
    final color = selected ? scheme.onPrimary : scheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Material(
        color: selected ? scheme.primary : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() => filter = value),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 5),
              Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13)),
              if (unread > 0) ...[const SizedBox(width: 5), Badge(label: Text('$unread'), backgroundColor: amber, textColor: deepGreen)],
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final talks = chats.where((c) => c['type'] != 'channel' && (filter.isEmpty || c['type'] == filter)).toList();
    final channels = chats.where((c) => c['type'] == 'channel').toList();
    final unread = chats.fold<int>(0, (n, c) => n + (c['type'] != 'channel' && (c['unread'] as int) > 0 ? 1 : 0));

    Widget body;
    PreferredSizeWidget? bar;
    Widget? fab;
    switch (tab) {
      case 0:
        bar = digoraBar('Digora', actions: [
          IconButton(icon: const Icon(Icons.search), onPressed: () async { await open(context, const FindPage()); load(); }),
        ]);
        body = Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
            child: Row(children: [
              for (final f in const [('', 'Semua', Icons.forum_rounded), ('dm', 'Pribadi', Icons.person_rounded), ('group', 'Grup', Icons.groups_rounded)])
                Expanded(child: _filterTab(f.$1, f.$2, f.$3)),
            ]),
          ),
          Expanded(child: list(talks, 'Belum ada chat.\nTekan tombol pensil untuk mulai.')),
        ]);
        fab = FloatingActionButton(
          onPressed: () async { await open(context, const FindPage()); load(); },
          child: const Icon(Icons.edit),
        );
      case 1:
        bar = digoraBar('Saluran', actions: [
          IconButton(icon: const Icon(Icons.search), onPressed: () async { await open(context, const FindPage(initialTab: 1)); load(); }),
        ]);
        body = list(channels, 'Belum ikut saluran.\nCari saluran atau buat sendiri.');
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
          const NavigationDestination(icon: Icon(Icons.campaign_outlined), selectedIcon: Icon(Icons.campaign), label: 'Saluran'),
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
