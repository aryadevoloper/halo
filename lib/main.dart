import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:audioplayers/audioplayers.dart';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:sensors_plus/sensors_plus.dart';

const server = 'ws://160.236.68.170:10613';
const cyan = Color(0xFF35F2E0), pink = Color(0xFFFF3D81), navy = Color(0xFF14123A);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await AudioPlayer.global.setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build());
  runApp(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: const Welcome()));
}

class Welcome extends StatefulWidget {
  const Welcome({super.key});
  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  final name = TextEditingController();
  bool allowed = false;

  Future<void> ask() async {
    final r = await [Permission.camera, Permission.locationWhenInUse].request();
    if (r.values.every((x) => x.isGranted)) {
      setState(() => allowed = true);
    } else {
      await openAppSettings();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: navy,
      body: SafeArea(
          child: ListView(padding: const EdgeInsets.all(28), children: [
        const SizedBox(height: 60),
        const Icon(Icons.gps_fixed, size: 96, color: cyan),
        const SizedBox(height: 24),
        if (!allowed) ...[
          const Text('Izinkan kamera dan lokasi untuk bermain.', textAlign: TextAlign.center),
          const SizedBox(height: 20),
          big('Izinkan', cyan, ask),
        ] else ...[
          TextField(controller: name, maxLength: 14, decoration: const InputDecoration(labelText: 'Nama kamu')),
          big('Lanjut', cyan, () {
            final n = name.text.trim();
            if (n.isEmpty) return;
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => Menu(n)));
          }),
        ],
      ])));
}

final _players = <String, AudioPlayer>{};
Future<void> sfx(String n, [double v = 1]) async {
  final p = _players.putIfAbsent(n, AudioPlayer.new);
  await p.stop();
  await p.play(AssetSource('$n.ogg'), volume: v);
}

Future<ui.Image> loadImage(String n) async =>
    decodeImageFromList((await rootBundle.load('assets/$n.png')).buffer.asUint8List());

Widget big(String text, Color c, VoidCallback f) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: FilledButton(
        style: FilledButton.styleFrom(backgroundColor: c, foregroundColor: navy, minimumSize: const Size.fromHeight(58)),
        onPressed: () {
          sfx('klik');
          f();
        },
        child: Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))));

class Menu extends StatelessWidget {
  final String name;
  const Menu(this.name, {super.key});

  void play(BuildContext context, String? room) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => Game(room, name)));

  void friends(BuildContext context) {
    final code = TextEditingController(text: List.generate(4, (_) => 'ABCDEFGHJKLMNP'[Random().nextInt(14)]).join());
    showDialog(
        context: context,
        builder: (d) => AlertDialog(
              title: const Text('Kode room'),
              content: TextField(controller: code, maxLength: 4),
              actions: [
                FilledButton(
                    onPressed: () {
                      Navigator.pop(d);
                      play(context, code.text.toUpperCase());
                    },
                    child: const Text('Masuk')),
              ],
            ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: navy,
      body: SafeArea(
          child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('Halo, $name', style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
                big('Solo lawan drone', cyan, () => play(context, null)),
                big('Main bareng teman (1v1)', pink, () => friends(context)),
              ]))));
}

class Drone {
  double yaw, pitch, age = 0, shot = 0;
  int hp = 2;
  Drone(this.yaw, this.pitch);
}

class Game extends StatefulWidget {
  final String? room;
  final String name;
  const Game(this.room, this.name, {super.key});
  @override
  State<Game> createState() => _GameState();
}

class _GameState extends State<Game> {
  final rng = Random();
  final detector = PoseDetector(options: PoseDetectorOptions());
  CameraController? cam;
  WebSocket? ws;
  StreamSubscription? gyro;
  Timer? loop;
  DateTime last = DateTime.now(), seen = DateTime(2000);
  double yaw = 0, pitch = 0, time = 180, flash = 0, hurt = 0;
  int hp = 500, foe = 500, ammo = 17, kills = 0;
  bool reloading = false, aim = false, playing = false, busy = false, host = false;
  String status = '';
  String? result;
  List players = [];
  final drones = <Drone>[];
  final hum = AudioPlayer();
  final booms = <Drone>[];
  ui.Image? gunImg, aimImg, droneImg;
  double clock = 0, reloadT = 0, aimT = 0;

  bool get online => widget.room != null;

  @override
  void initState() {
    super.initState();
    startCamera();
    loadImages();
    online ? connect() : start();
    gyro = gyroscopeEventStream(samplingPeriod: SensorInterval.gameInterval).listen((e) {
      final now = DateTime.now();
      final dt = min(now.difference(last).inMicroseconds / 1e6, .1);
      last = now;
      yaw += e.y * dt;
      pitch += e.x * dt;
    }, onError: (_) => status = 'HP ini tidak punya giroskop');
    loop = Timer.periodic(const Duration(milliseconds: 33), tick);
  }

