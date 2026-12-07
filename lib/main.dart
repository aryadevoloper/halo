import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'music/music_service.dart';
import 'screens/splash_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  try {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.adfayafathinarya.xboost.music',
      androidNotificationChannelName: 'Musik XBoost',
      androidNotificationOngoing: true,
    );
  } catch (_) {}
  try {
    await MusicService.I.init();
  } catch (_) {
    // Musik gagal disiapkan: sisa aplikasi tetap jalan.
  }
  runApp(const XBoostApp());
}

class XBoostApp extends StatelessWidget {
  const XBoostApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'XBoost',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const SplashScreen(),
    );
  }
}
