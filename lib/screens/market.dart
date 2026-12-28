import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:visibility_detector/visibility_detector.dart';

import '../api.dart';
import '../linked.dart';
import '../ui.dart';
import 'chat.dart';
import 'rooms.dart';

/// Daftar postingan dengan muat-lebih-banyak.
class PostList extends StatefulWidget {
  const PostList({super.key, this.query = '', this.header});
  final String query;
  final Widget? header;
  @override
  State<PostList> createState() => _PostListState();
}

class _PostListState extends State<PostList> {
  List<dynamic> posts = [];
  bool loading = true, more = false;
  String? error;
  int request = 0;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(PostList old) {
    super.didUpdateWidget(old);
    if (old.query != widget.query) load();
  }

  Future<void> load({bool next = false}) async {
    final mine = ++request;
    try {
      final before = next && posts.isNotEmpty ? '&before=${posts.last['at']}' : '';
      final r = await Api.get('/posts?${widget.query}$before') as List<dynamic>;
      if (!mounted || mine != request) return;
      setState(() {
        posts = next ? [...posts, ...r] : r;
        more = r.length == 20;
        loading = false;
        error = null;
      });
    } catch (e) {
      if (mounted && mine == request) setState(() { loading = false; error = '$e'; });
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: load,
        child: ListView(padding: const EdgeInsets.only(bottom: 90), children: [
          if (widget.header != null) widget.header!,
          if (loading)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else if (posts.isEmpty)
            Empty(Icons.storefront_outlined, error ?? 'Belum ada postingan'),
          for (final p in posts)
            PostCard(
              p as Map<String, dynamic>,
              key: ValueKey('${p['id']}'),
              onDeleted: () => setState(() => posts.removeWhere((x) => x['id'] == p['id'])),
            ),
          if (more) TextButton(onPressed: () => load(next: true), child: const Text('Muat lagi')),
        ]),
      );
}

class MarketPage extends StatefulWidget {
  const MarketPage({super.key});
  @override
  State<MarketPage> createState() => _MarketPageState();
}

class _MarketPageState extends State<MarketPage> {
  String q = '', cat = '';
  Map<String, int> counts = {};
  int version = 0;

  @override
  void initState() {
    super.initState();
    loadCategories();
  }

  Future<void> loadCategories() async {
    try {
      final r = await Api.get('/categories') as List<dynamic>;
      if (mounted) setState(() => counts = {for (final c in r) '${c['name']}': c['count'] as int});
    } catch (_) {}
  }

  Widget composer() => ListTile(
        leading: Avatar('${Api.me['name']}', '${Api.me['photo'] ?? ''}', radius: 20),
        title: const Text('Jual apa hari ini?'),
        trailing: const Icon(Icons.photo_library_outlined),
        onTap: () async {
          final ok = await open<bool>(context, const ComposePage());
          if (ok == true && mounted) {
            setState(() => version++);
            loadCategories();
          }
        },
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Pasar', style: TextStyle(fontWeight: FontWeight.w800)), bottom: const Awning()),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              textInputAction: TextInputAction.search,
              onSubmitted: (v) => setState(() => q = v.trim()),
              decoration: const InputDecoration(hintText: 'Cari akun, item, game...', prefixIcon: Icon(Icons.search), isDense: true),
            ),
          ),
          ChipRow(
            first: CategoryTile('', selected: cat.isEmpty, onTap: () => setState(() => cat = '')),
            rest: [
              for (final c in <String>{...defaultCategories, ...counts.keys})
                CategoryTile(c, selected: cat == c, onTap: () => setState(() => cat = c)),
            ],
          ),
          Expanded(child: PostList(key: ValueKey(version), query: 'q=${Uri.encodeQueryComponent(q)}&cat=$cat', header: composer())),
        ]),
      );
}

class PostCard extends StatefulWidget {
  const PostCard(this.post, {super.key, required this.onDeleted});
  final Map<String, dynamic> post;
  final VoidCallback onDeleted;
  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  late Map<String, dynamic> post = widget.post;

  @override
  void didUpdateWidget(PostCard old) {
    super.didUpdateWidget(old);
    if (old.post != widget.post) post = widget.post;
  }

