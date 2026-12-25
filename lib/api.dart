import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Ganti saat build: --dart-define=API_URL=http://digoramarket.my.id:20842
const baseUrl = String.fromEnvironment('API_URL', defaultValue: 'https://aryagame.my.id');

String mediaUrl(String path) => '$baseUrl$path';

class ApiError implements Exception {
  ApiError(this.message, [this.code = 0]);
  final String message;
  final int code;
  @override
  String toString() => message;
}

class Api {
  static String token = '';
  static Map<String, dynamic> me = {};

  /// Naik setiap ada pesan / perubahan baru dari server.
  static final tick = ValueNotifier<int>(0);
  static VoidCallback? onLoggedOut;
  static int _loop = 0;

  static Future<dynamic> _send(String method, String path, {Object? body, List<int>? bytes, String? auth, Duration? timeout}) async {
    final req = http.Request(method, Uri.parse('$baseUrl/api$path'));
    final t = auth ?? token;
    if (t.isNotEmpty) req.headers['Authorization'] = 'Bearer $t';
    if (bytes != null) {
      req.headers['Content-Type'] = 'application/octet-stream';
      req.bodyBytes = bytes;
    } else if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    http.Response res;
    try {
      res = await req.send().then(http.Response.fromStream).timeout(timeout ?? const Duration(seconds: 60));
    } catch (_) {
      throw ApiError('Tidak bisa terhubung ke server. Cek internet kamu.');
    }
    dynamic data;
    try {
      data = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      throw ApiError('Server bermasalah (${res.statusCode})', res.statusCode);
    }
    if (res.statusCode >= 400) {
      if (res.statusCode == 401 && auth == null && token.isNotEmpty) await clear();
      throw ApiError(data is Map ? '${data['error']}' : 'Gagal', res.statusCode);
    }
    return data;
  }

  /// Simpanan offline: chat, status, dan profil. Pasar tidak disimpan.
  static final _offline = RegExp(r'^/(chats(/\w+(/messages)?)?|stories|stats\?id=\w+)$');

  static Future<dynamic> get(String path) async {
    if (!_offline.hasMatch(path)) return _send('GET', path);
    final key = 'c:${me['id']}:$path';
    try {
      final data = await _send('GET', path, timeout: const Duration(seconds: 15));
      (await SharedPreferences.getInstance()).setString(key, jsonEncode(data));
      return data;
    } on ApiError catch (e) {
      final saved = (await SharedPreferences.getInstance()).getString(key);
      if (e.code != 0 || saved == null) rethrow;
      return jsonDecode(saved);
    }
  }
  static Future<dynamic> post(String path, [Object? body, String? auth]) => _send('POST', path, body: body ?? {}, auth: auth);

  static Future<String> upload(List<int> bytes, [String? auth]) async =>
      (await _send('POST', '/upload', bytes: bytes, auth: auth))['url'] as String;

  static Future<String> uploadVideo(List<int> bytes) async =>
      (await _send('POST', '/upload?video=1', bytes: bytes, timeout: const Duration(minutes: 10)))['url'] as String;

  static Future<bool> restore() async {
    final p = await SharedPreferences.getInstance();
    token = p.getString('token') ?? '';
    try {
      me = Map<String, dynamic>.from(jsonDecode(p.getString('me') ?? '{}'));
    } catch (_) {
      me = {};
    }
    if (token.isEmpty) return false;
    _listen();
    return true;
  }

  static Future<void> signIn(String newToken, Map<String, dynamic> user) async {
    token = newToken;
    await setMe(user);
    final p = await SharedPreferences.getInstance();
    await p.setString('token', token);
    _listen();
  }

  static Future<void> setMe(Map<String, dynamic> user) async {
    me = user;
    final p = await SharedPreferences.getInstance();
    await p.setString('me', jsonEncode(user));
  }

  static Future<void> clear() async {
    token = '';
    me = {};
    _loop++;
    final p = await SharedPreferences.getInstance();
    await p.remove('token');
    await p.remove('me');
    for (final k in p.getKeys().where((k) => k.startsWith('c:')).toList()) {
      await p.remove(k);
    }
    onLoggedOut?.call();
  }

  static Future<void> _listen() async {
    final id = ++_loop;
    var v = 0;
    while (id == _loop && token.isNotEmpty) {
      try {
        final r = await _send('GET', '/events?v=$v', timeout: const Duration(seconds: 40));
        if (id != _loop) return;
        if (r['v'] != v) {
          v = r['v'] as int;
          tick.value++;
        }
      } catch (_) {
        await Future<void>.delayed(const Duration(seconds: 4));
      }
    }
  }
}
