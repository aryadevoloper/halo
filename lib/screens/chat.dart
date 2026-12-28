import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../api.dart';
import '../ui.dart';
import '../linked.dart';
import 'camera.dart';
import 'market.dart';
import 'rooms.dart';

/// Satu pemutar untuk semua voice note.
final _player = AudioPlayer();
final _playing = ValueNotifier<String>('');

class ChatPage extends StatefulWidget {
  const ChatPage(this.chat, {super.key});
  final Map<String, dynamic> chat;
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  late Map<String, dynamic> chat = widget.chat;
  late final String id = '${chat['id']}';
  List<dynamic> messages = []; // terbaru di urutan pertama
  final input = TextEditingController();
  final scroll = ScrollController();
  final recorder = AudioRecorder();
  StreamSubscription<void>? done;
  Timer? timer;
  bool recording = false, sending = false, noMore = false, loadingOld = false;
  int seconds = 0;

  @override
  void initState() {
    super.initState();
    Api.tick.addListener(load);
    done = _player.onPlayerComplete.listen((_) => _playing.value = '');
    scroll.addListener(() {
      if (scroll.position.pixels > scroll.position.maxScrollExtent - 200) loadOld();
    });
    load();
  }

  @override
  void dispose() {
    Api.tick.removeListener(load);
    done?.cancel();
    timer?.cancel();
    _player.stop();
    _playing.value = '';
    recorder.dispose();
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final info = Map<String, dynamic>.from(await Api.get('/chats/$id'));
      final fresh = await Api.get('/chats/$id/messages') as List<dynamic>;
      if (!mounted) return;
      setState(() {
        chat = info;
        final older = fresh.length < 50 ? <dynamic>[] : messages.where((m) => (m['at'] as num) < (fresh.last['at'] as num)).toList();
        messages = [...fresh, ...older];
      });
      if ((info['unread'] as int) > 0) await Api.post('/chats/$id/read');
    } on ApiError catch (e) {
      // chat dihapus atau kita dikeluarkan
      if (mounted && (e.code == 403 || e.code == 404)) {
        toast(context, e);
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
    }
  }

  Future<void> loadOld() async {
    if (loadingOld || noMore || messages.isEmpty) return;
    loadingOld = true;
    try {
      final old = await Api.get('/chats/$id/messages?before=${messages.last['at']}') as List<dynamic>;
      if (mounted) setState(() { messages = [...messages, ...old]; noMore = old.length < 50; });
    } catch (_) {}
    loadingOld = false;
  }

  Map<String, dynamic>? reply; // pesan yang sedang dibalas

  Future<bool> send(Map<String, dynamic> body) async {
    final to = reply;
    final ok = await attempt(context, () async => Api.post('/chats/$id/messages', {...body, if (to != null) 'replyTo': to['id']}));
    if (ok && mounted) setState(() => reply = null);
    if (ok) await load();
    return ok;
  }

  Future<void> sendText() async {
    final text = input.text.trim();
    if (text.isEmpty) return;
    input.clear();
    setState(() {});
    if (!await send({'type': 'text', 'text': text}) && mounted) input.text = text;
  }

  Future<void> openCamera() async {
    final shot = await open<(String, bool)>(context, const CameraPage());
    if (shot != null && mounted) await sendMedia(shot.$1, shot.$2);
  }

  Future<void> sendMedia(String path, bool video) async {
    final info = await open<(String, bool)>(context, PreviewPage(path, video));
    if (info == null || !mounted) return;
    setState(() => sending = true);
    await attempt(context, () async {
      final file = File(path);
      if (await file.length() > (video ? 60 : 8) * 1024 * 1024) throw ApiError(video ? 'Video maksimal 60 MB' : 'Foto terlalu besar');
      final bytes = await file.readAsBytes();
      final url = video ? await Api.uploadVideo(bytes) : await Api.upload(bytes);
      if (mounted) await send({'type': video ? 'video' : 'image', 'media': url, 'text': info.$1, 'once': info.$2});
    });
    if (mounted) setState(() => sending = false);
  }