  Future<void> act(String action) async {
    await attempt(context, () async {
      final r = await Api.post('/posts/${post['id']}/$action');
      if (!mounted) return;
      if (action == 'delete') {
        widget.onDeleted();
      } else {
        setState(() => post = Map<String, dynamic>.from(r));
      }
    });
  }

  Future<void> comments() async {
    final count = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (_) => Comments('${post['id']}'),
    );
    if (count != null && mounted) setState(() => post = {...post, 'comments': count});
  }

  @override
  Widget build(BuildContext context) {
    final u = post['user'] as Map<String, dynamic>;
    final price = post['price'] as num;
    final sold = post['sold'] == true;
    final mine = post['mine'] == true;
    final photos = List<String>.from(post['photos'] ?? []), video = '${post['video'] ?? ''}';
    Widget action(IconData icon, String label, VoidCallback onTap) =>
        Expanded(child: TextButton.icon(onPressed: onTap, icon: Icon(icon, size: 20), label: Text(label, maxLines: 1)));
    return Container(
      decoration: BoxDecoration(border: Border(top: BorderSide(width: 8, color: Theme.of(context).colorScheme.surfaceContainerHighest))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ListTile(
          leading: Avatar('${u['name']}', '${u['photo']}', radius: 20),
          title: Text('${u['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('${when(post['at'] as num)}${'${post['category']}'.isEmpty ? '' : ' · #${post['category']}'}'),
          onTap: mine ? null : () => open(context, UserPage('${u['id']}', initial: u)),
          trailing: PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'save') await act('save');
              if (v == 'report') await report(context, 'post', '${post['id']}');
              if (v == 'sold') await act('sold');
              if (v == 'delete' && await confirm(context, 'Hapus postingan ini?', 'Hapus')) await act('delete');
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'save', child: Text(post['saved'] == true ? 'Batal simpan' : 'Simpan')),
              if (mine) PopupMenuItem(value: 'sold', child: Text(sold ? 'Tandai tersedia' : 'Tandai terjual')),
              if (mine) const PopupMenuItem(value: 'delete', child: Text('Hapus')),
              if (!mine) const PopupMenuItem(value: 'report', child: Text('Lapor')),
            ],
          ),
        ),
        if ('${post['text']}'.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: LinkedText('${post['text']}')),
        if (video.isNotEmpty) FeedVideo(video),
        if (photos.isNotEmpty) PhotoGrid(photos),
        if (price > 0 || sold)
          Padding(padding: const EdgeInsets.only(top: 10), child: Align(alignment: Alignment.centerRight, child: PriceTag(price, sold: sold))),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text('${post['likes']} suka · ${post['comments']} komentar', style: const TextStyle(fontSize: 12)),
        ),
        const Divider(height: 1),
        Row(children: [
          action(post['liked'] == true ? Icons.thumb_up : Icons.thumb_up_outlined, 'Suka', () => act('like')),
          action(Icons.mode_comment_outlined, 'Komentar', comments),
          action(Icons.share_outlined, 'Bagikan', share),
        ]),
        if (!mine && !sold)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: FilledButton.tonalIcon(onPressed: () => startChat(context, '${u['id']}'), icon: const Icon(Icons.send), label: const Text('Chat penjual')),
          ),
      ]),
    );
  }

  Future<void> share() async {
    await attempt(context, () async {
      final chats = await Api.get('/chats') as List<dynamic>;
      if (!mounted) return;
      final to = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: ListView(shrinkWrap: true, children: [
            const ListTile(title: Text('Bagikan ke chat')),
            for (final x in chats)
              if (x['canPost'] == true)
                ListTile(leading: Avatar('${x['name']}', '${x['photo']}'), title: Text('${x['name']}'), onTap: () => Navigator.pop(c, '${x['id']}')),
          ]),
        ),
      );
      if (to == null) return;
      await Api.post('/chats/$to/messages', {'type': 'post', 'postId': post['id']});
      if (mounted) toast(context, 'Dibagikan');
    });
  }
}

class PostPage extends StatelessWidget {
  const PostPage(this.id, {super.key});
  final String id;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: digoraBar('Postingan'),
        body: FutureBuilder<dynamic>(
          future: Api.get('/posts/$id'),
          builder: (context, snap) {
            if (snap.hasError) return Empty(Icons.error_outline, '${snap.error}');
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            return ListView(children: [PostCard(Map<String, dynamic>.from(snap.data as Map), onDeleted: () => Navigator.pop(context))]);
          },
        ),
      );
}

