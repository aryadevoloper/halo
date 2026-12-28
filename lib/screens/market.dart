import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api.dart';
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

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Pasar', style: TextStyle(fontWeight: FontWeight.w800)), bottom: const Awning()),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () async {
            final ok = await open<bool>(context, const ComposePage());
            if (ok == true && mounted) {
              setState(() => version++);
              loadCategories();
            }
          },
          icon: const Icon(Icons.sell_outlined),
          label: const Text('Posting'),
        ),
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
          Expanded(child: PostList(key: ValueKey(version), query: 'q=${Uri.encodeQueryComponent(q)}&cat=$cat')),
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
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ListTile(
          leading: Avatar('${u['name']}', '${u['photo']}', radius: 20),
          title: Text('${u['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('${when(post['at'] as num)}${'${post['category']}'.isEmpty ? '' : ' · #${post['category']}'}'),
          onTap: mine ? null : () => open(context, UserPage('${u['id']}', initial: u)),
          trailing: PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'report') await report(context, 'post', '${post['id']}');
              if (v == 'sold') await act('sold');
              if (v == 'delete' && await confirm(context, 'Hapus postingan ini?', 'Hapus')) await act('delete');
            },
            itemBuilder: (_) => [
              if (mine) PopupMenuItem(value: 'sold', child: Text(sold ? 'Tandai tersedia' : 'Tandai terjual')),
              if (mine) const PopupMenuItem(value: 'delete', child: Text('Hapus')),
              if (!mine) const PopupMenuItem(value: 'report', child: Text('Lapor')),
            ],
          ),
        ),
        if ('${post['text']}'.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: Text('${post['text']}')),
        if ('${post['photo']}'.isNotEmpty)
          GestureDetector(
            onTap: () => open(context, PhotoPage('${post['photo']}')),
            child: Image.network(mediaUrl('${post['photo']}'), width: double.infinity, height: 240, fit: BoxFit.cover),
          ),
        if (price > 0 || sold)
          Padding(padding: const EdgeInsets.only(top: 10), child: Align(alignment: Alignment.centerRight, child: PriceTag(price, sold: sold))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(children: [
            TextButton.icon(
              onPressed: () => act('like'),
              icon: Icon(post['liked'] == true ? Icons.favorite : Icons.favorite_border),
              label: Text('${post['likes']}'),
            ),
            TextButton.icon(onPressed: comments, icon: const Icon(Icons.mode_comment_outlined), label: Text('${post['comments']}')),
            const Spacer(),
            IconButton(
              tooltip: 'Simpan',
              icon: Icon(post['saved'] == true ? Icons.bookmark : Icons.bookmark_border),
              onPressed: () => act('save'),
            ),
            if (!mine && !sold)
              TextButton.icon(
                  onPressed: () => startChat(context, '${u['id']}'), icon: const Icon(Icons.send), label: const Text('Chat penjual')),
          ]),
        ),
      ]),
    );
  }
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
    final ok = await attempt(context, () async => Api.post('/posts/${widget.postId}/comments', {'text': text}));
    if (ok && mounted) {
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
                  for (final c in list)
                    ListTile(
                      onTap: () => open(context, UserPage('${c['user']['id']}', initial: c['user'] as Map<String, dynamic>)),
                      leading: Avatar('${c['user']['name']}', '${c['user']['photo']}', radius: 17),
                      title: Text('${c['user']['name']}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                      subtitle: Text('${c['text']}'),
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
                      hintText: 'Tulis komentar', counterText: '', suffixIcon: IconButton(icon: const Icon(Icons.send), onPressed: send)),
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
  String photo = '';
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
          if (photo.isNotEmpty) Image.network(mediaUrl(photo), height: 220, fit: BoxFit.cover),
          OutlinedButton.icon(
            icon: const Icon(Icons.image_outlined),
            label: Text(photo.isEmpty ? 'Tambah foto' : 'Ganti foto'),
            onPressed: busy
                ? null
                : () => run(() async {
                      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1280, imageQuality: 75);
                      if (x == null) return;
                      final url = await Api.upload(await x.readAsBytes());
                      if (mounted) setState(() => photo = url);
                    }),
          ),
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
                        'photo': photo,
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
