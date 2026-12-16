import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

class Session {
  static String? token;
  static Player? player;

  static Future<void> save(String t, Player p) async {
    token = t;
    player = p;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', t);
    await prefs.setString('player', jsonEncode(p.toJson()));
  }

  static Future<void> clear() async {
    token = null;
    player = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    await prefs.remove('player');
  }

  /// Cek sesi tersimpan. true = sudah login.
  static Future<bool> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final t = prefs.getString('token');
    if (t == null) return false;
    Player? cached;
    try {
      cached = Player.fromJson(jsonDecode(prefs.getString('player') ?? '') as Map<String, dynamic>);
    } catch (_) {}
    try {
      final p = await Api.me(t);
      await save(t, p);
      return true;
    } on ApiException catch (e) {
      if (e.status == 401) {
        await clear();
        return false;
      }
      // Server tidak terjangkau: pakai data tersimpan.
      if (cached != null) {
        token = t;
        player = cached;
        return true;
      }
      return false;
    }
  }
}
