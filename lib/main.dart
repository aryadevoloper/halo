import 'dart:math';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'art.dart';

late SharedPreferences p;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  p = await SharedPreferences.getInstance();
  await AudioPlayer.global.setAudioContext(
      AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build());
  runApp(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFFEF8A2E)),
      home: const Game()));
}

class Game extends StatefulWidget {
  const Game({super.key});
  @override
  State<Game> createState() => _GameState();
}

class _GameState extends State<Game>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const adultAt = 7;
  late final idle =
      AnimationController(vsync: this, duration: const Duration(seconds: 2))
        ..repeat(reverse: true);
  late final eat =
      AnimationController(vsync: this, duration: const Duration(seconds: 3))
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) say(t('Kenyang 💕', 'Full 💕'));
        });
  final sfx = AudioPlayer(), music = AudioPlayer();
  final nameField = TextEditingController();
  bool started = false;
  String message = '';

  String t(String id, String en) => p.getString('lang') == 'en' ? en : id;
  bool on(String key) => p.getBool(key) ?? true;
  int get today {
    final n = DateTime.now();
    return DateTime.utc(n.year, n.month, n.day).millisecondsSinceEpoch ~/
            86400000 +
        (p.getInt('skip') ?? 0);
  }

  String? get name => p.getString('name');
  int get day => today - (p.getInt('born') ?? today) + 1;
  int get fed => p.getInt('fed') ?? 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      playMusic();
    } else {
      music.pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    idle.dispose();
    eat.dispose();
    sfx.dispose();
    music.dispose();
    nameField.dispose();
    super.dispose();
  }

  void play(String file) {
    if (on('sound')) sfx.play(AssetSource('sfx/$file.wav'));
  }

  Future<void> playMusic() async {
    if (!started || !on('music')) return music.stop();
    await music.setReleaseMode(ReleaseMode.loop);
    await music.play(AssetSource('sfx/music.wav'), volume: .5);
  }

  void say(String text) => setState(() => message = text);

  void enter(bool value) {
    play('click');
    setState(() => started = value);
    playMusic();
  }

  Future<void> saveName() async {
    final n = nameField.text.trim();
    if (n.isEmpty) return;
    play('click');
    await p.setString('name', n);
    await p.setInt('born', today);
    setState(() {});
  }

  Future<void> feed() async {
    if (eat.isAnimating) return;
    if (p.getInt('last') == today) {
      return say(t('Masih kenyang, besok lagi ya', 'Still full, come back tomorrow'));
    }
    await p.setInt('last', today);
    await p.setInt('fed', fed + 1);
    play('eat');
    say(t('Nyam nyam…', 'Yum yum…'));
    eat.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        resizeToAvoidBottomInset: false,
        body: Stack(fit: StackFit.expand, children: [
          Image.asset(
              started && name != null ? 'assets/room.png' : 'assets/awal.png',
              fit: BoxFit.cover),
          SafeArea(
              child: !started
                  ? Align(
                      alignment: const Alignment(0, .3),
                      child: bigButton(t('Masuk', 'Enter'), Icons.login,
                          () => enter(true)))
                  : name == null
                      ? naming()
                      : home()),
        ]),
      );

  Widget bigButton(String text, IconData icon, VoidCallback onTap) =>
      FilledButton.icon(
        style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFFF8A3D),
            foregroundColor: Colors.white,
            elevation: 6,
            side: const BorderSide(color: Colors.white, width: 3),
            padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 16),
            textStyle:
                const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        onPressed: onTap,
        icon: Icon(icon, size: 28),
        label: Text(text),
      );

  Widget naming() => Center(
        child: Card(
          margin: const EdgeInsets.all(28),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(t('Kasih nama kucingmu', 'Name your cat'),
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w700)),
              TextField(
                  controller: nameField,
                  maxLength: 12,
                  textAlign: TextAlign.center),
              bigButton(t('Mulai', 'Start'), Icons.pets, saveName),
            ]),
          ),
        ),
      );

  void sheet(List<Widget> Function(BuildContext, StateSetter) children) {
    play('click');
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, update) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
                20, 0, 20, MediaQuery.of(c).viewInsets.bottom + 16),
            child: Column(
                mainAxisSize: MainAxisSize.min, children: children(c, update)),
          ),
        ),
      ),
    );
  }

  void profile() {
    var text = name!;
    sheet((c, update) => [
          TextFormField(
              initialValue: text,
              maxLength: 12,
              decoration:
                  InputDecoration(labelText: t('Nama kucing', 'Cat name')),
              onChanged: (v) => text = v),
          FilledButton(
              onPressed: () async {
                if (text.trim().isEmpty) return;
                await p.setString('name', text.trim());
                setState(() {});
                if (c.mounted) Navigator.pop(c);
              },
              child: Text(t('Simpan', 'Save'))),
        ]);
  }

  void settings() => sheet((c, update) => [
        for (final k in ['sound', 'music'])
          SwitchListTile(
            title: Text(k == 'sound' ? t('Suara', 'Sound') : t('Musik', 'Music')),
            value: on(k),
            onChanged: (v) async {
              await p.setBool(k, v);
              if (k == 'music') playMusic();
              update(() {});
            },
          ),
        ListTile(
          title: Text(t('Bahasa', 'Language')),
          trailing: Text(t('Indonesia', 'English')),
          onTap: () async {
            await p.setString('lang', t('en', 'id'));
            update(() {});
            setState(() => message = '');
          },
        ),
        ListTile(
          title: Text(t('Simpan progres dengan Google',
              'Save progress with Google')),
          subtitle: Text(t('Masih dalam pengembangan', 'Coming soon')),
          enabled: false,
        ),
        ListTile(
          title: Text(t('Keluar', 'Log out')),
          leading: const Icon(Icons.logout),
          onTap: () {
            Navigator.pop(c);
            enter(false);
          },
        ),
        TextButton(
          onPressed: () async {
            await p.setInt('skip', (p.getInt('skip') ?? 0) + 1);
            if (c.mounted) Navigator.pop(c);
            say('');
          },
          child: Text(t('Tes: lompat 1 hari', 'Test: skip 1 day')),
        ),
      ]);

  Widget roundButton(IconData icon, VoidCallback onTap) => IconButton.filled(
        style: IconButton.styleFrom(
            backgroundColor: Colors.white, fixedSize: const Size(56, 56)),
        onPressed: onTap,
        icon: Icon(icon, color: Colors.brown),
      );

  Widget home() {
    final adult = fed >= adultAt;
    final stage = adult
        ? t('Dewasa (MAX)', 'Adult (MAX)')
        : fed >= 3
            ? t('Sedang', 'Young')
            : t('Kecil', 'Kitten');
    final size =
        MediaQuery.of(context).size.width * (adult ? .92 : .42 + .06 * fed);
    return Stack(children: [
      Positioned(
        left: 12,
        right: 12,
        top: 8,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            roundButton(Icons.person, profile),
            Chip(
                label: Text('Day $day',
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800))),
            roundButton(Icons.settings, settings),
          ]),
          const SizedBox(height: 8),
          Container(
            width: 210,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$name • $stage'),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                  minHeight: 10,
                  value: (fed / adultAt).clamp(0.0, 1.0)),
              Text('EXP ${min(fed, adultAt)}/$adultAt',
                  style: const TextStyle(fontSize: 12)),
            ]),
          ),
        ]),
      ),
      Align(
        alignment: const Alignment(0, .5),
        child: GestureDetector(
          onTap: () {
            play('meow');
            say(t('Meong! 💕', 'Meow! 💕'));
          },
          child: AnimatedBuilder(
            animation: Listenable.merge([idle, eat]),
            builder: (_, __) => Transform.translate(
              offset: Offset(0,
                  eat.isAnimating ? sin(eat.value * pi * 16).abs() * 18 : 0),
              child: SizedBox(
                  width: size,
                  height: size * 1.1 * (1 + idle.value * .02),
                  child: CustomPaint(
                      painter: CatPainter(asleep: eat.isAnimating))),
            ),
          ),
        ),
      ),
      if (eat.isAnimating)
        const Align(
            alignment: Alignment(0, .64),
            child: Text('🥣', style: TextStyle(fontSize: 72))),
      Align(
        alignment: const Alignment(0, .96),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (message.isNotEmpty) Chip(label: Text(message)),
          bigButton(t('Kasih makan', 'Feed'), Icons.restaurant, feed),
        ]),
      ),
    ]);
  }
}
