import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'main.dart';
import 'ui.dart';

typedef Api = Future<Map?> Function(String path, Map data);
typedef Tr = String Function(String id, String en);

/// Pesan tempel siap pakai
List<String> presets(Tr tr) => [
      tr('Halo', 'Hello'),
      tr('Semangat', 'Good luck'),
      tr('Mantap', 'Nice one'),
      tr('Ayo cepetan', 'Hurry up'),
      tr('Aduh', 'Oops'),
      tr('GG', 'GG'),
      tr('Main lagi yuk', 'Play again?'),
      tr('Gas', "Let's go"),
    ];

/// Daftar pesan + pesan tempel + kotak ketik. [send] mengembalikan teks error atau null.
class ChatBox extends StatefulWidget {
  final List messages;
  final String myId;
  final Future<String?> Function(String) send;
  final Tr tr;
  const ChatBox({super.key, required this.messages, required this.myId, required this.send, required this.tr});
  @override
  State<ChatBox> createState() => _ChatBoxState();
}

class _ChatBoxState extends State<ChatBox> {
  final input0 = TextEditingController();
  String? error;
  bool sending = false;

  @override
  void dispose() {
    input0.dispose();
    super.dispose();
  }

  Future<void> submit(String text, {bool typed = false}) async {
    if (sending || text.trim().isEmpty) return;
    sending = true;
    final e = await widget.send(text.trim());
    sending = false;
    if (!mounted) return;
    if (e == null && typed) input0.clear();
    setState(() => error = e);
  }

  Widget bubble(Map m) {
    if (m['id'] == '') {
      return Center(child: Text('${m['text']}', style: const TextStyle(fontSize: 11, color: muted)));
    }
    final self = m['id'] == widget.myId;
    return Align(
        alignment: self ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
            margin: const EdgeInsets.symmetric(vertical: 2),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            constraints: const BoxConstraints(maxWidth: 240),
            decoration: BoxDecoration(color: self ? accent : soft, borderRadius: BorderRadius.circular(12), border: Border.all(color: self ? accent : line)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (!self) Text('${m['user']}', style: TextStyle(color: accent, fontSize: 10, fontWeight: FontWeight.w800)),
              Text('${m['text']}', style: TextStyle(fontSize: 13, color: self ? Colors.white : ink)),
            ])));
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        final list = widget.messages.reversed.toList();
        return Column(children: [
          Expanded(
              child: list.isEmpty
                  ? Center(child: Text(widget.tr('Belum ada pesan', 'No messages yet'), style: const TextStyle(color: muted, fontSize: 12)))
                  : ListView.builder(reverse: true, padding: EdgeInsets.zero, itemCount: list.length, itemBuilder: (_, i) => bubble(list[i]))),
          if (box.maxHeight > 190)
            SizedBox(
                height: 32,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (final p in presets(widget.tr))
                    GestureDetector(
                        onTap: () => submit(p),
                        child: Container(
                            margin: const EdgeInsets.only(right: 5, bottom: 2),
                            padding: const EdgeInsets.symmetric(horizontal: 11),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: line)),
                            child: Text(p, style: const TextStyle(fontSize: 11, color: ink, fontWeight: FontWeight.w600)))),
                ])),
          const SizedBox(height: 6),
          if (error != null) Text(error!, style: const TextStyle(color: danger, fontSize: 11)),
          Row(children: [
            Expanded(
                child: TextField(
                    controller: input0,
                    maxLength: 150,
                    onSubmitted: (t) => submit(t, typed: true),
                    style: const TextStyle(fontSize: 13, color: ink),
                    decoration: input(widget.tr('Tulis pesan', 'Type a message'), Icons.chat_bubble_outline))),
            const SizedBox(width: 6),
            Btn(widget.tr('Kirim', 'Send'), kind: Kind.main, onTap: () => submit(input0.text, typed: true)),
          ]),
        ]);
      });
}

/// Panel chat setengah layar dari kiri. Ketuk di luar panel untuk menutup.
Future<void> openSocialChat(BuildContext context, {required Api api, required Map me, required List friends, required List unread, required Tr tr}) {
  return showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'chat',
      barrierColor: const Color(0x8a101425),
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (_, __, ___) => SocialChat(api: api, me: me, friends: friends, unread: unread, tr: tr),
      transitionBuilder: (_, a, __, child) => SlideTransition(position: Tween(begin: const Offset(-1, 0), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)), child: child));
}

