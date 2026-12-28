import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'screens/auth.dart';
import 'screens/home.dart';
import 'ui.dart';

final navKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final p = await SharedPreferences.getInstance();
  if (p.getBool('dark') ?? false) themeMode.value = ThemeMode.dark;
  final signedIn = await Api.restore();
  Api.onLoggedOut = () => navKey.currentState
      ?.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginPage()), (_) => false);
  runApp(DigoraApp(signedIn: signedIn));
}

class DigoraApp extends StatelessWidget {
  const DigoraApp({super.key, required this.signedIn});
  final bool signedIn;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
        valueListenable: themeMode,
        builder: (_, mode, __) => MaterialApp(
          title: 'Digora Market',
          debugShowCheckedModeBanner: false,
          navigatorKey: navKey,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: mode,
          home: signedIn ? const HomePage() : const LoginPage(),
        ),
      );
}
