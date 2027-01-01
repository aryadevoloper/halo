import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Emoji ini sementara, nanti diganti model 3D.
const pets = {'Kucing': '🐱', 'Anjing': '🐶', 'Kelinci': '🐰', 'Panda': '🐼',
  'Rubah': '🦊', 'Hamster': '🐹', 'Pinguin': '🐧', 'Naga': '🐲'};

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final prefs = await SharedPreferences.getInstance();
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'My Little World',
    theme: ThemeData(colorSchemeSeed: const Color(0xFF2E9BEF)),
    home: Splash(prefs),
  ));
}

Widget background(Widget child) => Stack(fit: StackFit.expand, children: [
      Image.asset('assets/awal.png', fit: BoxFit.cover),
      child,
    ]);

class Splash extends StatelessWidget {
  final SharedPreferences prefs;
  const Splash(this.prefs, {super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1800),
          curve: Curves.easeOut,
          builder: (context, t, child) => Opacity(
              opacity: t,
              child: Transform.scale(scale: 1.15 - 0.15 * t, child: child)),
          child: background(SafeArea(
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              const Chip(label: Text('Your Pet, Your Little World.')),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.pushReplacement(context,
                    MaterialPageRoute(builder: (_) => Home(prefs))),
                child: const Text('Mulai'),
              ),
              const SizedBox(height: 24),
            ]),
          )),
        ),
      );
}

class Home extends StatefulWidget {
  final SharedPreferences prefs;
  const Home(this.prefs, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with SingleTickerProviderStateMixin {
  late final AnimationController bounce = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);

  SharedPreferences get p => widget.prefs;
  String? get pet => p.getString('pet');
  int get fed => p.getInt('fed') ?? 0;
  int get last => p.getInt('last') ?? -99;
  int get today {
    final n = DateTime.now();
    return DateTime.utc(n.year, n.month, n.day).millisecondsSinceEpoch ~/
            86400000 +
        (p.getInt('skip') ?? 0);
  }

  int get streak => today - last > 1 ? 0 : p.getInt('streak') ?? 0;

  @override
  void dispose() {
    bounce.dispose();
    super.dispose();
  }

  Future<void> choose(String name) async {
    await p.setString('pet', name);
    await p.setInt('fed', 0);
    await p.setInt('streak', 0);
    await p.remove('last');
    setState(() {});
  }

  Future<void> feed() async {
    if (last == today) return;
    final next = streak + 1;
    final total = fed + 1;
    await p.setInt('last', today);
    await p.setInt('streak', next);
    await p.setInt('fed', total);
    setState(() {});
  }

  Future<void> newFriend() async {
    await p.setStringList(
        'friends', [...p.getStringList('friends') ?? [], pets[pet]!]);
    await p.remove('pet');
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: background(SafeArea(child: pet == null ? picker() : care())),
      );

  Widget picker() => Column(children: [
        const SizedBox(height: 16),
        const Chip(label: Text('Pilih peliharaanmu')),
        Expanded(
          child: GridView.count(
            crossAxisCount: 2,
            padding: const EdgeInsets.all(16),
            children: [
              for (final e in pets.entries)
                Card(
                  child: InkWell(
                    onTap: () => choose(e.key),
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(e.value, style: const TextStyle(fontSize: 64)),
                          Text(e.key),
                        ]),
                  ),
                ),
            ],
          ),
        ),
      ]);

  Widget care() {
    final adult = fed >= 7;
    final stage = adult ? 'Besar' : fed >= 3 ? 'Remaja' : 'Bayi';
    final size = adult ? 170.0 : fed >= 3 ? 125.0 : 85.0;
    final done = last == today;
    final friends = (p.getStringList('friends') ?? []).join(' ');
    return Column(children: [
      const SizedBox(height: 12),
      Chip(label: Text('🔥 $streak hari   •   $pet $stage')),
      if (friends.isNotEmpty) Text(friends, style: const TextStyle(fontSize: 32)),
      const Spacer(),
      if (adult) const Text('👑', style: TextStyle(fontSize: 48)),
      AnimatedBuilder(
        animation: bounce,
        builder: (_, child) => Transform.translate(
            offset: Offset(0, -18 * bounce.value), child: child),
        child: Text(pets[pet]!, style: TextStyle(fontSize: size)),
      ),
      const SizedBox(height: 16),
      Card(
        margin: const EdgeInsets.all(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            LinearProgressIndicator(value: (fed / 7).clamp(0.0, 1.0)),
            const SizedBox(height: 8),
            Text(adult
                ? 'Sudah besar! Dapat mahkota dan boleh tambah teman baru.'
                : 'Sudah diberi makan $fed dari 7 hari sampai besar'),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: done ? null : feed,
              child: Text(done ? 'Sudah kenyang hari ini' : '🍖 Kasih makan'),
            ),
            if (adult)
              OutlinedButton(
                  onPressed: newFriend, child: const Text('Tambah teman baru')),
            // Hanya untuk uji coba, hapus sebelum rilis.
            TextButton(
              onPressed: () async {
                await p.setInt('skip', (p.getInt('skip') ?? 0) + 1);
                setState(() {});
              },
              child: const Text('Tes: lompat 1 hari'),
            ),
          ]),
        ),
      ),
    ]);
  }
}