  Future<void> startRecording() async {
    await attempt(context, () async {
      if (!await recorder.hasPermission()) {
        throw ApiError('Izinkan akses mikrofon dulu');
      }
      final dir = await getTemporaryDirectory();
      await _player.stop();
      _playing.value = '';
      await recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000), path: '${dir.path}/vn.m4a');
      if (!mounted) return;
      setState(() { recording = true; seconds = 0; });
      timer = Timer.periodic(const Duration(seconds: 1), (_) {
        setState(() => seconds++);
        if (seconds >= 300) stopRecording(keep: true);
      });
    });
  }

  Future<void> stopRecording({required bool keep}) async {
    if (!recording) return;
    timer?.cancel();
    final length = seconds;
    setState(() { recording = false; sending = keep; });
    await attempt(context, () async {
      final path = await recorder.stop();
      if (!keep || path == null || length < 1) return;
      final url = await Api.upload(await File(path).readAsBytes());
      if (mounted) await send({'type': 'voice', 'media': url, 'dur': length});
    });
    if (mounted) setState(() => sending = false);
  }

  Map<String, dynamic>? sel; // pesan yang sedang ditahan

  Future<String?> choose(String title, Map<String, String> items) => showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        builder: (c) => SafeArea(
          child: ListView(shrinkWrap: true, children: [
            ListTile(title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800))),
            for (final e in items.entries) ListTile(title: Text(e.value), onTap: () => Navigator.pop(c, e.key)),
          ]),
        ),
      );

  Future<void> act(String a) async {
    final m = sel!;
    setState(() => sel = null);
    final mine = m['from'] == Api.me['id'];
    if (a == 'reply') setState(() => reply = m);
    if (a == 'copy') await Clipboard.setData(ClipboardData(text: '${m['text']}'));
    if (a == 'report') await report(context, 'user', '${m['from']}');
    if (a == 'delete') {
      final pick = await choose('Hapus pesan?', {'me': 'Hapus untuk saya', if (mine || chat['isAdmin'] == true) 'all': 'Hapus untuk semua', '': 'Batal'});
      if (pick == null || pick.isEmpty || !mounted) return;
      final ok = await attempt(context, () async => Api.post('/messages/${m['id']}/delete', {'all': pick == 'all'}));
      if (ok && mounted) setState(() => messages.removeWhere((x) => x['id'] == m['id']));
      await load();
    }
    if (a == 'edit') {
      final text = await askText(context, 'Edit pesan', initial: '${m['text']}');
      if (text == null || text.isEmpty || !mounted) return;
      await attempt(context, () async => Api.post('/messages/${m['id']}/edit', {'text': text}));
      await load();
    }
    if (a == 'forward') {
      await attempt(context, () async {
        final all = await Api.get('/chats') as List<dynamic>;
        if (!mounted) return;
        final picked = <String>{};
        final ok = await showModalBottomSheet<bool>(
          context: context,
          showDragHandle: true,
          builder: (c) => StatefulBuilder(
            builder: (c, set) => SafeArea(
              child: Column(children: [
                Expanded(
                  child: ListView(children: [
                    for (final x in all)
                      if (x['canPost'] == true)
                        CheckboxListTile(
                          secondary: Avatar('${x['name']}', '${x['photo']}'),
                          title: Text('${x['name']}'),
                          value: picked.contains('${x['id']}'),
                          onChanged: (on) => set(() {
                            if (on != true) {
                              picked.remove('${x['id']}');
                            } else if (picked.length < 5) {
                              picked.add('${x['id']}');
                            }
                          }),
                        ),
                  ]),
                ),
                FilledButton(onPressed: () => Navigator.pop(c, picked.isNotEmpty), child: const Text('Teruskan (maks. 5)')),
              ]),
            ),
          ),
        );
        if (ok != true) return;
        for (final to in picked) {
          await Api.post('/chats/$to/messages', {for (final k in ['type', 'text', 'media', 'dur', 'options']) k: m[k], if (m['post'] != null) 'postId': m['post']['id'], 'fwd': true});
        }
        if (mounted) toast(context, 'Pesan diteruskan');
      });
    }
    if (a == 'info') {
      await attempt(context, () async {
        final list = await Api.get('/messages/${m['id']}/info') as List<dynamic>;
        if (!mounted) return;
        final seen = list.where((u) => u['read'] == true).length;
        await showModalBottomSheet<void>(
          context: context,
          builder: (_) => SafeArea(
            child: ListView(shrinkWrap: true, children: [
              ListTile(leading: const Icon(Icons.visibility), title: Text('Dilihat $seen dari ${list.length}')),
              for (final u in list)
                ListTile(
                  leading: Avatar('${u['name']}', '${u['photo']}'),
                  title: Text('${u['name']}'),
                  subtitle: Text(u['read'] == true ? 'Sudah dilihat' : 'Belum dilihat'),
                ),
            ]),
          ),
        );
      });
    }
  }

  PreferredSizeWidget selectionBar() {
    final m = sel!, mine = m['from'] == Api.me['id'];
    Widget btn(String a, IconData icon, String tip) => IconButton(icon: Icon(icon), tooltip: tip, onPressed: () => act(a));
    return AppBar(
      leading: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => sel = null)),
      actions: [
        if (chat['canPost'] == true) btn('reply', Icons.reply, 'Balas'),
        btn('delete', Icons.delete_outline, 'Hapus'),
        if ('${m['text']}'.isNotEmpty) btn('copy', Icons.copy, 'Salin'),
        if (m['once'] != true) btn('forward', Icons.forward, 'Teruskan'),
        if (mine && chat['type'] != 'dm') btn('info', Icons.info_outline, 'Info'),
        if (mine && m['type'] == 'text') btn('edit', Icons.edit_outlined, 'Edit'),
        if (!mine) btn('report', Icons.flag_outlined, 'Lapor'),
      ],
    );
  }

  Future<void> createPoll() async {
    final q = await askText(context, 'Pertanyaan voting');
    if (q == null || q.isEmpty || !mounted) return;
    final o = await askText(context, 'Pilihan (pisahkan dengan koma)', hint: 'Ya, Tidak');
    if (o == null || !mounted) return;
    await send({'type': 'poll', 'text': q, 'options': o.split(',')});
  }

  String day(Object? ms) {
    final d = DateTime.fromMillisecondsSinceEpoch((ms as num? ?? 0).toInt());
    return '${d.day}/${d.month}/${d.year}';
  }

  Widget intro() {
    final info = chat['type'] == 'dm'
        ? '${chat['name']} bergabung dengan Digora sejak ${day(chat['since'])}'
        : 'Grup dibuat oleh ${chat['creator']} pada ${day(chat['createdAt'])}';
    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          const Icon(Icons.lock_outline, size: 16),
          const Text('Koneksi ke server dilindungi HTTPS. Pesan belum terenkripsi end-to-end.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
          const SizedBox(height: 6),
          Text(info, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12)),
        ]),
      ),
    );
  }

  Widget composer() {
    if (chat['joined'] != true) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: FilledButton(
          onPressed: () async {
            await attempt(context, () async => Api.post('/chats/$id/join'));
            await load();
          },
          child: const Text('Gabung'),
        ),
      );
    }
    final other = chat['user'] as Map<String, dynamic>?;
    if (other != null && (Api.me['blocked'] as List<dynamic>? ?? []).contains(other['id'])) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: FilledButton.icon(
          icon: const Icon(Icons.lock_open),
          label: const Text('Buka blokir'),
          onPressed: () => attempt(context, () async {
            await Api.setMe(Map<String, dynamic>.from(await Api.post('/block', {'id': other['id'], 'on': false})));
            if (mounted) setState(() {});
          }),
        ),
      );
    }
    if (chat['canPost'] != true) {
      return const Padding(padding: EdgeInsets.all(16), child: Text('Hanya pemilik yang bisa mengirim'));
    }
    if (recording) {
      return Row(children: [
        IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => stopRecording(keep: false)),
        const Icon(Icons.fiber_manual_record, color: Colors.red, size: 16),
        const SizedBox(width: 8),
        Expanded(child: Text('Merekam ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}')),
        IconButton.filled(icon: const Icon(Icons.send), onPressed: () => stopRecording(keep: true)),
        const SizedBox(width: 8),
      ]);
    }
    final row = Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      IconButton(icon: const Icon(Icons.attach_file), tooltip: 'Lampiran', onPressed: attach),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: TextField(
            controller: input,
            minLines: 1,
            maxLines: 5,
            maxLength: 2000,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
                hintText: 'Pesan', counterText: '', isDense: true,
                suffixIcon: input.text.isEmpty ? IconButton(icon: const Icon(Icons.camera_alt_outlined), onPressed: sending ? null : openCamera) : null),
          ),
        ),
      ),
      const SizedBox(width: 4),
      input.text.trim().isEmpty
          ? IconButton.filled(icon: const Icon(Icons.mic), onPressed: sending ? null : startRecording)
          : IconButton.filled(icon: const Icon(Icons.send), onPressed: sendText),
      const SizedBox(width: 6),
    ]);
    if (reply == null) return row;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Material(
        child: ListTile(
          dense: true,
          leading: const Icon(Icons.reply),
          title: Text('${reply!['sender']['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('${reply!['text']}'.isNotEmpty ? '${reply!['text']}' : const {'image': '📷 Foto', 'video': '🎥 Video', 'voice': '🎤 Pesan suara'}[reply!['type']] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => reply = null)),
        ),
      ),
      row,
    ]);
  }

  Future<void> attach() async {
    Widget item(String v, IconData icon, String label, Color color) => InkWell(
          onTap: () => Navigator.pop(context, v),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(radius: 28, backgroundColor: color, child: Icon(icon, color: Colors.white)),
            const SizedBox(height: 6),
            Text(label),
          ]),
        );
    final v = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            item('gallery', Icons.photo, 'Galeri', Colors.purple),
            item('camera', Icons.camera_alt, 'Kamera', Colors.pink),
            item('poll', Icons.poll, 'Voting', Colors.teal),
          ]),
        ),
      ),
    );
    if (v == null || !mounted) return;
    if (v == 'poll') return createPoll();
    if (v == 'camera') return openCamera();
    await attempt(context, () async {
      final x = await ImagePicker().pickMedia(maxWidth: 1280, imageQuality: 75);
      if (x != null && mounted) await sendMedia(x.path, RegExp(r'\.(mp4|mov|3gp|mkv|webm)$', caseSensitive: false).hasMatch(x.path));
    });
  }

  Future<void> openOnce(Map<String, dynamic> m) async {
    await attempt(context, () async {
      final r = await Api.post('/messages/${m['id']}/open');
      if (!mounted) return;
      await open(context, m['type'] == 'video' ? VideoPage(mediaUrl('${r['media']}')) : PhotoPage('${r['media']}'));
      await load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = chat['user'] as Map<String, dynamic>?;
    final subtitle = user != null
        ? (user['online'] == true ? 'online' : 'offline')
        : '${chat['members']} ${chat['type'] == 'channel' ? 'pengikut' : 'anggota'}';
    return Scaffold(
      appBar: sel != null ? selectionBar() : AppBar(
        titleSpacing: 0,
        actions: [
          if (chat['type'] != 'dm' && '${chat['username']}'.isNotEmpty)
            IconButton(
              tooltip: 'Salin link',
              icon: const Icon(Icons.link),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: '$baseUrl/${chat['username']}'));
                toast(context, 'Link disalin');
              },
            ),
        ],
        title: InkWell(
          onTap: () async {
            await open(context, user != null ? UserPage('${user['id']}', initial: user) : RoomInfoPage(chat));
            if (mounted) load();
          },
          child: Row(children: [
            Avatar('${chat['name']}', '${chat['photo']}', radius: 19),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${chat['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16)),
                Text(subtitle, style: const TextStyle(fontSize: 12)),
              ]),
            ),
          ]),
        ),
      ),
      body: Container(
        decoration: BoxDecoration(
          image: DecorationImage(
            image: AssetImage(Theme.of(context).brightness == Brightness.dark ? 'assets/bg_dark.png' : 'assets/bg_light.png'),
            fit: BoxFit.cover,
          ),
        ),
        child: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView.builder(
                    controller: scroll,
                    reverse: true,
                    padding: const EdgeInsets.all(10),
                    itemCount: messages.length + (chat['type'] == 'channel' ? 0 : 1),
                    itemBuilder: (_, i) {
                      if (i == messages.length) return intro();
                      final m = messages[i] as Map<String, dynamic>;
                      final bubble = Bubble(
                        m,
                        key: ValueKey(m['id']),
                        mine: m['from'] == Api.me['id'],
                        showName: chat['type'] == 'group',
                        read: (m['at'] as num) <= (chat['otherRead'] as num),
                        isDm: chat['type'] != 'channel',
                        onLongPress: () => setState(() => sel = m),
                        selected: sel?['id'] == m['id'],
                        onOpen: () => openOnce(m),
                        onVote: (n) async {
                          await attempt(context, () async => Api.post('/messages/${m['id']}/vote', {'i': n}));
                          await load();
                        },
                      );
                      // geser ke kanan untuk membalas
                      return Dismissible(
                        key: ValueKey('r${m['id']}'),
                        direction: chat['canPost'] == true ? DismissDirection.startToEnd : DismissDirection.none,
                        confirmDismiss: (_) async {
                          setState(() => reply = m);
                          return false;
                        },
                        background: const Align(alignment: Alignment.centerLeft, child: Padding(padding: EdgeInsets.all(12), child: Icon(Icons.reply))),
                        child: bubble,
                      );
                    },
                  ),
          ),
          if (sending) const LinearProgressIndicator(),
          composer(),
        ]),
      )),
    );
  }
}

