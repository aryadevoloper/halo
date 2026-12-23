import 'dart:async';
import 'dart:convert';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'chat.dart';
import 'game.dart';
import 'offline.dart';
import 'rules.dart';
import 'table.dart';
import 'ui.dart';

class Tema {
  final String id, en;
  final Color accent;
  const Tema(this.id, this.en, this.accent);
}

/// Seluruh aplikasi putih; yang bisa dipilih hanya warna aksennya.
const themes = [
  Tema('Emas', 'Gold', Color(0xff9a6700)),
  Tema('Biru', 'Blue', Color(0xff1c64d9)),
  Tema('Merah', 'Red', Color(0xffc9304a)),
  Tema('Hijau', 'Green', Color(0xff14804a)),
];
final theme = ValueNotifier<int>(0);
Color get accent => themes[theme.value].accent;
const appVersion = '2.7.0';
const rankOpen = false; // ubah ke true (server juga) kalau mode rank dimulai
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
          theme: ThemeData(useMaterial3: true, scaffoldBackgroundColor: bg, colorScheme: ColorScheme.fromSeed(seedColor: themes[i].accent, surface: Colors.white)),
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
    // level dan jumlah pertandingan diambil ulang dari server
    if (p == 'home' || p == 'profile') refreshMe();
  }

  Future<void> refreshMe() async {
    final r = await ask('/me', {});
    if (r != null && r['error'] == null && mounted) setState(() => me = r);
  }

  int shownInvite = 0;

  Future<void> showInvite(Map v) async {
    shownInvite = v['n'];
    final accept = await popup<bool>(context,
        title: tr('Undangan main', 'Game invite'),
        width: 360,
        builder: (c) => Column(children: [
              Text('${v['from']} ${tr('mengajak kamu main', 'invites you to play')} ${v['game']}\nRoom: ${v['name']}', textAlign: TextAlign.center, style: const TextStyle(color: ink)),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: Btn(tr('Tolak', 'Decline'), kind: Kind.danger, onTap: () => Navigator.pop(c, false))),
                const SizedBox(width: 10),
                Expanded(child: Btn(tr('Terima', 'Accept'), kind: Kind.main, onTap: () => Navigator.pop(c, true))),
              ]),
            ]));
    if (!mounted) return;
    if (accept != true) {
      await ask('/chess/act', {'a': 'decline'});
      return;
    }
    final r = await ask('/chess/act', {'a': 'join', 'id': v['id']});
    if (!mounted) return;
    if (r == null || r['error'] != null) return toast(r?['error'] ?? tr('Server tidak tersambung', 'Cannot reach server'));
    Navigator.of(context).popUntil((route) => route.isFirst);
    gameName = v['game'];
    quickPlay = false;
    go('chess');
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
    unreadTimer = Timer.periodic(const Duration(seconds: 4), (_) => checkUnread());
    start();
  }

  Future<void> checkUnread() async {
    // sekaligus tanda "online" untuk teman, dan penerima undangan
    if (token.isEmpty || !active || !const ['home', 'settings', 'profile', 'chess'].contains(page)) return;
    final r = await ask('/chat/unread', {});
    if (r?['invite'] != null && mounted && r!['invite']['n'] != shownInvite) showInvite(r['invite']);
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
    if (!mounted) return;
    // gambar latar disiapkan selagi splash supaya tidak muncul telat
    precacheImage(const AssetImage('assets/loading.jpg'), context);
    precacheImage(const AssetImage('assets/menu.jpg'), context);
    token = prefs.getString('token') ?? '';
    lang = prefs.getString('lang') ?? 'id';
    volMusic = prefs.getDouble('music') ?? 0.6;
    volClick = prefs.getDouble('click') ?? 0.8;
    theme.value = (prefs.getInt('theme') ?? 0).clamp(0, themes.length - 1).toInt();
    await Future.delayed(const Duration(seconds: 5));
    load();
  }

  bool failed = false;
  double progress = 0.2;

  Future<void> load() async {
    setState(() {
      failed = false;
      progress = 0.2;
    });
    go('loading');
    final wait = Future.delayed(const Duration(seconds: 2));
    final r = await call(token.isEmpty ? '/' : '/me');
    await wait;
    if (!mounted) return;
    if (r == null) {
      if (page != 'welcome') setState(() => failed = true);
      return;
    }
    setState(() => progress = 1);
    await Future.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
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
    return CircleAvatar(radius: r, backgroundColor: soft, backgroundImage: p.isEmpty ? null : MemoryImage(base64Decode(p)), child: p.isEmpty ? Icon(Icons.person, size: r, color: muted) : null);
  }

  Widget field(TextEditingController c, String h, [bool hide = false]) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(controller: c, obscureText: hide, style: const TextStyle(color: ink, fontSize: 14), decoration: input(h, hide ? Icons.lock_outline : Icons.person_outline)));

  Widget wide(String t, IconData? i, VoidCallback? f, [Kind kind = Kind.main]) => Padding(padding: const EdgeInsets.only(top: 8), child: SizedBox(width: double.infinity, child: Btn(t, icon: i, kind: kind, onTap: f)));

  void trial(String name) => popup(context,
      title: name,
      width: 340,
      builder: (c) => Column(children: [
            Text(tr('Sedang dalam masa perkembangan', 'Under development'), style: const TextStyle(color: muted)),
            wide('OK', null, () => Navigator.pop(c)),
          ]));

  Widget card(String name) {
    const ready = true;
    final box = GestureDetector(
        onTap: tap(() => ready ? mode(name) : trial(name)),
        child: Box(
            padding: const EdgeInsets.all(6),
            child: Column(children: [
              Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(11), child: Image.asset('assets/game${games.indexOf(name)}.png', fit: BoxFit.cover, width: double.infinity))),
              const SizedBox(height: 5),
              Row(children: [
                const SizedBox(width: 4),
                Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: ink))),
                Text(ready ? tr('Main', 'Play') : tr('Segera', 'Soon'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: ready ? accent : muted)),
                Icon(Icons.chevron_right, size: 17, color: ready ? accent : muted),
              ]),
            ])));
    // tanda seru: cara main & aturan
    return Stack(fit: StackFit.expand, children: [
      box,
      Positioned(top: 10, right: 10, child: IconBtn(Icons.priority_high, color: accent, onTap: () => showRules(context, tr, name))),
    ]);
  }

  Widget grid() => LayoutBuilder(builder: (_, box) {
        final h = (box.maxHeight - 8) / 2;
        final byWidth = (box.maxWidth - 8) / 2, byHeight = (h - 36) * 2;
        final w = byWidth < byHeight ? byWidth : byHeight;
        Widget row(int i) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              SizedBox(width: w, height: h, child: card(games[i])),
              const SizedBox(width: 8),
              SizedBox(width: w, height: h, child: card(games[i + 1])),
            ]);
        return Column(children: [row(0), const SizedBox(height: 8), row(2)]);
      });

  void mode(String name) => popup(context,
      title: name,
      width: 420,
      builder: (c) {
        Widget option(IconData icon, String title, String sub, bool quick) => Expanded(
            child: GestureDetector(
                onTap: tap(() {
                  Navigator.pop(c);
                  gameName = name;
                  quickPlay = quick;
                  go('chess');
                }),
                child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Box(
                        child: Column(children: [
                      Icon(icon, size: 42, color: accent),
                      const SizedBox(height: 6),
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: ink)),
                      Text(sub, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: muted)),
                    ])))));
        return Row(children: [
          option(Icons.flash_on, tr('Main Cepat', 'Quick Play'), name == 'Uno' ? tr('Klasik, 4 pemain', 'Classic, 4 players') : name == 'Domino Gaple' ? tr('Single, 4 pemain', 'Single, 4 players') : tr('Cari lawan 15 detik', 'Find players in 15s'), true),
          option(Icons.meeting_room_outlined, 'Room', tr('Main bareng teman', 'Play with friends'), false),
        ]);
      });

  Widget person(Map u, List<Widget> actions) => ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: avatar(17, u),
      title: Text(u['user'], overflow: TextOverflow.ellipsis, style: const TextStyle(color: ink, fontWeight: FontWeight.w700)),
      subtitle: Text('LV ${u['level']}', style: const TextStyle(color: muted)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: actions),
      onTap: tap(() => detail(u)));

  Widget ring(double r, Map? who) => Container(padding: const EdgeInsets.all(3), decoration: BoxDecoration(shape: BoxShape.circle, color: accent), child: avatar(r, who));

  Widget chip(IconData i, String t) => Container(
      margin: const EdgeInsets.only(top: 5),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(10), border: Border.all(color: line)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: 14, color: accent), const SizedBox(width: 5), Text(t, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: ink))]));

  Widget stat(Map u, int i) {
    final Map t = (u['stats'] ?? {})[games[i]] ?? {};
    final int n = t['played'] ?? 0, w = t['win'] ?? 0;
    return Expanded(
        child: Container(
            margin: const EdgeInsets.all(4),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(12), border: Border.all(color: line)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(games[i], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: ink)),
              Text('${n == 0 ? 0 : (w * 100 / n).round()}%', style: TextStyle(color: accent, fontSize: 21, fontWeight: FontWeight.w900)),
              LinearProgressIndicator(value: n == 0 ? 0 : w / n, minHeight: 5, color: accent, backgroundColor: line, borderRadius: BorderRadius.circular(5)),
              const SizedBox(height: 4),
              Text('$w ${tr('menang', 'wins')} / $n game', style: const TextStyle(fontSize: 11, color: muted)),
            ])));
  }

  void detail(Map u) {
    final bool self = u['user'] == me['user'];
    final bool friend = (net['friends'] as List).any((f) => f['id'] == u['id']);
    final bool incoming = (net['requests'] as List).any((f) => f['id'] == u['id']);
    final bool sent = u['sent'] == true;
    popup(context,
        title: tr('Profil pemain', 'Player profile'),
        width: 580,
        builder: (c) {
          void act(String a) {
            Navigator.pop(c);
            social(a, u['id']).then((_) {
              if (page == 'board') openBoard(board);
            });
          }

          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
                width: 160,
                child: Column(children: [
                  ring(48, u),
                  const SizedBox(height: 6),
                  Text('${u['user']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: ink)),
                  chip(Icons.star, 'Level ${u['level']}'),
                  if (!self) chip(Icons.groups, '${tr('Main bareng', 'Played together')}: ${u['together'] ?? 0}'),
                  if (!self && friend)
                    wide(tr('Hapus teman', 'Remove friend'), null, () => act('remove'), Kind.danger)
                  else if (!self && incoming)
                    wide(tr('Terima', 'Accept'), Icons.check, () => act('add'))
                  else if (!self && sent)
                    wide(tr('Menunggu', 'Pending'), Icons.schedule, null)
                  else if (!self)
                    wide(tr('Tambah teman', 'Add friend'), null, () => act('add')),
                ])),
            const SizedBox(width: 10),
            Expanded(child: Column(children: [totals(u), Row(children: [stat(u, 3), stat(u, 2)]), Row(children: [stat(u, 0), stat(u, 1)])])),
          ]);
        });
  }

  Widget head(String t) => Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Text(t, style: const TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 13)));

  Widget friendMenu() => Box(
      padding: const EdgeInsets.all(10),
      child: Column(children: [
        Row(children: [
          Expanded(child: TextField(controller: search, style: const TextStyle(color: ink, fontSize: 13), onSubmitted: (_) => social('list'), decoration: input(tr('Cari teman', 'Find friends'), Icons.search))),
          const SizedBox(width: 6),
          Btn(tr('Cari', 'Search'), kind: Kind.main, onTap: () => social('list')),
          const SizedBox(width: 6),
          Btn('', icon: Icons.close, onTap: () => setState(() => side = false)),
        ]),
        Expanded(
            child: ListView(children: [
          if (net['requests'].isNotEmpty) head(tr('Permintaan', 'Requests')),
          for (final u in net['requests'])
            person(u, [
              IconButton(icon: const Icon(Icons.check, color: good), onPressed: tap(() => social('add', u['id']))),
              IconButton(icon: const Icon(Icons.close, color: danger), onPressed: tap(() => social('remove', u['id']))),
            ]),
          head(tr('Rekomendasi', 'Suggestions')),
          for (final u in net['results'])
            person(u, [IconButton(icon: Icon(u['sent'] ? Icons.check : Icons.person_add_alt, color: accent), onPressed: u['sent'] ? null : tap(() => social('add', u['id'])))]),
        ])),
      ]));

  Widget home() => Stack(children: [
        Padding(
            padding: const EdgeInsets.all(8),
            child: Column(children: [
              Row(children: [
                GestureDetector(
                    onTap: tap(openProfile),
                    child: SizedBox(
                        width: 180,
                        child: Box(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                            child: Row(children: [
                              avatar(17),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('${me['user']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, color: ink, fontSize: 13)),
                                Text('LV ${me['level']}  •  ${me['coin']} Coin', maxLines: 1, style: const TextStyle(color: muted, fontSize: 11)),
                              ])),
                            ])))),
                const Spacer(),
                Btn(tr('Teman', 'Friends'), icon: Icons.group_outlined, badge: (net['requests'] as List).length, onTap: () {
                  setState(() => side = true);
                  social('list');
                }),
                const SizedBox(width: 6),
                Btn(tr('Peringkat', 'Ranking'), icon: rankOpen ? Icons.emoji_events_outlined : Icons.lock_outline, onTap: openRank),
                const SizedBox(width: 6),
                Btn('', icon: Icons.settings_outlined, onTap: () => go('settings')),
              ]),
              const SizedBox(height: 8),
              Expanded(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SizedBox(
                    width: 180,
                    child: Column(children: [
                      Expanded(
                          child: Box(
                              padding: const EdgeInsets.all(8),
                              child: Column(children: [
                                head(tr('Teman', 'Friends')),
                                Expanded(
                                    child: net['friends'].isEmpty
                                        ? Center(child: Text(tr('Belum ada teman', 'No friends yet'), style: const TextStyle(color: muted, fontSize: 12)))
                                        : ListView(children: [for (final u in net['friends']) person(u, [])])),
                              ]))),
                      const SizedBox(height: 8),
                      SizedBox(width: double.infinity, child: Btn('Chat', icon: Icons.chat_bubble_outline, kind: Kind.main, badge: unread.length, onTap: openChat)),
                    ])),
                const SizedBox(width: 8),
                Expanded(child: grid()),
              ])),
            ])),
        if (side) Positioned(top: 6, bottom: 6, right: 6, width: 380, child: friendMenu()),
      ]);

  void openRank() {
    if (!rankOpen) {
      popup(context,
          title: tr('Peringkat belum dibuka', 'Ranking is locked'),
          width: 340,
          builder: (c) => Column(children: [
                const Icon(Icons.lock_outline, size: 44, color: muted),
                const SizedBox(height: 8),
                Text(tr('Mode rank dimulai setelah pemain sudah ramai.', 'Ranked mode starts once there are more players.'), textAlign: TextAlign.center, style: const TextStyle(color: muted)),
                wide('OK', null, () => Navigator.pop(c)),
              ]));
      return;
    }
    go('board');
    openBoard(board);
  }

  Widget xpBar() {
    final int level = me['level'] ?? 1, xp = me['xp'] ?? 0;
    final int have = xp - 25 * level * (level - 1), need = level * 50;
    return Column(children: [
      LinearProgressIndicator(value: (have / need).clamp(0.0, 1.0).toDouble(), minHeight: 7, color: accent, backgroundColor: line, borderRadius: BorderRadius.circular(7)),
      const SizedBox(height: 3),
      Text('XP $have / $need', style: const TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w700)),
    ]);
  }

  Widget totals(Map u) {
    int played = 0, won = 0, draw = 0;
    for (final Map s in (u['stats'] ?? {}).values) {
      played += (s['played'] ?? 0) as int;
      won += (s['win'] ?? 0) as int;
      draw += (s['draw'] ?? 0) as int;
    }
    Widget item(String title, String value) => Expanded(
        child: Container(
            margin: const EdgeInsets.all(3),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(12), border: Border.all(color: line)),
            child: Column(children: [
              Text(value, style: TextStyle(color: accent, fontSize: 19, fontWeight: FontWeight.w900)),
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 11)),
            ])));
    return Row(children: [
      item(tr('Total match', 'Matches'), '$played'),
      item(tr('Menang', 'Wins'), '$won'),
      item(tr('Kalah', 'Losses'), '${played - won - draw}'),
      item(tr('Seri', 'Draws'), '$draw'),
      item('Win rate', '${played == 0 ? 0 : (won * 100 / played).round()}%'),
    ]);
  }

  void openProfile() {
    user.text = me['user'];
    pw.clear();
    old.clear();
    go('profile');
  }

  Widget screen(String t, IconData i, Widget child) => Center(
      child: Padding(
          padding: const EdgeInsets.all(8),
          child: SizedBox(
              width: 720,
              child: Box(
                  child: Column(children: [
                Row(children: [
                  Btn('', icon: Icons.arrow_back, onTap: () => go('home')),
                  const SizedBox(width: 10),
                  Icon(i, color: accent),
                  const SizedBox(width: 8),
                  Text(t, style: const TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.w800)),
                ]),
                const SizedBox(height: 8),
                Expanded(child: child),
              ])))));

  Widget profilePage() => screen(
      tr('Profil', 'Profile'),
      Icons.person_outline,
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
            width: 190,
            child: SingleChildScrollView(
                child: Column(children: [
              ring(56, me),
              const SizedBox(height: 6),
              Text('${me['user']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: ink)),
              chip(Icons.star, 'Level ${me['level']}'),
              const SizedBox(height: 6),
              xpBar(),
              chip(Icons.monetization_on_outlined, '${me['coin']} Coin'),
              wide(tr('Ubah foto', 'Change photo'), Icons.photo_camera_outlined, photo, Kind.plain),
            ]))),
        const SizedBox(width: 14),
        Expanded(
            child: SingleChildScrollView(
                child: Column(children: [
          totals(me),
          Row(children: [stat(me, 3), stat(me, 2)]),
          Row(children: [stat(me, 0), stat(me, 1)]),
          Align(alignment: Alignment.centerLeft, child: head(tr('Ubah akun', 'Edit account'))),
          field(user, 'Username'),
          field(old, tr('Password lama', 'Old password'), true),
          field(pw, tr('Password baru (opsional)', 'New password (optional)'), true),
          wide(tr('Simpan', 'Save'), null, () => profile({'user': user.text, 'oldPw': old.text, 'pw': pw.text})),
        ]))),
      ]));

  Widget volume(String t, IconData i, double v, ValueChanged<double> change, ValueChanged<double> end) => Row(children: [
        Icon(v == 0 ? Icons.volume_off : i, color: muted, size: 20),
        const SizedBox(width: 6),
        SizedBox(width: 90, child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: ink))),
        Expanded(child: Slider(value: v, activeColor: accent, onChanged: change, onChangeEnd: end)),
        SizedBox(width: 38, child: Text('${(v * 100).round()}%', style: const TextStyle(fontSize: 12, color: muted))),
      ]);

  Widget swatch(int i) => Expanded(
      child: Padding(
          padding: const EdgeInsets.all(3),
          child: GestureDetector(
              onTap: tap(() {
                setState(() => theme.value = i);
                prefs.setInt('theme', i);
              }),
              child: Box(
                  active: theme.value == i ? themes[i].accent : null,
                  padding: const EdgeInsets.all(8),
                  child: Row(children: [
                    CircleAvatar(radius: 9, backgroundColor: themes[i].accent),
                    const SizedBox(width: 8),
                    Text(tr(themes[i].id, themes[i].en), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: ink)),
                  ])))));

  void pickLang(String v) {
    setState(() => lang = v);
    prefs.setString('lang', v);
  }

  Widget settings() => screen(
      tr('Pengaturan', 'Settings'),
      Icons.settings_outlined,
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
            child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          head(tr('Suara', 'Sound')),
          volume(tr('Musik', 'Music'), Icons.music_note, volMusic, (v) {
            setState(() => volMusic = v);
            music.setVolume(v);
            syncMusic();
          }, (v) => prefs.setDouble('music', v)),
          volume(tr('Suara klik', 'Click sound'), Icons.touch_app_outlined, volClick, (v) => setState(() => volClick = v), (v) {
            prefs.setDouble('click', v);
            sfx();
          }),
          head(tr('Bahasa', 'Language')),
          Row(children: [
            Expanded(child: Btn('Indonesia', kind: lang == 'id' ? Kind.main : Kind.plain, onTap: () => pickLang('id'))),
            const SizedBox(width: 8),
            Expanded(child: Btn('English', kind: lang == 'en' ? Kind.main : Kind.plain, onTap: () => pickLang('en'))),
          ]),
        ]))),
        const SizedBox(width: 14),
        Expanded(
            child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          head(tr('Warna aksen', 'Accent color')),
          Row(children: [swatch(0), swatch(1)]),
          Row(children: [swatch(2), swatch(3)]),
          wide(tr('Keluar akun', 'Log out'), Icons.logout, () async {
            await call('/logout', {});
            token = '';
            await prefs.remove('token');
            user.clear();
            go('welcome');
          }, Kind.danger),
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

  static const medals = [Color(0xffe0a100), Color(0xff8d99ae), Color(0xffb86f3c)];

  Widget podium(int i) {
    if (i >= top.length) return const Expanded(child: SizedBox());
    final Map u = top[i];
    return Expanded(
        child: GestureDetector(
            onTap: tap(() => detail(u)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (i == 0) Icon(Icons.emoji_events, color: medals[0], size: 22),
              Container(padding: const EdgeInsets.all(2.5), decoration: BoxDecoration(shape: BoxShape.circle, color: medals[i]), child: avatar(i == 0 ? 25 : 20, u)),
              Text('${u['user']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: ink)),
              Container(
                  width: double.infinity,
                  height: const [72.0, 54.0, 42.0][i],
                  margin: const EdgeInsets.only(top: 3, left: 3, right: 3),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: soft, borderRadius: const BorderRadius.vertical(top: Radius.circular(10)), border: Border.all(color: line)),
                  child: FittedBox(child: Text('#${i + 1}\n${u['win']} ${tr('menang', 'wins')}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: ink)))),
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
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: self ? accent : line, width: self ? 1.8 : 1)),
            child: Row(children: [
              SizedBox(width: 34, child: Text('#$rank', style: TextStyle(color: rank <= 3 ? medals[rank - 1] : muted, fontWeight: FontWeight.w900))),
              avatar(13, u),
              const SizedBox(width: 8),
              Expanded(child: Text('${u['user']}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: ink))),
              Text('LV ${u['level']}  •  ${u['win']} ${tr('menang', 'wins')}', style: const TextStyle(fontSize: 11, color: muted)),
            ])));
  }

  Widget leaderboard() => screen(
      tr('Peringkat', 'Ranking'),
      Icons.emoji_events_outlined,
      Column(children: [
        Row(children: [
          for (final g in games) Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: Btn(g, kind: board == g ? Kind.main : Kind.plain, onTap: () => openBoard(g)))),
        ]),
        const SizedBox(height: 8),
        Expanded(
            child: boardBusy
                ? Center(child: CircularProgressIndicator(color: accent))
                : top.isEmpty
                    ? Center(child: Text(tr('Belum ada data $board', 'No $board data yet'), style: const TextStyle(color: muted)))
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

  Widget entry(Widget child) => Center(child: SingleChildScrollView(padding: const EdgeInsets.all(8), child: SizedBox(width: 340, child: Box(padding: const EdgeInsets.all(18), child: child))));

  Widget body() {
    switch (page) {
      case 'splash':
        return const SizedBox.expand();
      case 'welcome':
        return entry(Column(mainAxisSize: MainAxisSize.min, children: [
          Image.asset('assets/logo.png', height: 100),
          const Text('AryaGame', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: ink)),
          const SizedBox(height: 6),
          wide(tr('Masuk', 'Log in'), null, () => form(false)),
          wide(tr('Daftar', 'Sign up'), null, () => form(true), Kind.plain),
        ]));
      case 'loading':
        return Align(
            alignment: Alignment.bottomCenter,
            child: FractionallySizedBox(
                widthFactor: 0.56,
                child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      GoldBar(progress),
                      if (failed)
                        Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                              Btn(tr('Muat ulang', 'Retry'), icon: Icons.refresh, onTap: load),
                              const SizedBox(width: 10),
                              Btn(tr('Mode offline', 'Offline mode'), kind: Kind.main, onTap: () => go('off')),
                            ])),
                      const SizedBox(height: 3),
                      const Text('v$appVersion', style: TextStyle(color: Color(0xff4a2f00), fontSize: 11, fontWeight: FontWeight.w800)),
                    ]))));
      case 'board':
        return leaderboard();
      case 'auth':
        return entry(Column(children: [
          Image.asset('assets/logo.png', height: 60),
          const SizedBox(height: 10),
          field(user, 'Username'),
          field(pw, 'Password', true),
          if (register) field(pw2, tr('Ulangi password', 'Repeat password'), true),
          wide(register ? tr('Daftar', 'Sign up') : tr('Masuk', 'Log in'), null, auth),
          wide(tr('Kembali', 'Back'), null, () => go('welcome'), Kind.plain),
        ]));
      case 'home':
        return home();
      case 'settings':
        return settings();
      case 'profile':
        return profilePage();
      case 'chess':
        return GamePage(key: ValueKey(gameName), api: ask, me: me, game: gameName, quick: quickPlay, tr: tr, onExit: () => go('home'));
      case 'off':
        return OfflineMenu(tr: tr, onReload: load);
      default:
        return entry(wide(tr('Coba lagi', 'Retry'), Icons.refresh, load));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (page == 'splash') {
      return Scaffold(backgroundColor: Colors.black, body: SizedBox.expand(child: Image.asset('assets/splash.png', fit: BoxFit.contain)));
    }
    // latar di luar Scaffold supaya tidak gepeng saat keyboard muncul
    final art = page == 'loading' ? 'assets/loading.jpg' : 'assets/menu.jpg';
    return Container(
        decoration: BoxDecoration(color: bg, image: DecorationImage(image: AssetImage(art), fit: BoxFit.cover)),
        child: Scaffold(backgroundColor: Colors.transparent, body: SafeArea(child: AnimatedSwitcher(duration: const Duration(milliseconds: 300), child: KeyedSubtree(key: ValueKey(page), child: body())))));
  }
}

/// Bar loading emas dengan tulisan - 70% -
class GoldBar extends StatelessWidget {
  final double to;
  const GoldBar(this.to, {super.key});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: to),
      duration: const Duration(seconds: 1),
      curve: Curves.easeInOut,
      builder: (_, v, __) => Column(mainAxisSize: MainAxisSize.min, children: [
            Text('- ${(v * 100).round()}% -', style: const TextStyle(color: Color(0xff4a2f00), fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: 1, shadows: [Shadow(color: Colors.white, blurRadius: 8)])),
            const SizedBox(height: 6),
            Container(
                height: 20,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                    color: const Color(0xff2b1d05),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xffe8b53a), width: 2),
                    boxShadow: const [BoxShadow(color: Color(0x55704800), blurRadius: 10, offset: Offset(0, 4))]),
                child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                        widthFactor: v,
                        heightFactor: 1,
                        child: const DecoratedBox(
                            decoration: BoxDecoration(
                                borderRadius: BorderRadius.all(Radius.circular(12)),
                                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xfffff3b0), Color(0xffffc22e), Color(0xffc98600)])))))),
          ]));
}
