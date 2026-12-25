import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api.dart';
import '../ui.dart';
import 'rooms.dart';

/// Deretan story 24 jam dari diri sendiri dan akun yang diikuti.
class StoryBar extends StatefulWidget {
  const StoryBar({super.key});
  @override
  State<StoryBar> createState() => _StoryBarState();
}

class _StoryBarState extends State<StoryBar> {
  List<dynamic> list = [];
  bool busy = false;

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
      final r = await Api.get('/stories') as List<dynamic>;
      if (mounted) setState(() => list = r);
    } catch (_) {}
  }

  Future<void> add() async {
    if (busy) return;
    setState(() => busy = true);
    await attempt(context, () async {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1280, imageQuality: 75);
      if (x == null) return;
      await Api.post('/stories', {'photo': await Api.upload(await x.readAsBytes())});
      await load();
    });
    if (mounted) setState(() => busy = false);
  }

  Widget bubble(Widget avatar, String label, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 72,
          child: Column(children: [
            avatar,
            const SizedBox(height: 4),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<dynamic>>{};
    for (final s in list) {
      (groups['${s['user']['id']}'] ??= []).add(s);
    }
    return SizedBox(
      height: 82,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(8, 8, 8, 0), children: [
        bubble(
            CircleAvatar(radius: 26, child: busy ? const CircularProgressIndicator() : const Icon(Icons.add)), 'Buat status', add),
        for (final g in groups.values)
          bubble(
            CircleAvatar(radius: 28, backgroundColor: amber, child: Avatar('${g[0]['user']['name']}', '${g[0]['user']['photo']}', radius: 25)),
            g[0]['user']['id'] == Api.me['id'] ? 'Status kamu' : '${g[0]['user']['name']}',
            () => open(context, StoryView(g)),
          ),
      ]),
    );
  }
}

/// Ketuk untuk story berikutnya.
class StoryView extends StatefulWidget {
  const StoryView(this.stories, {super.key});
  final List<dynamic> stories;
  @override
  State<StoryView> createState() => _StoryViewState();
}

class _StoryViewState extends State<StoryView> {
  int i = 0;

  @override
  void initState() {
    super.initState();
    seen();
  }

  Future<void> seen() async {
    try {
      await Api.post('/stories/${widget.stories[i]['id']}/view');
    } catch (_) {}
  }

  void showViewers(List<dynamic> list) => showModalBottomSheet<void>(
        context: context,
        builder: (_) => SafeArea(
          child: list.isEmpty
              ? const Padding(padding: EdgeInsets.all(24), child: Text('Belum ada yang melihat'))
              : ListView(shrinkWrap: true, children: [
                  for (final u in list) ListTile(leading: Avatar('${u['name']}', '${u['photo']}'), title: Text('${u['name']}')),
                ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = widget.stories[i];
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, title: GestureDetector(
          onTap: () => open(context, UserPage('${s['user']['id']}', initial: s['user'] as Map<String, dynamic>)),
          child: Text('${s['user']['name']} · ${when(s['at'] as num)}'))),
      bottomNavigationBar: s['user']['id'] != Api.me['id']
          ? null
          : SafeArea(
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                TextButton.icon(
                  icon: const Icon(Icons.visibility_outlined),
                  label: Text('${(s['viewers'] as List<dynamic>? ?? []).length} dilihat'),
                  onPressed: () => showViewers(s['viewers'] as List<dynamic>? ?? []),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Hapus'),
                  onPressed: () async {
                    if (!await confirm(context, 'Hapus status ini?', 'Hapus') || !context.mounted) return;
                    final ok = await attempt(context, () async => Api.post('/stories/${s['id']}/delete'));
                    if (ok && context.mounted) Navigator.pop(context);
                  },
                ),
              ]),
            ),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (i + 1 >= widget.stories.length) return Navigator.pop(context);
          setState(() => i++);
          seen();
        },
        child: Center(child: Image.network(mediaUrl('${s['photo']}'))),
      ),
    );
  }
}