class PhotoGrid extends StatelessWidget {
  const PhotoGrid(this.photos, {super.key});
  final List<String> photos;

  Widget tile(BuildContext context, int i, double height) => GestureDetector(
        onTap: () => open(context, Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
          body: PageView(controller: PageController(initialPage: i), children: [
            for (final p in photos) InteractiveViewer(child: Image.network(mediaUrl(p))),
          ]),
        )),
        child: Stack(children: [
          Image.network(mediaUrl(photos[i]), width: double.infinity, height: height, fit: BoxFit.cover),
          if (i == 3 && photos.length > 4)
            Positioned.fill(
              child: ColoredBox(color: Colors.black54, child: Center(child: Text('+${photos.length - 4}', style: const TextStyle(color: Colors.white, fontSize: 28)))),
            ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    if (photos.length == 1) return tile(context, 0, 300);
    final n = photos.length > 4 ? 4 : photos.length;
    return Column(children: [
      for (var r = 0; r < n; r += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Row(children: [
            Expanded(child: tile(context, r, 180)),
            if (r + 1 < n) ...[const SizedBox(width: 2), Expanded(child: tile(context, r + 1, 180))],
          ]),
        ),
    ]);
  }
}

/// Putar otomatis tanpa suara saat terlihat; ketuk untuk layar penuh.
class FeedVideo extends StatefulWidget {
  const FeedVideo(this.media, {super.key});
  final String media;
  @override
  State<FeedVideo> createState() => _FeedVideoState();
}

class _FeedVideoState extends State<FeedVideo> {
  VideoPlayerController? v;
  bool visible = false, full = false;

  Future<void> seen(VisibilityInfo info) async {
    if (!mounted || full) return;
    visible = info.visibleFraction > .6;
    if (visible && v == null) {
      final c = v = VideoPlayerController.networkUrl(Uri.parse(mediaUrl(widget.media)));
      try {
        await c.initialize();
        await c.setVolume(0);
        await c.setLooping(true);
      } catch (_) {
        return;
      }
      if (!mounted) return;
      setState(() {});
    }
    if (v?.value.isInitialized != true) return;
    visible ? v!.play() : v!.pause();
  }

  Future<void> fullScreen() async {
    final c = v;
    if (c == null || !c.value.isInitialized) return;
    full = true;
    c.setVolume(1);
    c.play();
    await open(context, Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
      body: GestureDetector(
        onTap: () => c.value.isPlaying ? c.pause() : c.play(),
        child: Center(child: AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoPlayer(c))),
      ),
    ));
    full = false;
    if (mounted) c.setVolume(0);
  }

  @override
  void dispose() {
    v?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => VisibilityDetector(
        key: ValueKey('video${widget.media}${identityHashCode(this)}'),
        onVisibilityChanged: seen,
        child: GestureDetector(
          onTap: fullScreen,
          child: Container(
            height: 300,
            color: Colors.black,
            alignment: Alignment.center,
            child: v?.value.isInitialized == true
                ? AspectRatio(aspectRatio: v!.value.aspectRatio, child: VideoPlayer(v!))
                : const Icon(Icons.play_circle_outline, color: Colors.white, size: 56),
          ),
        ),
      );
}

class Comments extends StatefulWidget {
  const Comments(this.postId, {super.key});
  final String postId;
  @override
  State<Comments> createState() => _CommentsState();
}

class _CommentsState extends State<Comments> {
  List<dynamic> list = [];
  bool loaded = false;
  Map<String, dynamic>? replyTo;
  final input = TextEditingController();

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> load() async {
    await attempt(context, () async {
      final r = await Api.get('/posts/${widget.postId}/comments') as List<dynamic>;
      if (mounted) setState(() { list = r; loaded = true; });
    });
  }

  Future<void> send() async {
    final text = input.text.trim();
    if (text.isEmpty) return;
    final ok = await attempt(context, () async => Api.post('/posts/${widget.postId}/comments', {'text': text, 'parent': replyTo?['id']}));
    if (ok && mounted) {
      replyTo = null;
      input.clear();
      await load();
    }
  }