class Bubble extends StatelessWidget {
  const Bubble(this.m, {super.key, required this.mine, required this.showName, required this.read, required this.isDm, required this.onLongPress, required this.selected, required this.onVote, required this.onOpen});
  final VoidCallback onOpen;
  final bool selected;
  final void Function(int) onVote;
  final Map<String, dynamic> m;
  final bool mine, showName, read, isDm;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final color = mine ? (dark ? const Color(0xFF14532D) : const Color(0xFFD6F5DD)) : scheme.surfaceContainerHighest;
    Widget content;
    if (m['type'] == 'post') {
      final p = m['post'] as Map<String, dynamic>;
      content = InkWell(
        onTap: () => open(context, PostPage('${p['id']}')),
        child: SizedBox(
          width: 240,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if ('${p['photo']}'.isNotEmpty) ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(mediaUrl('${p['photo']}'), height: 150, fit: BoxFit.cover)),
            if (p['video'] == true) Container(height: 120, color: Colors.black, child: const Icon(Icons.play_circle, color: Colors.white, size: 48)),
            const SizedBox(height: 6),
            Text('${p['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
            if ('${p['text']}'.isNotEmpty) Text('${p['text']}', maxLines: 3, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            Text('Lihat postingan', style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700)),
          ]),
        ),
      );
    } else if (m['once'] == true) {
      final done = m['opened'] == true;
      content = TextButton.icon(
        icon: Icon(done ? Icons.looks_one_outlined : Icons.looks_one),
        label: Text(done ? 'Sudah dibuka' : m['type'] == 'video' ? 'Video sekali lihat' : 'Foto sekali lihat'),
        onPressed: done || mine ? null : onOpen,
      );
    } else if (m['type'] == 'video') {
      content = GestureDetector(
        onTap: () => open(context, VideoPage(mediaUrl('${m['media']}'))),
        child: Container(width: 230, height: 160, color: Colors.black, child: const Icon(Icons.play_circle, color: Colors.white, size: 56)),
      );
    } else if (m['type'] == 'image') {
      content = GestureDetector(
        onTap: () => open(context, PhotoPage('${m['media']}')),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(mediaUrl('${m['media']}'), width: 230, height: 230, fit: BoxFit.cover),
        ),
      );
    } else if (m['type'] == 'voice') {
      content = VoiceNote('${m['media']}', (m['dur'] as num).toInt());
    } else if (m['type'] == 'poll') {
      final options = m['options'] as List<dynamic>, votes = (m['votes'] ?? {}) as Map<String, dynamic>;
      content = SizedBox(
        width: 240,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('📊 ${m['text']}', style: const TextStyle(fontWeight: FontWeight.w700)),
          for (var i = 0; i < options.length; i++)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(votes[Api.me['id']] == i ? Icons.check_circle : Icons.circle_outlined),
              title: Text('${options[i]}'),
              trailing: Text('${votes.values.where((v) => v == i).length}'),
              onTap: () => onVote(i),
            ),
        ]),
      );
    } else {
      content = LinkedText('${m['text']}', style: const TextStyle(fontSize: 15.5));
    }
    return Container(
      color: selected ? green.withValues(alpha: .2) : null,
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Container(
          // saluran: kartu penuh kiri-kanan
          width: isDm ? null : double.infinity,
          constraints: isDm ? BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .8) : null,
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.fromLTRB(10, 7, 10, 5),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(mine ? 16 : 4),
              bottomRight: Radius.circular(mine ? 4 : 16),
            ),
          ),
          child: Column(crossAxisAlignment: isDm ? CrossAxisAlignment.end : CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (showName && !mine)
              Align(
                widthFactor: 1,
                alignment: Alignment.centerLeft,
                child: GestureDetector(
                  onTap: () => open(context, UserPage('${m['sender']['id']}', initial: m['sender'] as Map<String, dynamic>)),
                  child: Text('${m['sender']['name']}', style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700, fontSize: 13)),
                ),
              ),
            if (m['reply'] != null)
              Container(
                margin: const EdgeInsets.only(bottom: 5),
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                decoration: BoxDecoration(color: scheme.primary.withValues(alpha: .1), border: Border(left: BorderSide(color: scheme.primary, width: 3))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text('${m['reply']['name']}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: scheme.primary)),
                  Text('${m['reply']['text']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
                ]),
              ),
            if (m['fwd'] == true)
              const Text('↪ Diteruskan', style: TextStyle(fontSize: 11.5, fontStyle: FontStyle.italic)),
            content,
            if ((m['type'] == 'image' || m['type'] == 'video') && '${m['text']}'.isNotEmpty) LinkedText('${m['text']}'),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Text('${m['edited'] == true ? 'diedit · ' : ''}${when(m['at'] as num)}', style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
              if (mine && isDm) ...[
                const SizedBox(width: 3),
                Icon(read ? Icons.done_all : Icons.done, size: 14, color: read ? scheme.primary : scheme.onSurfaceVariant),
              ],
            ]),
          ]),
        ),
      ),
    );
  }
}

