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
  void go(String p) => setState(() => page = p);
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

  Widget avatar(double r) {
    final String p = me['photo'] ?? '';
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

  Widget card(String name) => GestureDetector(
      onTap: () => trial(name),
      child: Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xfffff0a0), Color(0xffc77800), gold]),
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 12, offset: Offset(0, 6))]),
          child: ClipRRect(
              borderRadius: BorderRadius.circular(21),
              child: AspectRatio(
                  aspectRatio: 10 / 3,
                  child: Stack(fit: StackFit.expand, children: [
                    Image.asset('assets/game${games.indexOf(name)}.png', fit: BoxFit.cover),
                    Positioned(left: 18, bottom: 12, child: Text(name.toUpperCase(), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: Colors.white, shadows: [Shadow(offset: Offset(2, 3), blurRadius: 4)]))),
                    Positioned(right: 10, bottom: 8, child: Image.asset('assets/mulai.png', height: 54)),
                  ])))));

  Widget home() => Padding(
      padding: const EdgeInsets.all(14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
            width: 210,
            child: SingleChildScrollView(child: Column(children: [
              GestureDetector(
                  onTap: openSettings,
                  child: panel(Row(children: [
                    Container(padding: const EdgeInsets.all(2), decoration: const BoxDecoration(color: gold, shape: BoxShape.circle), child: avatar(24)),
                    const SizedBox(width: 10),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${me['user']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                      Text('LV ${me['level']}', style: const TextStyle(color: gold, fontWeight: FontWeight.bold)),
                    ]))
                  ]))),
              const SizedBox(height: 8),
              button('Leaderboard', Icons.emoji_events, () => go('board')),
              button(tr('Pengaturan', 'Settings'), Icons.settings, openSettings),
            ]))),
        const SizedBox(width: 18),
        Expanded(child: ListView(children: [for (final g in games) card(g)])),
      ]));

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
