import 'dart:async';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../services/native_bridge.dart';
import '../theme.dart';
import 'home_screen.dart';
import 'permission_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  VideoPlayerController? _c;
  Timer? _guard;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    // Pengaman: kalau video macet, tetap lanjut setelah 12 detik.
    _guard = Timer(const Duration(seconds: 12), _next);
    _init();
  }

  Future<void> _init() async {
    try {
      final c = VideoPlayerController.asset('assets/video/loading.mp4');
      await c.initialize();
      await c.setVolume(1.0);
      await c.setLooping(false);
      c.addListener(() {
        final v = c.value;
        if (v.hasError) {
          _next();
        } else if (v.isInitialized &&
            v.duration > Duration.zero &&
            v.position >= v.duration) {
          _next();
        }
      });
      if (!mounted) {
        c.dispose();
        return;
      }
      setState(() => _c = c);
      await c.play();
    } catch (_) {
      await Future.delayed(const Duration(milliseconds: 1500));
      _next();
    }
  }

  Future<void> _next() async {
    if (_done || !mounted) return;
    _done = true;
    final p = await NativeBridge.permissions();
    if (!mounted) return;
    final all = p.values.every((e) => e);
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 450),
      pageBuilder: (_, __, ___) => all ? const HomeScreen() : const PermissionScreen(),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  @override
  void dispose() {
    _guard?.cancel();
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(fit: StackFit.expand, children: [
        if (c != null && c.value.isInitialized)
          FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: c.value.size.width,
              height: c.value.size.height,
              child: VideoPlayer(c),
            ),
          )
        else
          Center(child: Image.asset('assets/images/xlogo.png', height: 200)),
      ]),
    );
  }
}