  Future<void> loadImages() async {
    gunImg = await loadImage('gun');
    aimImg = await loadImage('gun_aim');
    droneImg = await loadImage('drone');
    await hum.setReleaseMode(ReleaseMode.loop);
    if (mounted && !online) await hum.play(AssetSource('drone_terbang.ogg'), volume: .25);
  }

  Future<void> startCamera() async {
    try {
      final list = await availableCameras();
      final c = CameraController(list.firstWhere((x) => x.lensDirection == CameraLensDirection.back),
          ResolutionPreset.medium, enableAudio: false, imageFormatGroup: ImageFormatGroup.nv21);
      await c.initialize();
      if (!mounted) return c.dispose();
      setState(() => cam = c);
      if (online) await c.startImageStream(detect);
    } catch (_) {
      status = 'Kamera gagal dibuka';
    }
  }

  // Mencatat kapan terakhir ada orang tepat di tengah bidikan.
  Future<void> detect(CameraImage img) async {
    if (busy || !playing) return;
    busy = true;
    try {
      final poses = await detector.processImage(InputImage.fromBytes(
          bytes: img.planes.first.bytes,
          metadata: InputImageMetadata(
              size: Size(img.width.toDouble(), img.height.toDouble()),
              rotation: InputImageRotationValue.fromRawValue(cam!.description.sensorOrientation)!,
              format: InputImageFormat.nv21,
              bytesPerRow: img.planes.first.bytesPerRow)));
      // Gambar diputar 90 derajat: lebar = img.height.
      final cx = img.height / 2, cy = img.width / 2;
      for (final p in poses) {
        final pts = [PoseLandmarkType.leftShoulder, PoseLandmarkType.rightShoulder, PoseLandmarkType.leftHip, PoseLandmarkType.rightHip, PoseLandmarkType.nose]
            .map((t) => p.landmarks[t])
            .whereType<PoseLandmark>()
            .where((l) => l.likelihood > .6)
            .toList();
        if (pts.length < 2) continue;
        final xs = pts.map((l) => l.x), ys = pts.map((l) => l.y);
        if (cx > xs.reduce(min) - 15 && cx < xs.reduce(max) + 15 && cy > ys.reduce(min) - 30 && cy < ys.reduce(max) + 30) {
          seen = DateTime.now();
        }
      }
    } catch (_) {}
    busy = false;
  }

  Future<void> connect() async {
    status = 'Menghubungkan…';
    try {
      final s = await WebSocket.connect(server).timeout(const Duration(seconds: 6));
      if (!mounted) {
        s.close();
        return;
      }
      ws = s;
      s.listen((d) {
        final m = jsonDecode(d);
        if (!mounted) return;
        setState(() {
          if (m['t'] == 'lobby') {
            players = m['players'];
            host = m['host'];
            status = '';
          } else if (m['t'] == 'go') {
            start();
          } else if (m['t'] == 'hp') {
            if (m['me'] < hp) damaged();
            hp = m['me'];
            foe = m['foe'];
          } else if (m['t'] == 'end') {
            finish(m['win'] ? 'Kamu menang' : 'Kamu kalah');
          } else if (m['t'] == 'left') {
            playing = false;
            result = null;
          } else if (m['t'] == 'full') {
            status = 'Room penuh';
          }
        });
      }, onError: (_) {}, onDone: () {
        if (mounted) setState(() => status = 'Server terputus');
      });
      send({'t': 'join', 'room': widget.room, 'name': widget.name});
    } catch (_) {
      if (mounted) setState(() => status = 'Server tidak bisa dihubungi');
    }
  }

  void send(Map m) => ws?.add(jsonEncode(m));

  Drone spawn() => Drone(yaw + rng.nextDouble() * 2.4 - 1.2, pitch + rng.nextDouble() * .8 - .4);

  void start() {
    playing = true;
    result = null;
    time = 180;
    booms.clear();
    if (!online) hum.resume();
    sfx('klik');
    hp = foe = 500;
    ammo = 17;
    kills = 0;
    drones.clear();
    if (!online) drones.addAll(List.generate(4, (_) => spawn()));
  }

  void finish(String text) {
    playing = false;
    result = text;
    hum.pause();
    sfx(text == 'Kamu kalah' || text == 'Kamu tumbang' ? 'kalah' : 'menang');
  }

  void damaged() {
    hurt = .3;
    sfx('kena');
    HapticFeedback.heavyImpact();
  }

