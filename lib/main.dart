import 'dart:async';
import 'dart:convert';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'chat.dart';
import 'emoji.dart';
import 'game.dart';
import 'ui.dart';

class Tema {
  final String id, en;
  final Color accent, dark, top;
  const Tema(this.id, this.en, this.accent, this.dark, this.top);
}

const themes = [
  Tema('Ungu', 'Purple', Color(0xffffc928), Color(0xff1e0b36), Color(0xff43146f)),
  Tema('Biru', 'Blue', Color(0xff5fd4ff), Color(0xff08182f), Color(0xff123d70)),
  Tema('Merah', 'Red', Color(0xffffc14d), Color(0xff2c070e), Color(0xff701528)),
  Tema('Hijau', 'Green', Color(0xffffd84d), Color(0xff051f17), Color(0xff0f5a42)),
];
final theme = ValueNotifier<int>(0);
Color get gold => themes[theme.value].accent;
Color get ungu => themes[theme.value].dark;
const api = 'https://aryagame.my.id';
const games = ['Domino Gaple', 'Uno', 'Ludo', 'Catur'];
const menuPages = ['welcome', 'auth', 'home', 'settings', 'profile', 'board', 'chess'];

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  // supaya suara klik tidak menghentikan musik
  AudioPlayer.global.setAudioContext(AudioContext(android: const AudioContextAndroid(audioFocus: AndroidAudioFocus.none)));
  runApp(ValueListenableBuilder<int>(
      valueListenable: theme,
      builder: (_, i, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: themes[i].top, brightness: Brightness.dark)),
          home: const App())));
}

class App extends StatefulWidget {
  const App({super.key});
  @override
  State<App> createState() => S();
}

class S extends State<App> with WidgetsBindingObserver {
  String board = 'Domino Gaple', page = 'splash', token = '', lang = 'id';
  Map me = {};
  bool register = true, busy = false;
  final user = TextEditingController(), pw = TextEditingController(), old = TextEditingController(), pw2 = TextEditingController();
  late SharedPreferences prefs;
  final music = AudioPlayer(), click = AudioPlayer();
  double volMusic = 0.6, volClick = 0.8;
  bool active = true;
  List top = [];
  bool quickPlay = true;
  String gameName = 'Catur';
  List unread = [];
  Timer? unreadTimer;
  Map? mine;
  bool boardBusy = false;

  Future<void> syncMusic() async {
    try {
      if (active && volMusic > 0 && menuPages.contains(page)) {
        if (music.state == PlayerState.paused) {
          await music.resume();
        } else if (music.state != PlayerState.playing) {
          await music.setReleaseMode(ReleaseMode.loop);
          await music.play(AssetSource('musik.mp3'), volume: volMusic);
        }
      } else if (music.state == PlayerState.playing) {
        await music.pause();
      }
    } catch (_) {}
  }

  Future<void> sfx() async {
    if (volClick <= 0) return;
    try {
      await click.stop();
      await click.play(AssetSource('klik.mp3'), volume: volClick);
    } catch (_) {}
  }

