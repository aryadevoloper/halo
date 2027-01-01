import 'dart:math';
import 'dart:convert';
import 'package:image_picker/image_picker.dart';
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

const cream = Color(0xFFFFF3DC), orange = Color(0xFFF39A45), brown = Color(0xFF7A3E10);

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

  void startMenu() {
    play('click');
    showDialog(
      context: context,
      builder: (c) => SimpleDialog(
        backgroundColor: cream,
        contentPadding: const EdgeInsets.all(20),
        children: [
          if (name != null) ...[
            pillButton(t('Lanjutkan', 'Continue'), Icons.play_arrow_rounded, () {
              Navigator.pop(c);
              enter(true);
            }),
            const SizedBox(height: 12),
          ],
          pillButton(t('Mulai baru', 'New game'), Icons.pets, () {
            Navigator.pop(c);
            newGame();
          }),
          const SizedBox(height: 12),
          pillButton(t('Lanjut pakai Google', 'Continue with Google'),
              Icons.cloud, () {
            Navigator.pop(c);
            showDialog(
                context: context,
                builder: (_) => AlertDialog(
                    title: Text(t('Masa pengembangan', 'Under development')),
                    content: Text(t('Server belum ada. Progres disimpan di HP ini dulu.',
                        'No server yet. Progress is saved on this phone.'))));
          }),
        ],
      ),
    );
  }

  Future<void> newGame() async {
    if (name != null) {
      final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
                title: Text(t('Mulai dari awal?', 'Start over?')),
                content: Text(t('Kucing $name dan progresnya akan dihapus.',
                    '$name and all progress will be deleted.')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: Text(t('Batal', 'Cancel'))),
                  FilledButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: Text(t('Hapus', 'Delete'))),
                ],
              ));
      if (ok != true) return;
      for (final k in ['name', 'born', 'fed', 'last', 'skip', 'tutor', 'photo']) {
        await p.remove(k);
      }
      nameField.clear();
    }
    enter(true);
  }

  Future<void> pickPhoto() async {
    final file = await ImagePicker()
        .pickImage(source: ImageSource.gallery, maxWidth: 256, imageQuality: 80);
    if (file == null) return;
    await p.setString('photo', base64Encode(await file.readAsBytes()));
    if (mounted) setState(() {});
  }

  Widget avatar(double radius) {
    final photo = p.getString('photo');
    return CircleAvatar(
      radius: radius,
      backgroundColor: cream,
      backgroundImage: photo == null ? null : MemoryImage(base64Decode(photo)),
      child: photo == null
          ? Icon(Icons.person, color: brown, size: radius * 1.3)
          : null,
    );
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
        body: !started
            ? menu()
            : Stack(fit: StackFit.expand, children: [
                Image.asset('assets/room.jpg', fit: BoxFit.cover),
                SafeArea(child: name == null ? naming() : home()),
              ]),
      );

  // Tombol "Mulai" sudah ada di gambar; area sentuh diletakkan tepat di atasnya.
  Widget menu() => SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: 941,
            height: 1672,
            child: Stack(children: [
              Image.asset('assets/menu.jpg', width: 941, height: 1672),
              Positioned(
                left: 200,
                top: 1305,
                width: 545,
                height: 225,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                      borderRadius: BorderRadius.circular(110),
                      onTap: startMenu),
                ),
              ),
            ]),
          ),
        ),
      );

  BoxDecoration pill([Color color = cream]) => BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: orange, width: 3),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 3))
        ],
      );

  Widget label(String text, double size, [Color color = brown]) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(text,
            maxLines: 1,
            style: TextStyle(
                fontSize: size, fontWeight: FontWeight.w900, color: color)),
      );

  Widget pillButton(String text, IconData icon, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          height: 58,
          width: 260,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: pill(const Color(0xFFFF8A2A)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: Colors.white),
            const SizedBox(width: 8),
            Flexible(child: label(text, 20, Colors.white)),
          ]),
        ),
      );

  // Bar dengan teks di dalamnya.
  Widget bar(double value, String text, double height) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: SizedBox(
          height: height,
          child: Stack(fit: StackFit.expand, children: [
            LinearProgressIndicator(
                value: value,
                color: const Color(0xFFFF9F2E),
                backgroundColor: brown),
            Center(child: label(text, height * .6, Colors.white)),
          ]),
        ),
      );

  Widget naming() => Center(
        child: Container(
          margin: const EdgeInsets.all(28),
          padding: const EdgeInsets.all(22),
          decoration: pill(),
          child: Material(
            color: Colors.transparent,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              label(t('Kasih nama kucingmu', 'Name your cat'), 20),
              TextField(
                  controller: nameField,
                  maxLength: 10,
                  textAlign: TextAlign.center),
              pillButton(t('Simpan', 'Save'), Icons.pets, saveName),
            ]),
          ),
        ),
      );

  void sheet(List<Widget> Function(BuildContext, StateSetter) children) {
    play('click');
    showModalBottomSheet(
      context: context,
      backgroundColor: cream,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, update) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
              20, 0, 20, MediaQuery.of(c).viewInsets.bottom + 24),
          child: Column(
              mainAxisSize: MainAxisSize.min, children: children(c, update)),
        ),
      ),
    );
  }

  void profile() {
    var text = name!;
    sheet((c, update) => [
          GestureDetector(
              onTap: () async {
                await pickPhoto();
                if (c.mounted) update(() {});
              },
              child: avatar(44)),
          Text(t('Ketuk untuk ganti foto', 'Tap to change photo')),
          TextFormField(
              initialValue: text,
              maxLength: 10,
              decoration:
                  InputDecoration(labelText: t('Nama kucing', 'Cat name')),
              onChanged: (v) => text = v),
          pillButton(t('Simpan', 'Save'), Icons.check, () async {
            if (text.trim().isEmpty) return;
            await p.setString('name', text.trim());
            setState(() {});
            if (c.mounted) Navigator.pop(c);
          }),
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

  Widget home() {
    final adult = fed >= adultAt;
    final stage = adult
        ? t('Dewasa (MAX)', 'Adult (MAX)')
        : fed >= 3
            ? t('Sedang', 'Young')
            : t('Kecil', 'Kitten');
    final size =
        MediaQuery.of(context).size.width * (adult ? .92 : .42 + .06 * fed);
    final step = p.getInt('tutor') ?? 0;
    final steps = [
      t('Ketuk kucingmu biar dia mengeong.', 'Tap your cat to hear it meow.'),
      t('Kasih makan 1x sehari buat dapat XP.', 'Feed once a day to earn XP.'),
      t('7 XP bikin kucingmu dewasa.', '7 XP makes your cat an adult.'),
    ];
    return Stack(children: [
      Positioned(
        left: 10,
        right: 10,
        top: 8,
        child: Row(children: [
          Expanded(
            flex: 5,
            child: GestureDetector(
              onTap: profile,
              child: Container(
                height: 62,
                padding: const EdgeInsets.fromLTRB(2, 2, 10, 2),
                decoration: pill(),
                child: Row(children: [
                  avatar(25),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                              height: 18,
                              child: label('$name • $stage', 12)),
                          bar(min(fed / adultAt, 1.0),
                              'XP ${min(fed, adultAt)}/$adultAt', 22),
                        ]),
                  ),
                ]),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: pill(),
              child: Center(child: label('🐾 Day $day', 18)),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: settings,
            child: Container(
                width: 52,
                height: 52,
                decoration: pill(),
                child: const Icon(Icons.settings, color: brown, size: 30)),
          ),
        ]),
      ),
      Align(
        alignment: const Alignment(0, .48),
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
      Positioned(
        left: 30,
        right: 30,
        bottom: 12,
        child: Column(children: [
          if (message.isNotEmpty) Chip(label: Text(message)),
          pillButton(t('Kasih makan', 'Feed'), Icons.restaurant, feed),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: pill(),
            child: AnimatedBuilder(
              animation: eat,
              builder: (_, __) => eat.isAnimating
                  ? bar(eat.value, t('Sedang makan…', 'Eating…'), 30)
                  : bar(min(fed / adultAt, 1.0),
                      '🐾 XP ${min(fed, adultAt)}/$adultAt', 30),
            ),
          ),
        ]),
      ),
      if (step < steps.length)
        Positioned.fill(
          child: Container(
            color: Colors.black45,
            alignment: Alignment.center,
            padding: const EdgeInsets.all(28),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: pill(),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${step + 1}/${steps.length}'),
                Text(steps[step],
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 18, color: brown)),
                const SizedBox(height: 12),
                pillButton(t('Lanjut', 'Next'), Icons.arrow_forward, () async {
                  play('click');
                  await p.setInt('tutor', step + 1);
                  setState(() {});
                }),
              ]),
            ),
          ),
        ),
    ]);
  }
}