  @override
  Widget build(BuildContext context) => PopScope<int>(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) Navigator.pop(context, loaded ? list.length : null);
        },
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: SizedBox(
            height: MediaQuery.of(context).size.height * .6,
            child: Column(children: [
              const Padding(padding: EdgeInsets.all(14), child: Text('Komentar', style: TextStyle(fontWeight: FontWeight.w800))),
              Expanded(
                child: ListView(children: [
                  for (final top in list.where((c) => c['parent'] == ''))
                    for (final c in [top, ...list.where((r) => r['parent'] == top['id'])])
                      ListTile(
                        contentPadding: EdgeInsets.only(left: c['parent'] == '' ? 16 : 56, right: 8),
                        onTap: () => open(context, UserPage('${c['user']['id']}', initial: c['user'] as Map<String, dynamic>)),
                        leading: Avatar('${c['user']['name']}', '${c['user']['photo']}', radius: 17),
                        title: Text('${c['user']['name']}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                        subtitle: Text('${c['text']}'),
                        trailing: TextButton(onPressed: () => setState(() => replyTo = c as Map<String, dynamic>), child: const Text('Balas')),
                      ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: TextField(
                  controller: input,
                  maxLength: 500,
                  onSubmitted: (_) => send(),
                  decoration: InputDecoration(
                      hintText: replyTo == null ? 'Tulis komentar' : 'Balas ${replyTo!['user']['name']}', counterText: '', suffixIcon: IconButton(icon: const Icon(Icons.send), onPressed: send)),
                ),
              ),
            ]),
          ),
        ),
      );
}

class ComposePage extends StatefulWidget {
  const ComposePage({super.key});
  @override
  State<ComposePage> createState() => _ComposePageState();
}

class _ComposePageState extends State<ComposePage> {
  final text = TextEditingController(), category = TextEditingController(), price = TextEditingController();
  List<String> photos = [];
  String video = '';
  bool busy = false;

  @override
  void dispose() {
    text.dispose();
    category.dispose();
    price.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() action) async {
    setState(() => busy = true);
    await attempt(context, action);
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: digoraBar('Buat postingan'),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(controller: text, maxLines: 5, maxLength: 2000,
              decoration: const InputDecoration(hintText: 'Jual apa? Tulis detail akun atau barangnya')),
          if (photos.isNotEmpty) PhotoGrid(photos),
          if (video.isNotEmpty) const ListTile(leading: Icon(Icons.check_circle), title: Text('Video siap diposting')),
          if (busy) const LinearProgressIndicator(),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.image_outlined),
                label: const Text('Foto'),
                onPressed: busy
                    ? null
                    : () => run(() async {
                          final picked = await ImagePicker().pickMultiImage(maxWidth: 1280, imageQuality: 75);
                          if (picked.isEmpty) return;
                          final urls = <String>[];
                          for (final x in picked.take(10)) {
                            urls.add(await Api.upload(await x.readAsBytes()));
                          }
                          if (mounted) setState(() { photos = urls; video = ''; });
                        }),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.videocam_outlined),
                label: const Text('Video'),
                onPressed: busy
                    ? null
                    : () => run(() async {
                          final x = await ImagePicker().pickVideo(source: ImageSource.gallery);
                          if (x == null) return;
                          if (await x.length() > 20 * 1024 * 1024) throw ApiError('Video maksimal 20 MB');
                          final url = await Api.uploadVideo(await x.readAsBytes());
                          if (mounted) setState(() { video = url; photos = []; });
                        }),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          const Text('Pilih kategori', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in defaultCategories)
              CategoryTile(c, selected: category.text == c, onTap: () => setState(() => category.text = c)),
          ]),
          const SizedBox(height: 10),
          TextField(controller: category, maxLength: 20, onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Atau tulis kategori sendiri', prefixText: '# ', counterText: '')),
          const SizedBox(height: 12),
          TextField(controller: price, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Harga (opsional)', prefixText: 'Rp ')),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: busy
                ? null
                : () => run(() async {
                      await Api.post('/posts', {
                        'text': text.text.trim(),
                        'photos': photos,
                        'video': video,
                        'category': category.text.trim(),
                        'price': int.tryParse(price.text.replaceAll(RegExp(r'\D'), '')) ?? 0,
                      });
                      if (context.mounted) Navigator.pop(context, true);
                    }),
            child: const Text('Terbitkan'),
          ),
        ]),
      );
}
