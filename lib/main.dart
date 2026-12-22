import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

const gold = Color(0xffffc928);
const ungu = Color(0xff1e0b36);
const api = 'http://node-free-sgp-5.hostkita.xyz:20842';
const games = ['Domino Gaple', 'Uno', 'Ludo', 'Catur'];

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff8a2be2), brightness: Brightness.dark)), home: const App()));
}

class App extends StatefulWidget {
  const App({super.key});
  @override
  State<App> createState() => S();
}

class S extends State<App> {
  String board = 'Domino Gaple', page = 'splash', token = '', lang = 'id';
  Map me = {};
  bool register = true, busy = false;
  final user = TextEditingController(), pw = TextEditingController(), old = TextEditingController(), pw2 = TextEditingController();
  late SharedPreferences prefs;

  String tr(String id, String en) => lang == 'id' ? id : en;
  void go(String p) {
    setState(() {
      page = p;
      side = false;
    });
    if (p == 'home') social('list');
  }

  bool side = false;
  Map net = {'friends': [], 'requests': [], 'results': []};
  final search = TextEditingController();

  Future<void> social(String action, [String? id]) async {
    final d = await call('/social', {'action': action, 'id': id, 'q': search.text});
    if (d != null && mounted) setState(() => net = d);
  }
  void toast(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  @override
  void initState() {
    super.initState();
    start();
  }

  Future<void> start() async {
    prefs = await SharedPreferences.getInstance();
    token = prefs.getString('token') ?? '';
    lang = prefs.getString('lang') ?? 'id';
    await Future.delayed(const Duration(seconds: 5));
    load();
  }

  Future<void> load() async {
    go('loading');
    final wait = Future.delayed(const Duration(seconds: 3));
    final r = await call(token.isEmpty ? '/' : '/me');
    await wait;
    if (r == null) return go(page == 'welcome' ? 'welcome' : 'off');
    if (token.isNotEmpty) me = r;
    go(token.isEmpty ? 'welcome' : 'home');
  }

  Future<Map?> call(String path, [Map? data]) async {
    try {
      final h = {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'};
      final u = Uri.parse('$api$path');
      final res = await (data == null ? http.get(u, headers: h) : http.post(u, headers: h, body: jsonEncode(data))).timeout(const Duration(seconds: 12));
      final Map body = jsonDecode(res.body);
      if (res.statusCode == 200) return body;
      if (res.statusCode == 401) {
        token = '';
        await prefs.remove('token');
        go('welcome');
      }
      toast(body['error']);
    } catch (_) {
      toast(tr('Server tidak tersambung', 'Cannot reach server'));
    }
    return null;
  }

  Future<void> auth() async {
    if (busy) return;
    if (register && pw.text != pw2.text) return toast(tr('Password tidak sama', 'Passwords do not match'));
    setState(() => busy = true);
    final r = await call(register ? '/register' : '/login', {'user': user.text, 'pw': pw.text});
    busy = false;
    if (r == null) return setState(() {});
    token = r['token'];
    me = r;
    await prefs.setString('token', token);
    pw.clear();
    pw2.clear();
    go('home');
  }

  Future<void> profile(Map data) async {
    final r = await call('/profile', data);
    if (r == null) return;
    me = r;
    pw.clear();
    old.clear();
    toast(tr('Tersimpan', 'Saved'));
    setState(() {});
  }

  Future<void> photo() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 256, maxHeight: 256, imageQuality: 70);
    if (f != null) await profile({'photo': base64Encode(await f.readAsBytes())});
  }

  void form(bool isRegister) {
    register = isRegister;
    user.clear();
    pw.clear();
    pw2.clear();
    go('auth');
  }

  Widget avatar(double r, [Map? who]) {
    final String p = (who ?? me)['photo'] ?? '';
    return CircleAvatar(radius: r, backgroundColor: Colors.blueGrey, backgroundImage: p.isEmpty ? null : MemoryImage(base64Decode(p)), child: p.isEmpty ? Icon(Icons.person, size: r) : null);
  }