  VoidCallback tap(VoidCallback f) => () {
        sfx();
        f();
      };

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    active = state == AppLifecycleState.resumed;
    syncMusic();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unreadTimer?.cancel();
    music.dispose();
    click.dispose();
    super.dispose();
  }

  String tr(String id, String en) => lang == 'id' ? id : en;
  void go(String p) {
    setState(() {
      page = p;
      side = false;
    });
    syncMusic();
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
    WidgetsBinding.instance.addObserver(this);
    unreadTimer = Timer.periodic(const Duration(seconds: 5), (_) => checkUnread());
    start();
  }

  Future<void> checkUnread() async {
    if (page != 'home' || !active) return;
    final r = await ask('/chat/unread', {});
    if (r?['ids'] != null && mounted && '${r!['ids']}' != '$unread') setState(() => unread = r['ids']);
  }

  /// Seperti call(), tapi tanpa toast (dipakai untuk chat dan game yang dicek terus-menerus).
  Future<Map?> ask(String path, Map data) async {
    try {
      final res = await http
          .post(Uri.parse('$api$path'), headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'}, body: jsonEncode(data))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 401 && token.isNotEmpty) {
        token = '';
        await prefs.remove('token');
        if (mounted) {
          Navigator.of(context).popUntil((r) => r.isFirst);
          go('welcome');
        }
        return null;
      }
      return jsonDecode(res.body);
    } catch (_) {
      return null;
    }
  }

  void openChat() {
    openSocialChat(context, api: ask, me: me, friends: net['friends'], unread: unread, tr: tr).then((_) => checkUnread());
    social('list');
  }

  Future<void> start() async {
    clickSound = sfx;
    prefs = await SharedPreferences.getInstance();
    token = prefs.getString('token') ?? '';
    lang = prefs.getString('lang') ?? 'id';
    volMusic = prefs.getDouble('music') ?? 0.6;
    volClick = prefs.getDouble('click') ?? 0.8;
    theme.value = (prefs.getInt('theme') ?? 0).clamp(0, themes.length - 1).toInt();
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
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [themes[theme.value].top.withOpacity(0.94), ungu.withOpacity(0.96)]),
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
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide(color: gold, width: 2)))));

  Widget button(String t, IconData i, VoidCallback f) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: GestureDetector(
          onTap: tap(f),
          child: Container(
              height: 46,
              decoration: BoxDecoration(
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xffffe56b), Color(0xffff9d00)]),
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: const [BoxShadow(color: Color(0xff8a4b00), offset: Offset(0, 4))]),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(i, color: const Color(0xff1e0b36)),
                const SizedBox(width: 8),
                Text(t, style: const TextStyle(color: Color(0xff1e0b36), fontWeight: FontWeight.w900, fontSize: 16)),
              ]))));

  void trial(String name) => popup(context,
      emoji: 'hourglass',
      title: name,
      width: 340,
      builder: (c) => Column(children: [
            Text(tr('Sedang dalam masa perkembangan', 'Under development'), style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 12),
            GameButton('OK', onTap: () => Navigator.pop(c)),
          ]));

  Widget card(String name) {
    final ready = name == 'Catur' || name == 'Ludo';
    return GestureDetector(
        onTap: tap(() => ready ? mode(name) : trial(name)),
        child: Container(
            clipBehavior: Clip.antiAlias,
            foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: ready ? gold : Colors.white38, width: 2.5)),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), boxShadow: [BoxShadow(color: ready ? gold.withOpacity(0.45) : Colors.black87, blurRadius: 14, offset: const Offset(0, 5))]),
            child: Stack(fit: StackFit.expand, children: [
              Image.asset('assets/game${games.indexOf(name)}.png', fit: BoxFit.cover),
              const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.center, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black87]))),
              Positioned(left: 12, bottom: 8, child: Text(name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(blurRadius: 6)]))),
              Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: ready ? const Color(0xff1fae52) : Colors.black54, borderRadius: BorderRadius.circular(20)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Emo(ready ? 'gamepad' : 'hourglass', 14),
                        const SizedBox(width: 4),
                        Text(ready ? tr('MAIN', 'PLAY') : tr('SEGERA', 'SOON'), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white)),
                      ]))),
            ])));
  }

  Widget grid() => LayoutBuilder(builder: (_, box) {
        final a = (box.maxWidth - 10) / 2, b = box.maxHeight - 10;
        final w = a < b ? a : b;
        Widget row(int i) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              SizedBox(width: w, height: w / 2, child: card(games[i])),
              const SizedBox(width: 10),
              SizedBox(width: w, height: w / 2, child: card(games[i + 1])),
            ]);
        return Column(mainAxisAlignment: MainAxisAlignment.center, children: [row(0), const SizedBox(height: 10), row(2)]);
      });

  void mode(String name) => popup(context,
      emoji: name == 'Ludo' ? 'die' : 'pawn',
      title: name.toUpperCase(),
      width: 440,
      builder: (c) {
        Widget tile(String emo, String title, String sub, List<Color> colors, bool quick) => Expanded(
            child: GestureDetector(
                onTap: tap(() {
                  Navigator.pop(c);
                  gameName = name;
                  quickPlay = quick;
                  go('chess');
                }),
                child: Container(
                    margin: const EdgeInsets.all(5),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: Colors.white54, width: 2),
                        boxShadow: const [BoxShadow(color: Colors.black54, offset: Offset(0, 5), blurRadius: 6)]),
                    child: Column(children: [
                      Emo(emo, 64),
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Colors.white)),
                      Text(sub, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Colors.white70)),
                    ]))));
        return Row(children: [
          tile('bolt', tr('Main Cepat', 'Quick Play'), tr('Cari lawan 15 detik', 'Find players in 15s'), const [Color(0xffffa62b), Color(0xffc2410c)], true),
          tile('door', 'Room', tr('Main bareng teman', 'Play with friends'), const [Color(0xff4aa8ff), Color(0xff1d4ed8)], false),
        ]);
      });

  Widget person(Map u, List<Widget> actions) => ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: avatar(18, u),
      title: Text(u['user'], overflow: TextOverflow.ellipsis),
      subtitle: Text('LV ${u['level']}'),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: actions),
      onTap: tap(() => detail(u)));

  Widget ring(double r, Map? who) => Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [gold, Colors.white, gold]), boxShadow: [BoxShadow(color: gold.withOpacity(0.5), blurRadius: 14)]),
      child: avatar(r, who));

  Widget chip(IconData i, String t) => Container(
      margin: const EdgeInsets.only(top: 5),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(20), border: Border.all(color: gold.withOpacity(0.5))),
      child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: 14, color: gold), const SizedBox(width: 5), Text(t, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700))]));

  Widget stat(Map u, int i) {
    final Map t = (u['stats'] ?? {})[games[i]] ?? {};
    final int n = t['played'] ?? 0, w = t['win'] ?? 0;
    return Expanded(
        child: Container(
            margin: const EdgeInsets.all(4),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white12)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(const [Icons.view_agenda, Icons.style, Icons.casino, Icons.grid_on][i], size: 16, color: gold),
                const SizedBox(width: 6),
                Expanded(child: Text(games[i], overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13))),
              ]),
              const SizedBox(height: 6),
              Text('${n == 0 ? 0 : (w * 100 / n).round()}%', style: TextStyle(color: gold, fontSize: 22, fontWeight: FontWeight.w900)),
              LinearProgressIndicator(value: n == 0 ? 0 : w / n, minHeight: 5, color: gold, backgroundColor: Colors.white12, borderRadius: BorderRadius.circular(5)),
              const SizedBox(height: 4),
              Text('$w ${tr('menang', 'wins')} / $n game', style: const TextStyle(fontSize: 11, color: Colors.white60)),
            ])));
  }

  void detail(Map u) {
    final bool self = u['user'] == me['user'];
    final bool friend = (net['friends'] as List).any((f) => f['id'] == u['id']);
    final bool incoming = (net['requests'] as List).any((f) => f['id'] == u['id']);
    final bool sent = u['sent'] == true;
    showDialog(
        context: context,
        builder: (c) {
          void act(String a) {
            Navigator.pop(c);
            social(a, u['id']).then((_) {
              if (page == 'board') openBoard(board);
            });
          }

          return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.all(12),
              child: panel(
                  SingleChildScrollView(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(
                        width: 170,
                        child: Column(children: [
                          ring(38, u),
                          const SizedBox(height: 6),
                          Text('${u['user']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                          chip(Icons.star, 'LEVEL ${u['level']}'),
                          if (!self) chip(Icons.groups, '${tr('Main bareng', 'Played together')}: ${u['together'] ?? 0}'),
                          if (!self && friend)
                            TextButton.icon(onPressed: tap(() => act('remove')), icon: const Icon(Icons.person_remove, color: Colors.redAccent), label: Text(tr('Hapus teman', 'Remove friend'), style: const TextStyle(color: Colors.redAccent)))
                          else if (!self && incoming)
                            button(tr('Terima', 'Accept'), Icons.check, () => act('add'))
                          else if (!self && sent)
                            chip(Icons.schedule, tr('Menunggu', 'Pending'))
                          else if (!self)
                            button(tr('Tambah', 'Add'), Icons.person_add, () => act('add')),
                        ])),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Column(children: [
                      Row(children: [stat(u, 0), stat(u, 1)]),
                      Row(children: [stat(u, 2), stat(u, 3)]),
                      Align(alignment: Alignment.centerRight, child: TextButton(onPressed: tap(() => Navigator.pop(c)), child: Text(tr('Tutup', 'Close')))),
                    ])),
                  ])),
                  580));
        });
  }

  Widget head(String t) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Text(t, style: TextStyle(color: gold, fontWeight: FontWeight.w900)));

  Widget friendMenu() => panel(
      Column(children: [
        Row(children: [
          Expanded(child: field(search, tr('Cari teman', 'Find friends'))),
          IconButton(icon: Icon(Icons.search, color: gold), onPressed: tap(() => social('list'))),
          IconButton(icon: const Icon(Icons.close), onPressed: tap(() => setState(() => side = false))),
        ]),
        Expanded(
            child: ListView(children: [
          if (net['requests'].isNotEmpty) head(tr('Permintaan', 'Requests')),
          for (final u in net['requests'])
            person(u, [
              IconButton(icon: const Icon(Icons.check, color: Colors.greenAccent), onPressed: tap(() => social('add', u['id']))),
              IconButton(icon: const Icon(Icons.close, color: Colors.redAccent), onPressed: tap(() => social('remove', u['id']))),
            ]),
          head(tr('Rekomendasi', 'Suggestions')),
          for (final u in net['results'])
            person(u, [IconButton(icon: Icon(u['sent'] ? Icons.check : Icons.person_add, color: gold), onPressed: u['sent'] ? null : tap(() => social('add', u['id'])))]),
        ])),
      ]),
      340);

  Widget home() => Stack(children: [
        Padding(
            padding: const EdgeInsets.all(10),
            child: Column(children: [
              Row(children: [
                GestureDetector(
                    onTap: tap(openProfile),
                    child: Container(
                        width: 200,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(color: ungu.withOpacity(0.9), borderRadius: BorderRadius.circular(40), border: Border.all(color: gold)),
                        child: Row(children: [
                          avatar(22),
                          const SizedBox(width: 8),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${me['user']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900)),
                            Text('LV ${me['level']}', style: TextStyle(color: gold, fontSize: 12)),
                          ])),
                        ]))),
                const Spacer(),
                Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(30), border: Border.all(color: gold)),
                    child: Row(children: [const Emo('coin', 24), const SizedBox(width: 6), Text('${me['coin']}', style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white))])),
                EmoButton('friends', () {
                  setState(() => side = true);
                  social('list');
                }, size: 46, badge: (net['requests'] as List).length),
                EmoButton('trophy', () {
                  go('board');
                  openBoard(board);
                }, size: 46),
                EmoButton('gear', () => go('settings'), size: 46),
              ]),
              const SizedBox(height: 8),
              Expanded(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(
                    width: 180,
                    margin: const EdgeInsets.only(bottom: 48),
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
                Expanded(child: grid()),
              ])),
            ])),
        Positioned(
            left: 10,
            bottom: 6,
            child: Badge(
                isLabelVisible: unread.isNotEmpty,
                label: Text('${unread.length}'),
                child: GameButton('Chat', emoji: 'chat', tone: Tone.blue, height: 40, onTap: openChat))),
        if (side) Positioned(top: 6, bottom: 6, right: 6, child: friendMenu()),
      ]);

  void openProfile() {
    user.text = me['user'];
    pw.clear();
    old.clear();
    go('profile');
  }

  Widget title(String t, IconData i) => Row(children: [
        IconButton(icon: Icon(Icons.arrow_back, color: gold), onPressed: tap(() => go('home'))),
        Icon(i, color: gold),
        const SizedBox(width: 8),
        Text(t, style: TextStyle(color: gold, fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 1)),
      ]);

  Widget screen(String t, IconData i, Widget child) => Center(
      child: Padding(
          padding: const EdgeInsets.all(10),
          child: panel(Column(children: [title(t, i), const SizedBox(height: 6), Expanded(child: child)]), 680)));

  Widget profilePage() => screen(
      tr('PROFIL', 'PROFILE'),
      Icons.person,
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
            width: 190,
            child: SingleChildScrollView(
                child: Column(children: [
              ring(44, me),
              TextButton.icon(onPressed: tap(photo), icon: Icon(Icons.photo_camera, color: gold), label: Text(tr('Ubah foto', 'Change photo'))),
              Text('${me['user']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              chip(Icons.star, 'LEVEL ${me['level']}'),
              chip(Icons.monetization_on, '${me['coin']} Coin'),
              TextButton(onPressed: tap(() => detail(me)), child: Text(tr('Lihat statistik', 'View stats'))),
            ]))),
        const SizedBox(width: 14),
        Expanded(
            child: SingleChildScrollView(
                child: Column(children: [
          field(user, 'Username'),
          field(old, tr('Password lama', 'Old password'), true),
          field(pw, tr('Password baru (opsional)', 'New password (optional)'), true),
          button(tr('Simpan', 'Save'), Icons.save, () => profile({'user': user.text, 'oldPw': old.text, 'pw': pw.text})),
        ]))),
      ]));

  Widget volume(String t, IconData i, double v, ValueChanged<double> change, ValueChanged<double> end) => Row(children: [
        Icon(v == 0 ? Icons.volume_off : i, color: gold),
        const SizedBox(width: 6),
        SizedBox(width: 90, child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
        Expanded(child: Slider(value: v, activeColor: gold, onChanged: change, onChangeEnd: end)),
        SizedBox(width: 38, child: Text('${(v * 100).round()}%', style: const TextStyle(fontSize: 12))),
      ]);

  Widget swatch(int i) => Expanded(
      child: GestureDetector(
          onTap: tap(() {
            setState(() => theme.value = i);
            prefs.setInt('theme', i);
          }),
          child: Container(
              height: 54,
              margin: const EdgeInsets.all(3),
              alignment: Alignment.bottomCenter,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  image: DecorationImage(image: AssetImage('assets/bg$i.jpg'), fit: BoxFit.cover),
                  border: Border.all(color: theme.value == i ? themes[i].accent : Colors.white24, width: theme.value == i ? 3 : 1)),
              child: Text(tr(themes[i].id, themes[i].en), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, shadows: [Shadow(blurRadius: 6)])))));

  Widget settings() => screen(
      tr('PENGATURAN', 'SETTINGS'),
      Icons.settings,
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
            child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          head(tr('SUARA', 'SOUND')),
          volume(tr('Musik', 'Music'), Icons.music_note, volMusic, (v) {
            setState(() => volMusic = v);
            music.setVolume(v);
            syncMusic();
          }, (v) => prefs.setDouble('music', v)),
          volume(tr('Suara klik', 'Click sound'), Icons.touch_app, volClick, (v) => setState(() => volClick = v), (v) {
            prefs.setDouble('click', v);
            sfx();
          }),
          head(tr('BAHASA', 'LANGUAGE')),
          SegmentedButton<String>(
              segments: const [ButtonSegment(value: 'id', label: Text('Indonesia')), ButtonSegment(value: 'en', label: Text('English'))],
              selected: {lang},
              onSelectionChanged: (v) {
                sfx();
                setState(() => lang = v.first);
                prefs.setString('lang', lang);
              }),
        ]))),
        const SizedBox(width: 14),
        Expanded(
            child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          head(tr('TEMA', 'THEME')),
          Row(children: [swatch(0), swatch(1)]),
          Row(children: [swatch(2), swatch(3)]),
          button(tr('Keluar akun', 'Log out'), Icons.logout, () async {
            await call('/logout', {});
            token = '';
            await prefs.remove('token');
            user.clear();
            go('welcome');
          }),
        ]))),
      ]));

  Future<void> openBoard(String g) async {
    setState(() {
      board = g;
      top = [];
      mine = null;
      boardBusy = true;
    });
    final d = await call('/leaderboard', {'game': g});
    if (!mounted || board != g) return;
    setState(() {
      boardBusy = false;
      if (d != null) {
        top = d['top'];
        mine = d['me'];
      }
    });
  }

  static const medals = [Color(0xffffd54a), Color(0xffcfd8e3), Color(0xffd9915b)];

  Widget podium(int i) {
    if (i >= top.length) return const Expanded(child: SizedBox());
    final Map u = top[i];
    return Expanded(
        child: GestureDetector(
            onTap: tap(() => detail(u)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (i == 0) Icon(Icons.emoji_events, color: medals[0], size: 22),
              Container(padding: const EdgeInsets.all(2), decoration: BoxDecoration(shape: BoxShape.circle, color: medals[i]), child: avatar(i == 0 ? 26 : 21, u)),
              Text('${u['user']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
              Container(
                  width: double.infinity,
                  height: const [78.0, 56.0, 42.0][i],
                  margin: const EdgeInsets.only(top: 3, left: 3, right: 3),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [medals[i].withOpacity(0.85), medals[i].withOpacity(0.15)])),
                  child: FittedBox(child: Text('#${i + 1}\n${u['win']} ${tr('menang', 'wins')}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Colors.white, shadows: [Shadow(blurRadius: 5)])))),
            ])));
  }

  Widget rankRow(Map u) {
    final bool self = u['user'] == me['user'];
    final int rank = u['rank'];
    return GestureDetector(
        onTap: tap(() => detail(u)),
        child: Container(
            margin: const EdgeInsets.only(bottom: 5),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: self ? gold.withOpacity(0.18) : Colors.black38, borderRadius: BorderRadius.circular(14), border: Border.all(color: self ? gold : Colors.white12)),
            child: Row(children: [
              SizedBox(width: 34, child: Text('#$rank', style: TextStyle(color: rank <= 3 ? medals[rank - 1] : Colors.white70, fontWeight: FontWeight.w900))),
              avatar(14, u),
              const SizedBox(width: 8),
              Expanded(child: Text('${u['user']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
              Text('LV ${u['level']}  •  ${u['win']} ${tr('menang', 'wins')}', style: const TextStyle(fontSize: 11, color: Colors.white70)),
            ])));
  }

  Widget leaderboard() => screen(
      'LEADERBOARD',
      Icons.emoji_events,
      Column(children: [
        SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final g in games)
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                        label: Text(g),
                        selected: board == g,
                        onSelected: (_) {
                          sfx();
                          openBoard(g);
                        }))
            ])),
        const SizedBox(height: 6),
        Expanded(
            child: boardBusy
                ? Center(child: CircularProgressIndicator(color: gold))
                : top.isEmpty
                    ? Center(child: Text(tr('Belum ada data $board', 'No $board data yet'), style: const TextStyle(color: Colors.white60)))
                    : Row(children: [
                        SizedBox(width: 250, child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.bottomCenter, child: SizedBox(width: 250, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [podium(1), podium(0), podium(2)])))),
                        const SizedBox(width: 10),
                        Expanded(
                            child: Column(children: [
                          Expanded(child: ListView(padding: EdgeInsets.zero, children: [for (final u in top) rankRow(u)])),
                          if (mine != null && mine!['rank'] > top.length) rankRow(mine!),
                        ])),
                      ])),
      ]));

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
                      const Text('AryaGame', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900)),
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
                          Text('- ${(v * 100).round()}% -', style: TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.w900, shadows: const [Shadow(blurRadius: 6)])),
                          const SizedBox(height: 4),
                          Container(
                              height: 18,
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(color: ungu, borderRadius: BorderRadius.circular(20), border: Border.all(color: gold, width: 2)),
                              child: LinearProgressIndicator(value: v, minHeight: 8, color: gold, backgroundColor: Colors.transparent, borderRadius: BorderRadius.circular(20))),
                        ]))));
      case 'board':
        return leaderboard();
      case 'chess':
        return GamePage(key: ValueKey(gameName), api: ask, me: me, game: gameName, quick: quickPlay, tr: tr, onExit: () => go('home'));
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
                      TextButton(onPressed: tap(() => go('welcome')), child: Text(tr('Kembali', 'Back'))),
                    ]),
                    340)));
      case 'home':
        return home();
      case 'settings':
        return settings();
      case 'profile':
        return profilePage();
      default:
        return Center(child: panel(button(tr('Coba lagi', 'Retry'), Icons.refresh, load), 260));
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = page == 'loading' ? 'loading.png' : 'bg${theme.value}.jpg';
    if (page == 'splash') {
      return Scaffold(backgroundColor: Colors.black, body: SizedBox.expand(child: Image.asset('assets/splash.png', fit: BoxFit.contain)));
    }
    return Scaffold(
        body: Container(
            decoration: BoxDecoration(image: DecorationImage(image: AssetImage('assets/$bg'), fit: BoxFit.cover)),
            child: SafeArea(child: AnimatedSwitcher(duration: const Duration(milliseconds: 400), child: KeyedSubtree(key: ValueKey(page), child: body())))));
  }
}
