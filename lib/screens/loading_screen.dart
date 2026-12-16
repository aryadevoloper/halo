import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/hold_bar.dart';
import 'lobby_screen.dart';
import 'auth_screen.dart';

class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 3800));
  bool _restored = false;
  bool _loggedIn = false;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final restore = Session.restore().catchError((Object _) => false).then((v) {
      _loggedIn = v;
      if (mounted) setState(() => _restored = true);
    });
    try {
      await Future.wait([_c.forward().orCancel, restore]);
    } catch (_) {
      return;
    }
    if (!mounted) return;
    await Future.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    fadeTo(context, _loggedIn ? const LobbyScreen() : const AuthScreen());
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  String _status(double p) {
    if (p < 0.3) return 'Menyiapkan arena...';
    if (p < 0.6) return 'Memuat aset pahlawan...';
    if (p < 0.9) return 'Menghubungkan ke server...';
    return 'Siap bertempur!';
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/loading_bg.jpg', fit: BoxFit.cover),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x22000000), Color(0x00000000), Color(0xCC030612)],
                stops: [0, 0.4, 1],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(48, 12, 48, 22),
              child: Column(
                children: [
                  Expanded(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset('assets/images/logo_full.png', height: h * 0.42),
                          const SizedBox(height: 4),
                          const Text(
                            'ONE ARENA, ENDLESS BATTLES.',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 3,
                              shadows: [Shadow(color: C.blue, blurRadius: 14), Shadow(color: Colors.black, blurRadius: 6)],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  AnimatedBuilder(
                    animation: _c,
                    builder: (context, _) {
                      final p = _restored ? _c.value : math.min(_c.value, 0.96);
                      return Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(_status(p),
                                  style: const TextStyle(fontWeight: FontWeight.w700, shadows: [Shadow(color: Colors.black, blurRadius: 6)])),
                              Text('${(p * 100).round()}%',
                                  style: const TextStyle(fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black, blurRadius: 6)])),
                            ],
                          ),
                          const SizedBox(height: 8),
                          HoldBar(value: p),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