class VoiceNote extends StatelessWidget {
  const VoiceNote(this.media, this.seconds, {super.key});
  final String media;
  final int seconds;

  Future<void> toggle(BuildContext context) async {
    await attempt(context, () async {
      if (_playing.value == media) {
        await _player.stop();
        _playing.value = '';
      } else {
        _playing.value = media;
        await _player.play(UrlSource(mediaUrl(media)));
      }
    });
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String>(
        valueListenable: _playing,
        builder: (context, current, _) {
          final on = current == media;
          return Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton.filled(icon: Icon(on ? Icons.stop : Icons.play_arrow), onPressed: () => toggle(context)),
            const SizedBox(width: 6),
            SizedBox(
              width: 110,
              child: on
                  ? StreamBuilder<Duration>(
                      stream: _player.onPositionChanged,
                      builder: (_, s) => LinearProgressIndicator(
                          value: seconds == 0 ? 0 : ((s.data?.inMilliseconds ?? 0) / (seconds * 1000)).clamp(0.0, 1.0)),
                    )
                  : const LinearProgressIndicator(value: 0),
            ),
            const SizedBox(width: 8),
            Text('${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}'),
          ]);
        },
      );
}

class PhotoPage extends StatelessWidget {
  const PhotoPage(this.media, {super.key});
  final String media;
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: Center(child: InteractiveViewer(child: Image.network(mediaUrl(media)))),
      );
}
