import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../core/theme.dart';
import 'loading_screen.dart';

/// Video logo, lalu langsung ke layar loading. Ketuk untuk melewati.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  late final VideoPlayerController _vc;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _vc = VideoPlayerController.asset('assets/video/intro.mp4');
    _vc.initialize().then((_) {
      if (!mounted) return;
      setState(() {});
      _vc.addListener(_tick);
      _vc.play();
    }).catchError((Object _) {
      if (mounted) _next();
    });
  }

  void _tick() {
    final v = _vc.value;
    if (!v.isInitialized) return;
    final ended = v.duration > Duration.zero &&
        v.position >= v.duration - const Duration(milliseconds: 150);
    if (v.hasError || ended) _next();
  }

  void _next() {
    if (_leaving || !mounted) return;
    _leaving = true;
    _vc.removeListener(_tick);
    fadeTo(context, const LoadingScreen());
  }

  @override
  void dispose() {
    _vc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _next,
        child: Center(
          child: _vc.value.isInitialized
              ? AspectRatio(aspectRatio: _vc.value.aspectRatio, child: VideoPlayer(_vc))
              : const SizedBox.shrink(),
        ),
      ),
    );
  }
}
