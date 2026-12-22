import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

const server = 'http://node-free-sgp-5.hostkita.xyz:20842';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(MaterialApp(theme: ThemeData.dark(), debugShowCheckedModeBanner: false, home: const Game()));
}

class Game extends StatefulWidget {
  const Game({super.key});
  @override
  State<Game> createState() => G();
}

class G extends State<Game> {
  String page = 'splash';
  WebSocketChannel? ws;
  Map m = {}, room = {};
  List rooms = [], chat = [];
  bool team = false;
  final a = TextEditingController(), b = TextEditingController(), c = TextEditingController();

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 2), () {
      go('loading');
      Future.delayed(const Duration(seconds: 3), connect);
    });
  }

  void go(String p) => setState(() => page = p);
  void send(Map d) => ws?.sink.add(jsonEncode(d));
  void toast(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  void connect() async {
    try {
      ws = WebSocketChannel.connect(Uri.parse(server));
      await ws!.ready.timeout(const Duration(seconds: 10));
      ws!.stream.listen(receive, onDone: () => go('off'));
      final t = (await SharedPreferences.getInstance()).getString('token');
      t == null ? go('login') : send({'type': 'token', 'token': t});
    } catch (_) {
      go('off');
    }
  }

  void receive(dynamic raw) async {
    final d = jsonDecode(raw);
    switch (d['type']) {
      case 'auth':
        (await SharedPreferences.getInstance()).setString('token', d['token']);
        go('home');
      case 'logout':
        go('login');
      case 'rooms':
        rooms = d['list'];
        go('rooms');
      case 'room':
        if (page != 'lobby') chat = [];
        room = d;
        go('lobby');
      case 'chat':
        setState(() => chat.add('${d['from']}: ${d['text']}'));
      case 'state':
        m = d;
        go('game');
      case 'end':
        m = d;
        go('end');
      case 'err':
        toast(d['text']);
    }
  }

  Widget btn(String t, VoidCallback? f, [IconData? i]) => Padding(
      padding: const EdgeInsets.all(6),
      child: FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black, elevation: 8, padding: const EdgeInsets.all(16)),
          onPressed: f, icon: Icon(i ?? Icons.play_arrow), label: Text(t)));

  Widget field(TextEditingController x, String h, [bool hide = false]) =>
      SizedBox(width: 260, child: TextField(controller: x, obscureText: hide, decoration: InputDecoration(hintText: h, filled: true)));

  Widget col(List<Widget> w) => Center(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: w)));

  Widget half(int v) => SizedBox(
      width: 30, height: 30,
      child: GridView.count(crossAxisCount: 3, physics: const NeverScrollableScrollPhysics(), padding: const EdgeInsets.all(2), children: [
        for (var i = 0; i < 9; i++)
          if (const [[], [4], [0, 8], [0, 4, 8], [0, 2, 6, 8], [0, 2, 4, 6, 8], [0, 2, 3, 5, 6, 8]][v].contains(i))
            const Icon(Icons.circle, size: 7, color: Colors.black)
          else
            const SizedBox()
      ]));

  Widget domino(List t) => Container(
      margin: const EdgeInsets.all(2),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: const Color(0xfff7f1de), borderRadius: BorderRadius.circular(7), boxShadow: const [BoxShadow(color: Color(0xff8d8367), offset: Offset(0, 4)), BoxShadow(blurRadius: 8, offset: Offset(3, 7))]),
      child: Row(mainAxisSize: MainAxisSize.min, children: [half(t[0]), Container(width: 2, height: 28, color: Colors.black54), half(t[1])]));

  void play(int i) {
    final List chain = m['chain'], t = m['hand'][i];
    if (chain.isNotEmpty && t.contains(chain.first[0]) && t.contains(chain.last[1])) {
      showDialog(context: context, builder: (x) => SimpleDialog(title: const Text('Taruh di mana?'), children: [
        for (final s in ['L', 'R'])
          SimpleDialogOption(child: Text(s == 'L' ? 'KIRI / AWAL' : 'KANAN / AKHIR'), onPressed: () {
            Navigator.pop(x);
            send({'type': 'play', 'i': i, 'side': s});
          })
      ]));
    } else {
      send({'type': 'play', 'i': i, 'side': 'R'});
    }
  }

  bool fits(List t) {
    final List chain = m['chain'];
    if (chain.isEmpty) return t[0] == 6 && t[1] == 6;
    return t.contains(chain.first[0]) || t.contains(chain.last[1]);
  }

  Widget modes() => SegmentedButton<bool>(
      segments: const [ButtonSegment(value: false, label: Text('Solo')), ButtonSegment(value: true, label: Text('Partner'))],
      selected: {team},
      onSelectionChanged: (s) => setState(() => team = s.first));

  Widget body() {
    switch (page) {
      case 'splash':
        return const SizedBox();
      case 'loading':
        return Align(alignment: Alignment.bottomCenter, child: Padding(padding: const EdgeInsets.all(40), child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1), duration: const Duration(seconds: 3),
            builder: (_, v, __) => Column(mainAxisSize: MainAxisSize.min, children: [Text('Loading ${(v * 100).round()}%'), LinearProgressIndicator(value: v, minHeight: 12, color: Colors.amber)]))));
      case 'login':
        return col([field(a, 'Username'), field(b, 'Password (min 6)', true), btn('MASUK / DAFTAR', () => send({'type': 'login', 'user': a.text, 'pw': b.text}))]);
      case 'home':
        return col([const Text('GAPLE 3D', style: TextStyle(fontSize: 48, fontWeight: FontWeight.bold)), modes(), btn('MAIN CEPAT', () => send({'type': 'quick', 'team': team})), btn('ROOM', () => send({'type': 'list'}), Icons.meeting_room)]);
      case 'rooms':
        return Row(children: [
          Expanded(child: ListView(children: [
            for (final r in rooms)
              Card(child: ListTile(
                  title: Text('${r['name']}  •  ID ${r['id']}'),
                  subtitle: Text(r['team'] ? 'Partner' : 'Solo'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [if (r['lock']) const Icon(Icons.lock), const Icon(Icons.person), Text('${r['n']}/4')]),
                  onTap: () => send({'type': 'join', 'id': r['id'], 'pw': b.text})))
          ])),
          Expanded(child: col([
            field(c, 'Cari ID room'), field(b, 'Password (kalau ada)', true),
            btn('GABUNG', () => send({'type': 'join', 'id': c.text, 'pw': b.text}), Icons.search),
            field(a, 'Nama room baru'), modes(),
            btn('BUAT ROOM', () => send({'type': 'create', 'name': a.text, 'pw': b.text, 'team': team}), Icons.add),
            btn('REFRESH', () => send({'type': 'list'}), Icons.refresh),
            btn('KEMBALI', () => go('home'), Icons.arrow_back)
          ]))
        ]);
      case 'lobby':
        final List s = room['seats'];
        return Row(children: [
          Expanded(child: col([
            Text('${room['name']} - menunggu dimulai', style: const TextStyle(fontSize: 22)),
            for (var i = 0; i < 4; i++)
              SizedBox(width: 280, child: Card(
                  color: room['team'] ? (i.isEven ? Colors.blue[900] : Colors.red[900]) : null,
                  child: ListTile(
                      leading: const Icon(Icons.person),
                      title: Text(s[i] ?? (room['team'] ? 'Kosong - klik untuk pindah' : 'Kosong')),
                      onTap: s[i] == null && room['team'] ? () => send({'type': 'sit', 'seat': i}) : null))),
            if (room['host']) btn('MULAI', () => send({'type': 'start'})),
            btn('KELUAR', leave, Icons.logout)
          ])),
          Expanded(child: Column(children: [
            Expanded(child: ListView(reverse: true, children: [for (final x in chat.reversed) Padding(padding: const EdgeInsets.all(4), child: Text(x))])),
            Row(children: [
              Expanded(child: TextField(controller: c, decoration: const InputDecoration(hintText: 'Kirim pesan'))),
              IconButton(icon: const Icon(Icons.send), onPressed: () {
                if (c.text.isNotEmpty) send({'type': 'chat', 'text': c.text});
                c.clear();
              })
            ])
          ]))
        ]);
      case 'game':
        final List p = m['players'], hand = m['hand'], chain = m['chain'];
        final mine = m['turn'] == m['me'];
        return Column(children: [
          Wrap(spacing: 8, children: [
            for (var i = 0; i < 4; i++)
              Chip(backgroundColor: i == m['turn'] ? Colors.orange[900] : null, label: Text('${m['team'] ? (i.isEven ? '🔵 ' : '🔴 ') : ''}${p[i]['name']} (${p[i]['n']})')),
            IconButton(icon: const Icon(Icons.close), onPressed: leave)
          ]),
          Expanded(child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()..setEntry(3, 2, 0.001)..rotateX(-0.35),
              child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(width: 640, child: Wrap(alignment: WrapAlignment.center, children: [
                for (final t in chain)
                  TweenAnimationBuilder<double>(
                      key: ValueKey('${[t[0], t[1]]..sort()}'),
                      tween: Tween(begin: 2.5, end: 1), duration: const Duration(milliseconds: 450), curve: Curves.bounceOut,
                      builder: (_, v, w) => Transform.scale(scale: v, child: w),
                      child: domino(t))
              ])))))),
          Text(mine ? 'GILIRAN KAMU' : m['msg']),
          FittedBox(child: Row(children: [
            for (var i = 0; i < hand.length; i++)
              GestureDetector(onTap: mine && fits(hand[i]) ? () => play(i) : null, child: Opacity(opacity: mine && fits(hand[i]) ? 1 : 0.45, child: domino(hand[i])))
          ])),
          const SizedBox(height: 8)
        ]);
      case 'end':
        return col([
          Text(m['text'], textAlign: TextAlign.center, style: const TextStyle(fontSize: 28)),
          TweenAnimationBuilder<double>(tween: Tween(begin: 0, end: (m['point'] as num).toDouble()), duration: const Duration(seconds: 2),
              builder: (_, v, __) => Text('${m['win'] ? '+' : '-'}${v.round()} poin', style: TextStyle(fontSize: 56, color: m['win'] ? Colors.amber : Colors.redAccent))),
          btn('SELESAI', () => go('home'), Icons.home)
        ]);
      default:
        return col([const Text('Tidak tersambung ke server'), btn('COBA LAGI', () {
          go('loading');
          connect();
        }, Icons.refresh)]);
    }
  }

  void leave() {
    send({'type': 'leave'});
    go('home');
  }

  @override
  Widget build(BuildContext context) {
    final bg = page == 'splash' || page == 'loading' ? page : 'home';
    return Scaffold(
        body: Container(
            decoration: BoxDecoration(image: DecorationImage(image: AssetImage('assets/$bg.png'), fit: BoxFit.cover)),
            child: SafeArea(child: body())));
  }
}
