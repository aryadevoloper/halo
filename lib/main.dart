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

class _GameState extends State<Game> with SingleTickerProviderStateMixin {
  late final anim =
      AnimationController(vsync: this, duration: const Duration(seconds: 10))
        ..repeat();
  final nameField = TextEditingController();
  String screen = 'start';
  String room = 'room';
  String message = '';
  Offset bed = const Offset(-.5, .45);

  int get today {
    final n = DateTime.now();
    return DateTime.utc(n.year, n.month, n.day).millisecondsSinceEpoch ~/
            86400000 +
        (p.getInt('skip') ?? 0);
  }

  int get fed => p.getInt('fed') ?? 0;
  int get last => p.getInt('last') ?? -9;
  int get streak => today - last > 1 ? 0 : p.getInt('streak') ?? 0;
  bool get hatched => today > (p.getInt('born') ?? today);

  @override
  void dispose() {
    anim.dispose();
    nameField.dispose();
    super.dispose();
  }

  void go(String s) => setState(() => screen = s);

  Future<void> saveName() async {
    final name = nameField.text.trim();
    if (name.isEmpty) return;
    await p.setString('name', name);
    await p.setInt('born', today);
    go('pet');
  }

  Future<void> feed() async {
    if (last == today) {
      setState(() => message = 'Masih kenyang!');
      return;
    }
    final s = streak + 1, f = fed + 1;
    await p.setInt('last', today);
    await p.setInt('streak', s);
    await p.setInt('fed', f);
    setState(() => message = 'Nyam nyam 🐟');
  }

  @override
  Widget build(BuildContext context) {
    final egg = screen == 'pet' && !hatched;
    final bg = screen == 'pet' ? (egg ? 'nest' : room) : 'awal';
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(fit: StackFit.expand, children: [
        Image.asset('assets/$bg.png', fit: BoxFit.cover),
        SafeArea(
            child: screen == 'start'
                ? start()
                : screen == 'pick'
                    ? pick()
                    : screen == 'name'
                        ? naming()
                        : egg
                            ? eggView()
                            : petView()),
      ]),
    );
  }

  Widget start() => Align(
        alignment: const Alignment(0, .25),
        child: FilledButton(
          onPressed: () => go(p.getString('name') == null ? 'pick' : 'pet'),
          child: const Padding(
              padding: EdgeInsets.all(12),
              child: Text('Mulai', style: TextStyle(fontSize: 24))),
        ),
      );

  Widget panel(List<Widget> children) => Center(
        child: Card(
          margin: const EdgeInsets.all(24),
          child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(mainAxisSize: MainAxisSize.min, children: children)),
        ),
      );

  Widget pick() => panel([
        const Text('Pilih hewan', style: TextStyle(fontSize: 20)),
        const SizedBox(
            width: 140, height: 154, child: CustomPaint(painter: CatPainter())),
        FilledButton(
            onPressed: () => go('name'), child: const Text('Kucing')),
        const Text('Hewan lain segera hadir 🔒'),
      ]);

  Widget naming() => panel([
        const Text('Kasih nama kucingmu'),
        TextField(
            controller: nameField,
            maxLength: 12,
            textAlign: TextAlign.center,
            onSubmitted: (_) => saveName()),
        FilledButton(onPressed: saveName, child: const Text('Simpan')),
      ]);

  Widget testButton() => TextButton(
        style: TextButton.styleFrom(backgroundColor: Colors.white70),
        onPressed: () async {
          await p.setInt('skip', (p.getInt('skip') ?? 0) + 1);
          setState(() => message = '');
        },
        child: const Text('Tes: lompat 1 hari'),
      );

  Widget eggView() => Stack(children: [
        Align(
          alignment: const Alignment(0, .08),
          child: AnimatedBuilder(
            animation: anim,
            builder: (_, __) => Transform.rotate(
              angle: sin(anim.value * pi * 20) * .07,
              alignment: Alignment.bottomCenter,
              child: const SizedBox(
                  width: 150,
                  height: 190,
                  child: CustomPaint(painter: EggPainter())),
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Chip(label: Text('Telur ${p.getString('name')} menetas besok')),
            testButton(),
          ]),
        ),
      ]);

  Widget petView() {
    final size = fed >= 7 ? 220.0 : fed >= 3 ? 175.0 : 130.0;
    final stage = fed >= 7 ? 'Dewasa' : fed >= 3 ? 'Sedang' : 'Kecil';
    final sleeping = room == 'night';
    return Stack(children: [
      Align(
        alignment: Alignment.topCenter,
        child: Chip(
            label: Text('${p.getString('name')} • $stage • 🔥 $streak')),
      ),
      if (sleeping)
        Align(
          alignment: Alignment(bed.dx, bed.dy),
          child: GestureDetector(
            onPanUpdate: (d) {
              final s = MediaQuery.of(context).size;
              setState(() => bed = Offset(
                  (bed.dx + d.delta.dx * 3 / s.width).clamp(-1.0, 1.0),
                  (bed.dy + d.delta.dy * 2 / s.height).clamp(.1, .65)));
            },
            child: const SizedBox(
                width: 240,
                height: 120,
                child: CustomPaint(painter: BedPainter())),
          ),
        ),
      AnimatedBuilder(
        animation: anim,
        builder: (_, __) {
          final t = anim.value;
          // 0-0.5 jalan bolak-balik, 0.5-1 duduk
          final walking = room == 'room' && t < .5;
          final x = sleeping
              ? bed.dx
              : walking
                  ? sin(t * 4 * pi) * .8
                  : 0.0;
          final hop = walking ? sin(t * 120).abs() * 8 : sin(t * 20 * pi) * 2;
          return Align(
            alignment: Alignment(x, sleeping ? bed.dy - .08 : .45),
            child: GestureDetector(
              onTap: () => setState(() => message = 'Meong! 💕'),
              child: Transform.translate(
                offset: Offset(0, -hop),
                child: SizedBox(
                  width: size,
                  height: size * 1.1,
                  child: CustomPaint(painter: CatPainter(asleep: sleeping)),
                ),
              ),
            ),
          );
        },
      ),
      if (room == 'bath')
        const Align(
          alignment: Alignment(0, .6),
          child: IgnorePointer(
            child: SizedBox(
                width: 270, height: 150, child: CustomPaint(painter: TubPainter())),
          ),
        ),
      Align(
        alignment: Alignment.bottomCenter,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (message.isNotEmpty) Chip(label: Text(message)),
          Wrap(spacing: 6, alignment: WrapAlignment.center, children: [
            for (final r in const [
              ['room', 'Main'],
              ['bath', 'Mandi'],
              ['night', 'Tidur']
            ])
              FilledButton.tonal(
                onPressed: () => setState(() {
                  room = r[0];
                  message = r[0] == 'bath'
                      ? 'Byur! Wangi 🫧'
                      : r[0] == 'night'
                          ? 'Zzz… geser kasurnya'
                          : '';
                }),
                child: Text(r[1]),
              ),
            FilledButton(onPressed: feed, child: const Text('Makan')),
          ]),
          testButton(),
        ]),
      ),
    ]);
  }
}
