import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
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
    final video = await showModalBottomSheet<bool>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo), title: const Text('Foto'), onTap: () => Navigator.pop(c, false)),
          ListTile(leading: const Icon(Icons.videocam), title: const Text('Video (tampil maks. 90 detik)'), onTap: () => Navigator.pop(c, true)),
        ]),
      ),
    );
    if (video == null || !mounted) return;
    setState(() => busy = true);
    await attempt(context, () async {
      final picker = ImagePicker();
      final x = video
          ? await picker.pickVideo(source: ImageSource.gallery)
          : await picker.pickImage(source: ImageSource.gallery, maxWidth: 1280, imageQuality: 75);
      if (x == null) return;
      var start = 0;
      if (video) {
        final v = VideoPlayerController.file(File(x.path));
        var total = 0;
        try {
          await v.initialize();
          total = v.value.duration.inSeconds;
        } finally {
          await v.dispose();
        }
        if (await x.length() > 20 * 1024 * 1024) throw ApiError('Video maksimal 20 MB');
        if (total > 90) {
          if (!mounted) return;
          final picked = await trim(total);
          if (picked == null) return;
          start = picked;
        }
      }
      final bytes = await x.readAsBytes();
      await Api.post('/stories', {'photo': video ? await Api.uploadVideo(bytes) : await Api.upload(bytes), 'start': start});
      await load();
    });
    if (mounted) setState(() => busy = false);
  }

  /// Garis potong: pilih bagian 90 detik yang ditampilkan.
  Future<int?> trim(int total) {
    var from = 0.0;
    String t(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
    return showDialog<int>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Potong video'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${t(from.round())} sampai ${t(from.round() + 90)}'),
            Slider(value: from, max: (total - 90).toDouble(), onChanged: (v) => set(() => from = v)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(c, from.round()), child: const Text('Kirim')),
          ],
        ),
      ),
    );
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
        for (final g in [...groups.values.where((g) => g[0]['user']['id'] == Api.me['id']), ...groups.values.where((g) => g[0]['user']['id'] != Api.me['id'])])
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

class _StoryViewState extends State<StoryView> with SingleTickerProviderStateMixin {
  int i = 0;
  VideoPlayerController? video;
  // foto tampil 20 detik, video sesuai durasinya
  late final timer = AnimationController(vsync: this, duration: const Duration(seconds: 20));

  Future<void> play() async {
    timer.reset();
    video?.dispose();
    video = null;
    final url = '${widget.stories[i]['photo']}';
    if (!url.endsWith('.mp4')) {
      timer.duration = const Duration(seconds: 20);
      timer.forward();
      return;
    }
    final v = video = VideoPlayerController.networkUrl(Uri.parse(mediaUrl(url)));
    try {
      await v.initialize();
    } catch (_) {
      if (mounted && video == v) timer.forward();
      return;
    }
    if (!mounted || video != v) return;
    setState(() {});
    final start = Duration(seconds: (widget.stories[i]['start'] as num? ?? 0).toInt());
    final rest = v.value.duration - start;
    await v.seekTo(start);
    if (!mounted || video != v) return;
    timer.duration = rest > const Duration(seconds: 90) ? const Duration(seconds: 90) : rest;
    v.play();
    timer.forward();
  }

  void next() {
    if (!mounted) return;
    if (i + 1 >= widget.stories.length) return Navigator.pop(context);
    setState(() => i++);
    play();
    seen();
  }

  @override
  void dispose() {
    timer.dispose();
    video?.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    timer.addStatusListener((st) {
      // jangan tutup halaman lain yang sedang di atas status
      if (st == AnimationStatus.completed && ModalRoute.of(context)?.isCurrent == true) next();
    });
    play();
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
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: GestureDetector(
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
        onTap: next,
        onLongPressStart: (_) { timer.stop(); video?.pause(); },
        onLongPressEnd: (_) { timer.forward(); video?.play(); },
        child: Column(children: [
          AnimatedBuilder(animation: timer, builder: (_, __) => LinearProgressIndicator(value: timer.value, color: Colors.white, backgroundColor: Colors.white24)),
          Expanded(
            child: Center(
              child: !'${s['photo']}'.endsWith('.mp4')
                  ? Image.network(mediaUrl('${s['photo']}'))
                  : video?.value.isInitialized == true
                      ? AspectRatio(aspectRatio: video!.value.aspectRatio, child: VideoPlayer(video!))
                      : const CircularProgressIndicator(),
            ),
          ),
        ]),
      ),
    );
  }
}