  Widget panel(Widget child, [double? width]) => Container(
      width: width,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [const Color(0xff43146f).withOpacity(0.94), ungu.withOpacity(0.96)]),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: gold, width: 2),
          boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 18, offset: Offset(0, 8))]),
      child: child);

  Widget field(TextEditingController c, String h, [bool hide = false]) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
          controller: c,
          obscureText: hide,
          decoration: InputDecoration(
              hintText: h,
              prefixIcon: Icon(hide ? Icons.lock : Icons.person, color: gold),
              filled: true,
              fillColor: Colors.black45,
              isDense: true,
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: Colors.white24)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: gold, width: 2)))));

  Widget button(String t, IconData i, VoidCallback f) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: GestureDetector(
          onTap: f,
          child: Container(
              height: 46,
              decoration: BoxDecoration(
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xffffe56b), Color(0xffff9d00)]),
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: const [BoxShadow(color: Color(0xff8a4b00), offset: Offset(0, 4))]),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(i, color: ungu),
                const SizedBox(width: 8),
                Text(t, style: const TextStyle(color: ungu, fontWeight: FontWeight.w900, fontSize: 16)),
              ]))));

  void trial(String name) => showDialog(
      context: context,
      builder: (c) => AlertDialog(title: Text(name), content: Text(tr('Sedang dalam masa perkembangan', 'Under development')), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))]));

  Widget card(String name) => Expanded(
      child: GestureDetector(
          onTap: () => mode(name),
          child: Container(
              margin: const EdgeInsets.all(5),
              clipBehavior: Clip.antiAlias,
              foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: gold, width: 2)),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 10, offset: Offset(0, 5))]),
              child: Stack(fit: StackFit.expand, children: [
                Image.asset('assets/game${games.indexOf(name)}.png', fit: BoxFit.cover),
                const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.center, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black87]))),
                Positioned(left: 12, bottom: 10, child: Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
                Positioned(right: 6, bottom: 4, child: Image.asset('assets/mulai.png', height: 34)),
              ]))));

  void mode(String name) => showDialog(
      context: context,
      builder: (c) => Center(
          child: Material(
              color: Colors.transparent,
              child: panel(
                  Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(name.toUpperCase(), style: const TextStyle(color: gold, fontSize: 22, fontWeight: FontWeight.w900)),
                    for (final m in ['Main Cepat', 'Room'])
                      button(m, m == 'Room' ? Icons.meeting_room : Icons.flash_on, () {
                        Navigator.pop(c);
                        trial('$name - $m');
                      }),
                    TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('Tutup', 'Close'))),
                  ]),
                  300))));

  Widget round(IconData i, VoidCallback f, [int badge = 0]) => Padding(
      padding: const EdgeInsets.only(left: 10),
      child: Badge(
          isLabelVisible: badge > 0,
          label: Text('$badge'),
          child: IconButton.filled(
              style: IconButton.styleFrom(backgroundColor: ungu.withOpacity(0.9), foregroundColor: gold, side: const BorderSide(color: gold)),
              onPressed: f,
              icon: Icon(i))));

  Widget person(Map u, List<Widget> actions) => ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: avatar(18, u),
      title: Text(u['user'], overflow: TextOverflow.ellipsis),
      subtitle: Text('LV ${u['level']}'),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: actions),
      onTap: () => detail(u));

  void detail(Map u) {
    final bool friend = (net['friends'] as List).any((f) => f['id'] == u['id']);
    showDialog(
        context: context,
        builder: (c) => AlertDialog(
                backgroundColor: ungu,
                content: SizedBox(
                    width: 320,
                    child: SingleChildScrollView(
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                      avatar(34, u),
                      Text(u['user'], style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                      Text('${tr('Main bareng', 'Played together')}: ${u['together']}', style: const TextStyle(color: gold)),
                      for (final g in games)
                        Builder(builder: (_) {
                          final Map t = u['stats'][g] ?? {};
                          final int n = t['played'] ?? 0, w = t['win'] ?? 0;
                          return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(g), Text('$n game  •  WR ${n == 0 ? 0 : (w * 100 / n).round()}%')]);
                        }),
                    ]))),
                actions: [
                  if (friend)
                    TextButton(
                        onPressed: () {
                          Navigator.pop(c);
                          social('remove', u['id']);
                        },
                        child: Text(tr('Hapus teman', 'Remove friend'), style: const TextStyle(color: Colors.redAccent))),
                  TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('Tutup', 'Close'))),
                ]));
  }

  Widget head(String t) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(t, style: const TextStyle(color: gold, fontWeight: FontWeight.w900)));

  Widget friendMenu() => panel(
      Column(children: [
        Row(children: [
          Expanded(child: field(search, tr('Cari teman', 'Find friends'))),
          IconButton(icon: const Icon(Icons.search, color: gold), onPressed: () => social('list')),
          IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => side = false)),
        ]),
        Expanded(
            child: ListView(children: [
          if (net['requests'].isNotEmpty) head(tr('Permintaan', 'Requests')),
          for (final u in net['requests'])
            person(u, [
              IconButton(icon: const Icon(Icons.check, color: Colors.greenAccent), onPressed: () => social('add', u['id'])),
              IconButton(icon: const Icon(Icons.close, color: Colors.redAccent), onPressed: () => social('remove', u['id'])),
            ]),
          head(tr('Rekomendasi', 'Suggestions')),
          for (final u in net['results'])
            person(u, [IconButton(icon: Icon(u['sent'] ? Icons.check : Icons.person_add, color: gold), onPressed: u['sent'] ? null : () => social('add', u['id']))]),
        ])),
      ]),
      340);

  Widget home() => Stack(children: [
        Padding(
            padding: const EdgeInsets.all(10),
            child: Column(children: [
              Row(children: [
                GestureDetector(
                    onTap: openSettings,
                    child: Container(
                        width: 200,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(color: ungu.withOpacity(0.9), borderRadius: BorderRadius.circular(40), border: Border.all(color: gold)),
                        child: Row(children: [
                          avatar(22),
                          const SizedBox(width: 8),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${me['user']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900)),
                            Text('LV ${me['level']}', style: const TextStyle(color: gold, fontSize: 12)),
                          ])),
                        ]))),
                const Spacer(),
                round(Icons.person_add, () {
                  setState(() => side = true);
                  social('list');
                }, (net['requests'] as List).length),
                round(Icons.emoji_events, () => go('board')),
                round(Icons.settings, openSettings),
              ]),
              const SizedBox(height: 8),
              Expanded(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(
                    width: 200,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: ungu.withOpacity(0.8), borderRadius: BorderRadius.circular(20)),
                    child: Column(children: [
                      head(tr('TEMAN', 'FRIENDS')),
                      Expanded(
                          child: net['friends'].isEmpty
                              ? Center(child: Text(tr('Belum ada teman', 'No friends yet'), style: const TextStyle(color: Colors.white54)))
                              : ListView(children: [for (final u in net['friends']) person(u, [])])),
                    ])),
                const SizedBox(width: 8),
                Expanded(
                    child: Column(children: [
                  Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [card(games[0]), card(games[1])])),
                  Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [card(games[2]), card(games[3])])),
                ])),
              ])),
            ])),
        if (side) Positioned(top: 6, bottom: 6, right: 6, child: friendMenu()),
      ]);

  void openSettings() {
    user.text = me['user'];
    pw.clear();
    old.clear();
    go('settings');
  }

  Widget leaderboard() => Padding(
      padding: const EdgeInsets.all(14),
      child: panel(Column(children: [
        Row(children: [
          IconButton(icon: const Icon(Icons.arrow_back, color: gold), onPressed: () => go('home')),
          const Text('LEADERBOARD', style: TextStyle(color: gold, fontSize: 22, fontWeight: FontWeight.w900)),
        ]),
        SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final g in games)
                Padding(padding: const EdgeInsets.all(4), child: ChoiceChip(label: Text(g), selected: board == g, onSelected: (_) => setState(() => board = g)))
            ])),
        Expanded(child: Center(child: Text(tr('Belum ada data $board', 'No $board data yet'), style: const TextStyle(color: Colors.white60)))),
      ])));

  Widget settings() => Center(
      child: panel(
          SingleChildScrollView(child: Column(children: [
            avatar(36),
            TextButton(onPressed: photo, child: Text(tr('Ubah foto', 'Change photo'))),
            field(user, 'Username'),
            field(old, tr('Password lama', 'Old password'), true),
            field(pw, tr('Password baru (opsional)', 'New password (optional)'), true),
            button(tr('Simpan', 'Save'), Icons.save, () => profile({'user': user.text, 'oldPw': old.text, 'pw': pw.text})),
            const SizedBox(height: 8),
            SegmentedButton<String>(
                segments: const [ButtonSegment(value: 'id', label: Text('Indonesia')), ButtonSegment(value: 'en', label: Text('English'))],
                selected: {lang},
                onSelectionChanged: (v) {
                  setState(() => lang = v.first);
                  prefs.setString('lang', lang);
                }),
            button(tr('Keluar akun', 'Log out'), Icons.logout, () async {
              await call('/logout', {});
              token = '';
              await prefs.remove('token');
              user.clear();
              go('welcome');
            }),
            button(tr('Kembali', 'Back'), Icons.arrow_back, () => go('home')),
          ])),
          380));

  Widget body() {
    switch (page) {
      case 'splash':
        return const SizedBox.expand();
      case 'welcome':
        return Center(
            child: SingleChildScrollView(
                child: panel(
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      Image.asset('assets/logo.png', height: 110),
                      const Text('PlayZone', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900)),
                      button(tr('MASUK', 'LOG IN'), Icons.login, () => form(false)),
                      button(tr('DAFTAR', 'SIGN UP'), Icons.person_add, () => form(true)),
                    ]),
                    320)));
      case 'loading':
        return Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
                padding: const EdgeInsets.fromLTRB(90, 0, 90, 14),
                child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(seconds: 3),
                    builder: (_, v, __) => Column(mainAxisSize: MainAxisSize.min, children: [
                          Text('- ${(v * 100).round()}% -', style: const TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.w900, shadows: [Shadow(blurRadius: 6)])),
                          const SizedBox(height: 4),
                          Container(
                              height: 18,
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(color: ungu, borderRadius: BorderRadius.circular(20), border: Border.all(color: gold, width: 2)),
                              child: LinearProgressIndicator(value: v, minHeight: 8, color: gold, backgroundColor: Colors.transparent, borderRadius: BorderRadius.circular(20))),
                        ]))));
      case 'board':
        return leaderboard();
      case 'auth':
        return Center(
            child: SingleChildScrollView(
                child: panel(
                    Column(children: [
                      Image.asset('assets/logo.png', height: 64),
                      const SizedBox(height: 8),
                      field(user, 'Username'),
                      field(pw, 'Password', true),
                      if (register) field(pw2, tr('Ulangi password', 'Repeat password'), true),
                      button(register ? tr('DAFTAR', 'SIGN UP') : tr('MASUK', 'LOG IN'), Icons.login, auth),
                      TextButton(onPressed: () => go('welcome'), child: Text(tr('Kembali', 'Back'))),
                    ]),
                    340)));
      case 'home':
        return home();
      case 'settings':
        return settings();
      default:
        return Center(child: panel(button(tr('Coba lagi', 'Retry'), Icons.refresh, load), 260));
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = page == 'loading' ? page : 'home';
    if (page == 'splash') {
      return Scaffold(backgroundColor: Colors.black, body: SizedBox.expand(child: Image.asset('assets/splash.png', fit: BoxFit.contain)));
    }
    return Scaffold(
        body: Container(
            decoration: BoxDecoration(image: DecorationImage(image: AssetImage('assets/$bg.png'), fit: BoxFit.cover)),
            child: SafeArea(child: AnimatedSwitcher(duration: const Duration(milliseconds: 400), child: KeyedSubtree(key: ValueKey(page), child: body())))));
  }
}
