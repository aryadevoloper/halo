import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'art.dart';

late SharedPreferences p;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  p = await SharedPreferences.getInstance();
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

class _GameState extends State<Game> with TickerProviderStateMixin {
  static const adultAt = 7; // jumlah makan sampai dewasa
  late final idle =
      AnimationController(vsync: this, duration: const Duration(seconds: 2))
        ..repeat(reverse: true);
  late final eat =
      AnimationController(vsync: this, duration: const Duration(seconds: 3))
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) say('Kenyang 💕');
        });
  final nameField = TextEditingController();
  bool started = false;
  String message = '';

  int get today {
    final n = DateTime.now();
    return DateTime.utc(n.year, n.month, n.day).millisecondsSinceEpoch ~/
            86400000 +
        (p.getInt('skip') ?? 0);
  }

  String? get name => p.getString('name');
  int get born => p.getInt('born') ?? today;
  int get day => today - born + 1;
  int get fed => p.getInt('fed') ?? 0;
  bool get egg => day <= 1;
  bool get full => p.getInt('last') == today;

  @override
  void dispose() {
    idle.dispose();
    eat.dispose();
    nameField.dispose();
    super.dispose();
  }

  void say(String text) => setState(() => message = text);

  Future<void> saveName() async {
    if (nameField.text.trim().isEmpty) return;
    await p.setString('name', nameField.text.trim());
    await p.setInt('born', today);
    setState(() {});
  }

  Future<void> feed() async {
    if (full || eat.isAnimating) return say('Masih kenyang, besok lagi ya');
    await p.setInt('last', today);
    await p.setInt('fed', fed + 1);
    say('Nyam nyam…');
    eat.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        resizeToAvoidBottomInset: false,
        body: Stack(fit: StackFit.expand, children: [
          Image.asset(started && name != null ? 'assets/room.png' : 'assets/awal.png',
              fit: BoxFit.cover),
          SafeArea(
              child: !started
                  ? Align(
                      alignment: const Alignment(0, .25),
                      child: bigButton('Mulai', Icons.play_arrow_rounded,
                          () => setState(() => started = true)))
                  : name == null
                      ? naming()
                      : home()),
        ]),
      );

  Widget bigButton(String text, IconData icon, VoidCallback? onTap) =>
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
              const Text('Kasih nama kucingmu',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              const Text('Nama tidak bisa diganti'),
              TextField(
                  controller: nameField,
                  maxLength: 12,
                  textAlign: TextAlign.center),
              bigButton('Simpan', Icons.pets, saveName),
            ]),
          ),
        ),
      );

  void profile() => showModalBottomSheet(
        context: context,
        showDragHandle: true,
        builder: (_) => StatefulBuilder(
          builder: (_, update) => SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(name!, style: const TextStyle(fontSize: 24)),
              const Text('Pilih ikon profil'),
              Wrap(children: [
                for (final e in ['🐱', '😺', '😻', '🐾', '👑'])
                  IconButton(
                    isSelected: (p.getString('avatar') ?? '🐱') == e,
                    onPressed: () async {
                      await p.setString('avatar', e);
                      update(() {});
                      setState(() {});
                    },
                    icon: Text(e, style: const TextStyle(fontSize: 28)),
                  ),
              ]),
              const SizedBox(height: 16),
            ]),
          ),
        ),
      );

  void settings() => showModalBottomSheet(
        context: context,
        showDragHandle: true,
        builder: (sheet) => StatefulBuilder(
          builder: (_, update) => SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final k in const {'sound': 'Suara', 'music': 'Musik'}.entries)
                SwitchListTile(
                  title: Text(k.value),
                  value: p.getBool(k.key) ?? true,
                  onChanged: (v) async {
                    await p.setBool(k.key, v);
                    update(() {});
                  },
                ),
              TextButton(
                onPressed: () async {
                  await p.setInt('skip', (p.getInt('skip') ?? 0) + 1);
                  if (sheet.mounted) Navigator.pop(sheet);
                  say('');
                },
                child: const Text('Tes: lompat 1 hari'),
              ),
            ]),
          ),
        ),
      );

  Widget roundButton(Widget icon, VoidCallback onTap) => IconButton.filled(
        style: IconButton.styleFrom(
            backgroundColor: Colors.white, fixedSize: const Size(56, 56)),
        onPressed: onTap,
        icon: icon,
      );

  Widget home() {
    final adult = fed >= adultAt;
    final stage = egg
        ? 'Telur'
        : adult
            ? 'Dewasa (MAX)'
            : fed >= 3
                ? 'Sedang' : 'Kecil';
    final width = MediaQuery.of(context).size.width;
    final size = width * (adult ? .92 : .42 + .06 * fed);
    return Stack(children: [
      Positioned(
        left: 12,
        right: 12,
        top: 8,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            roundButton(
                Text(p.getString('avatar') ?? '🐱',
                    style: const TextStyle(fontSize: 26)),
                profile),
            Chip(
                label: Text('Day $day',
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800))),
            roundButton(
                const Icon(Icons.settings, color: Colors.brown), settings),
          ]),
          const SizedBox(height: 8),
          Container(
            width: 210,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$name • $stage'),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                  minHeight: 10,
                  borderRadius: BorderRadius.circular(10),
                  value: egg ? 0 : (fed / adultAt).clamp(0.0, 1.0)),
              Text(
                  egg
                      ? 'Menetas besok'
                      : 'EXP ${min(fed, adultAt)}/$adultAt',
                  style: const TextStyle(fontSize: 12)),
            ]),
          ),
        ]),
      ),
      Align(
        alignment: const Alignment(0, .5),
        child: GestureDetector(
          onTap: () => say(egg ? 'Krek… krek…' : 'Meong! 💕'),
          child: AnimatedBuilder(
            animation: Listenable.merge([idle, eat]),
            builder: (_, __) {
              final chew =
                  eat.isAnimating ? sin(eat.value * pi * 16).abs() * 18 : 0.0;
              return Transform.translate(
                offset: Offset(0, chew),
                child: egg
                    ? Transform.rotate(
                        angle: (idle.value - .5) * .15,
                        child: const SizedBox(
                            width: 170,
                            height: 215,
                            child: CustomPaint(painter: EggPainter())))
                    : SizedBox(
                        width: size,
                        height: size * 1.1 * (1 + idle.value * .02),
                        child: CustomPaint(
                            painter: CatPainter(asleep: eat.isAnimating))),
              );
            },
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
          if (!egg) bigButton('Kasih makan', Icons.restaurant, feed),
        ]),
      ),
    ]);
  }
}
