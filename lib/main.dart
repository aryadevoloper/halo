import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

const api = 'http://node-free-sgp-5.hostkita.xyz:20842';
const games = ['Domino Gaple', 'Uno', 'Ludo', 'Catur'];

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(MaterialApp(debugShowCheckedModeBanner: false, theme: ThemeData.dark(useMaterial3: true), home: const App()));
}

class App extends StatefulWidget {
  const App({super.key});
  @override
  State<App> createState() => S();
}

class S extends State<App> {
  String page = 'splash', token = '', lang = 'id';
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
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.black.withOpacity(0.6), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.amber.withOpacity(0.5))),
      child: child);

  Widget field(TextEditingController c, String h, [bool hide = false]) =>
      Padding(padding: const EdgeInsets.only(bottom: 8), child: TextField(controller: c, obscureText: hide, decoration: InputDecoration(labelText: h, filled: true, border: const OutlineInputBorder())));

  Widget button(String t, IconData i, VoidCallback f) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SizedBox(width: double.infinity, child: FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black), onPressed: f, icon: Icon(i), label: Text(t))));

  void trial(String name) => showDialog(
      context: context,
      builder: (c) => AlertDialog(title: Text(name), content: Text(tr('Sedang dalam masa perkembangan', 'Under development')), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))]));

  Widget card(String name) => GestureDetector(
      onTap: () => trial(name),
      child: Container(
          height: 150,
          margin: const EdgeInsets.only(bottom: 14),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(blurRadius: 10, offset: Offset(0, 6))]),
          child: Stack(fit: StackFit.expand, children: [
            Image.asset('assets/game${games.indexOf(name)}.png', fit: BoxFit.cover),
            Positioned(left: 16, bottom: 12, child: Text(name, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, shadows: [Shadow(blurRadius: 8)]))),
            Positioned(right: 12, bottom: 10, child: Image.asset('assets/mulai.png', height: 48)),
          ])));

  Widget home() => Padding(
      padding: const EdgeInsets.all(12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        panel(
            SingleChildScrollView(child: Column(children: [
              Row(children: [
                avatar(28),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${me['user']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  Text('LV ${me['level']}', style: const TextStyle(color: Colors.amber)),
                ]))
              ]),
              const SizedBox(height: 8),
              button('Shop', Icons.storefront, () => trial('Shop')),
              button('Leaderboard', Icons.emoji_events, () => trial('Leaderboard')),
              button(tr('Pengaturan', 'Settings'), Icons.settings, () {
                user.text = me['user'];
                pw.clear();
                go('settings');
              }),
            ])),
            220),
        const SizedBox(width: 14),
        Expanded(child: ListView(children: [for (final g in games) card(g)])),
      ]));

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
                padding: const EdgeInsets.all(36),
                child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(seconds: 3),
                    builder: (_, v, __) => Column(mainAxisSize: MainAxisSize.min, children: [
                          Image.asset('assets/logo.png', height: 180),
                          const SizedBox(height: 16),
                          Text('Loading ${(v * 100).round()}%'),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(value: v, minHeight: 12, color: Colors.amber, borderRadius: BorderRadius.circular(8)),
                        ]))));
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