  void tick(Timer _) {
    if (!mounted) return;
    setState(() {
      clock += .033;
      aimT += ((aim ? 1 : 0) - aimT) * .3;
      if (reloading) reloadT = min(1, reloadT + .033 / 1.4);
      for (final b in booms) {
        b.age += .033;
      }
      booms.removeWhere((b) => b.age > .5);
      if (!playing) return;
      flash = max(0, flash - .033);
      hurt = max(0, hurt - .033);
      if (online) return;
      time -= .033;
      for (var i = 0; i < drones.length; i++) {
        final d = drones[i];
        d.age += .033;
        d.shot += .033;
        d.yaw += sin(d.age * 2 + i) * .008;
        if (d.shot > 3.5) {
          d.shot = 0;
          hp = max(0, hp - 20);
          sfx('drone_tembak', .6);
          damaged();
        }
      }
      if (hp == 0) {
        finish('Kamu tumbang');
      } else if (time <= 0) {
        finish('Kamu bertahan');
      }
    });
  }

  double off(Drone d) {
    final dy = atan2(sin(d.yaw - yaw), cos(d.yaw - yaw)), dp = d.pitch - pitch;
    return sqrt(dy * dy + dp * dp);
  }

  bool get locked => DateTime.now().difference(seen).inMilliseconds < 350;

  void fire() {
    if (!playing || reloading) return;
    if (ammo == 0) {
      sfx('peluru_habis');
      return reload();
    }
    sfx('tembak');
    ammo--;
    flash = .12;
    HapticFeedback.lightImpact();
    if (online) {
      if (locked) send({'t': 'hit'});
      return;
    }
    for (var i = 0; i < drones.length; i++) {
      if (off(drones[i]) < .11) {
        if (--drones[i].hp == 0) {
          kills++;
          booms.add(Drone(drones[i].yaw, drones[i].pitch));
          sfx('drone_hancur');
          drones[i] = spawn();
        }
        break;
      }
    }
  }

  void reload() {
    if (reloading || ammo == 17) return;
    reloading = true;
    reloadT = 0;
    sfx('reload');
    Future.delayed(const Duration(milliseconds: 1400), () {
      ammo = 17;
      reloading = false;
    });
  }

  void zoom() {
    aim = !aim;
    cam?.setZoomLevel(aim ? 2 : 1);
  }

  @override
  void dispose() {
    loop?.cancel();
    gyro?.cancel();
    cam?.dispose();
    detector.close();
    hum.dispose();
    ws?.close();
    super.dispose();
  }

  Widget label(String s, [double size = 20, Color c = Colors.white]) => Text(s,
      style: TextStyle(fontSize: size, color: c, fontWeight: FontWeight.w800, shadows: const [Shadow(blurRadius: 6, color: Colors.black)]));

  Widget round(String s, Color c, VoidCallback f, [double size = 76]) => GestureDetector(
      onTapDown: (_) => f(),
      child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: c.withAlpha(90), border: Border.all(color: c, width: 3)),
          child: label(s, 14)));

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: navy,
      body: Stack(fit: StackFit.expand, children: [
        if (cam != null) Center(child: CameraPreview(cam!)),
        CustomPaint(painter: Scene(drones, booms, droneImg, yaw, pitch, aim ? 2.2 : 1.1)),
        if (gunImg != null && aimImg != null)
          CustomPaint(painter: Gun(gunImg!, aimImg!, aimT, flash, reloading ? sin(pi * reloadT) : 0, clock)),
        if (hurt > 0) Container(color: pink.withAlpha(80)),
        SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    label('Darah $hp', 20, cyan),
                    label(online ? '1v1' : '${max(0, time).ceil()} dtk'),
                    label(online ? 'Lawan $foe' : 'Drone $kills', 20, pink),
                  ]),
                  LinearProgressIndicator(value: hp / 500, color: cyan, minHeight: 8),
                  label(status, 14, pink),
                  if (online && locked) label('Lawan terkunci', 16, pink),
                  const Spacer(),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Column(children: [
                      round(aim ? 'Lepas' : 'Bidik', cyan, zoom),
                    ]),
                    Column(children: [
                      label(reloading ? 'Mengisi…' : '$ammo/17'),
                      const SizedBox(height: 12),
                      round('Isi', Colors.white, reload, 60),
                      const SizedBox(height: 16),
                      round('Tembak', pink, fire, 96),
                    ]),
                  ]),
                ]))),
        if (!playing)
          Container(
              color: navy.withAlpha(235),
              padding: const EdgeInsets.all(32),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                label(result ?? 'Room ${widget.room}', 34, cyan),
                if (online) label(players.join('  vs  '), 18),
                label(status, 14, pink),
                if (online && host && players.length == 2) big('Mulai', pink, () => send({'t': 'start'})),
                if (online && (!host || players.length < 2)) label(players.length < 2 ? 'Menunggu teman' : 'Menunggu host', 16),
                if (!online) big('Main lagi', cyan, start),
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Ke menu')),
              ])),
      ]));
}