class SocialChat extends StatefulWidget {
  final Api api;
  final Map me;
  final List friends, unread;
  final Tr tr;
  const SocialChat({super.key, required this.api, required this.me, required this.friends, required this.unread, required this.tr});
  @override
  State<SocialChat> createState() => _SocialChatState();
}

class _SocialChatState extends State<SocialChat> {
  int tab = 0;
  Map? friend;
  List messages = [];
  List unread = [];
  Timer? timer;
  bool loading = false;

  String? get to => tab == 0 ? null : friend?['id'];

  @override
  void initState() {
    super.initState();
    unread = List.of(widget.unread);
    load();
    timer = Timer.periodic(const Duration(seconds: 2), (_) => load());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    if (loading) return;
    loading = true;
    final target = to;
    if (tab == 1) {
      final u = await widget.api('/chat/unread', {});
      if (mounted && u?['ids'] != null) setState(() => unread = u!['ids']);
    }
    if (tab == 0 || target != null) {
      final r = await widget.api('/chat', {'to': target});
      if (mounted && target == to && r?['list'] != null) setState(() => messages = r!['list']);
    }
    loading = false;
  }

  Future<String?> send(String text) async {
    final target = to;
    final r = await widget.api('/chat', {'to': target, 'text': text});
    if (r == null) return widget.tr('Server tidak tersambung', 'Cannot reach server');
    if (r['error'] != null) return r['error'];
    if (mounted && target == to) setState(() => messages = r['list']);
    return null;
  }

  void switchTo(int t, [Map? f]) {
    setState(() {
      tab = t;
      friend = f;
      messages = [];
      if (f != null) unread.remove(f['id']);
    });
    load();
  }

  Widget tabButton(int i, String t, IconData icon) => Expanded(
      child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Btn(t, icon: icon, kind: tab == i ? Kind.main : Kind.plain, onTap: () => switchTo(i))));

  Widget friendList() {
    if (widget.friends.isEmpty) {
      return Center(child: Text(widget.tr('Belum ada teman', 'No friends yet'), style: const TextStyle(color: muted)));
    }
    return ListView(children: [
      for (final Map f in widget.friends)
        ListTile(
            dense: true,
            leading: CircleAvatar(
                backgroundColor: soft,
                backgroundImage: '${f['photo'] ?? ''}'.isEmpty ? null : MemoryImage(base64Decode(f['photo'])),
                child: '${f['photo'] ?? ''}'.isEmpty ? const Icon(Icons.person, color: muted) : null),
            title: Text('${f['user']}', style: const TextStyle(color: ink, fontWeight: FontWeight.w700)),
            subtitle: Text('LV ${f['level']}', style: const TextStyle(color: muted)),
            trailing: unread.contains(f['id']) ? const Icon(Icons.circle, size: 12, color: danger) : const Icon(Icons.chevron_right, color: muted),
            onTap: () => switchTo(1, f)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final half = size.width / 2;
    return Align(
        alignment: Alignment.centerLeft,
        child: Material(
            color: Colors.white,
            borderRadius: const BorderRadius.horizontal(right: Radius.circular(20)),
            child: Container(
                width: half < 320 ? 320 : half,
                height: double.infinity,
                padding: EdgeInsets.fromLTRB(10, 10, 10, 8 + MediaQuery.of(context).viewInsets.bottom),
                child: Column(children: [
                  Row(children: [tabButton(0, 'Global', Icons.public), tabButton(1, widget.tr('Teman', 'Friends'), Icons.group_outlined)]),
                  if (tab == 1 && friend != null)
                    Row(children: [
                      IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.arrow_back, color: ink), onPressed: () => switchTo(1)),
                      Text('${friend!['user']}', style: const TextStyle(fontWeight: FontWeight.w800, color: ink)),
                    ]),
                  const SizedBox(height: 6),
                  Expanded(
                      child: tab == 1 && friend == null
                          ? friendList()
                          : ChatBox(key: ValueKey(to ?? 'global'), messages: messages, myId: '${widget.me['id']}', send: send, tr: widget.tr)),
                ]))));
  }
}