class Scene extends CustomPainter {
  final List<Drone> drones, booms;
  final ui.Image? img;
  final double yaw, pitch, zoom;
  Scene(this.drones, this.booms, this.img, this.yaw, this.pitch, this.zoom);

  @override
  void paint(Canvas c, Size s) {
    final mid = s.center(Offset.zero);
    final f = s.width * zoom;
    Offset at(Drone d) {
      final dy = atan2(sin(d.yaw - yaw), cos(d.yaw - yaw));
      return mid + Offset(-dy * f, -(d.pitch - pitch) * f);
    }

    for (final d in drones) {
      final p = at(d) + Offset(0, sin(d.age * 4) * 6);
      if ((Offset.zero & s).inflate(60).contains(p)) {
        if (img != null) {
          final w = f * .34;
          paintImage(canvas: c, image: img!, fit: BoxFit.contain, filterQuality: FilterQuality.medium,
              rect: Rect.fromCenter(center: p, width: w, height: w * img!.height / img!.width));
        }
      } else {
        final v = p - mid;
        c.drawCircle(mid + v / v.distance * (s.width * .4), 7, Paint()..color = pink);
      }
    }
    for (final b in booms) {
      final t = b.age / .5, p = at(b);
      for (final (color, r) in [(Colors.red, 90.0), (Colors.orange, 65.0), (Colors.yellow, 35.0)]) {
        c.drawCircle(p, r * (.3 + t), Paint()
          ..color = color.withOpacity((1 - t).clamp(0, 1))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
      }
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = cyan;
    c.drawCircle(mid, 24, line);
    for (final d in const [Offset(1, 0), Offset(-1, 0), Offset(0, 1), Offset(0, -1)]) {
      c.drawLine(mid + d * 16, mid + d * 34, line);
    }
  }

  @override
  bool shouldRepaint(Scene old) => true;
}

// Senjata (render model 3D) dan tangan bersarung yang digambar lewat kode.
class Gun extends CustomPainter {
  final ui.Image side, rear;
  final double aim, flash, reload, clock;
  Gun(this.side, this.rear, this.aim, this.flash, this.reload, this.clock);

  @override
  void paint(Canvas c, Size s) {
    final aiming = aim > .5;
    final img = aiming ? rear : side;
    final h = s.height * .4, w = h * img.width / img.height;
    final kick = flash > 0 && flash < .15 ? flash * 220 : 0.0;
    final x = ui.lerpDouble(s.width * .66, s.width * .5, aim)! + sin(clock * 1.7) * 3;
    final y = s.height * .74 + sin(clock * 3.4) * 3 + kick + reload * h * .45;
    c.save();
    c.translate(x, y);
    c.rotate(kick * .004 - reload * .7);
    final r = Rect.fromCenter(center: Offset.zero, width: w, height: h);
    final grip = Offset(aiming ? 0 : w * .24, h * .2);
    Paint stroke(Color col, double width) => Paint()
      ..color = col
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width;
    const sleeve = Color(0xFF2E3A2F), glove = Color(0xFF26262B), edge = Color(0xFF4A4A52);
    c.drawLine(grip + Offset(w * .05, h * .15), grip + Offset(s.width * .25, h * .9), stroke(sleeve, h * .25));
    c.drawOval(Rect.fromCenter(center: grip + Offset(0, h * .08), width: h * .26, height: h * .3), Paint()..color = glove);
    paintImage(canvas: c, image: img, rect: r, filterQuality: FilterQuality.medium);
    final wide = aiming ? h * .11 : h * .13;
    for (var i = 0; i < 4; i++) {
      final a = grip + Offset(-wide, -h * .04 + i * h * .068);
      final b = a + Offset(wide * 1.1, h * .025);
      c.drawLine(a, b, stroke(edge, h * .062));
      c.drawLine(a, b, stroke(glove, h * .052));
    }
    c.drawLine(grip + Offset(wide, h * .08), grip + Offset(wide * .4, -h * .09), stroke(glove, h * .075));
    if (flash > 0) {
      final m = aiming ? Offset(0, -h * .5) : Offset(-w * .44, -h * .46);
      for (final (color, radius) in [(Colors.orange, .1), (Colors.white, .045)]) {
        c.drawCircle(m, h * radius, Paint()
          ..color = color
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
      }
    }
    c.restore();
  }

  @override
  bool shouldRepaint(Gun old) => true;
}
