import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class Player {
  final String id;
  final String name;
  final String gender; // male | female
  final String country; // kode 2 huruf
  final String? email;
  final bool twofa;
  final int level;
  final int gold;
  final int diamonds;

  const Player({
    required this.id,
    required this.name,
    required this.gender,
    required this.country,
    this.email,
    this.twofa = false,
    this.level = 1,
    this.gold = 0,
    this.diamonds = 0,
  });

  factory Player.fromJson(Map<String, dynamic> j) => Player(
        id: j['id'] as String,
        name: j['name'] as String,
        gender: (j['gender'] as String?) ?? 'male',
        country: (j['country'] as String?) ?? 'ID',
        email: j['email'] as String?,
        twofa: (j['twofa'] as bool?) ?? false,
        level: (j['level'] as num?)?.toInt() ?? 1,
        gold: (j['gold'] as num?)?.toInt() ?? 0,
        diamonds: (j['diamonds'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'gender': gender,
        'country': country,
        'email': email,
        'twofa': twofa,
        'level': level,
        'gold': gold,
        'diamonds': diamonds,
      };
}

class ApiException implements Exception {
  final String message;
  final int? status;
  final bool network;
  const ApiException(this.message, {this.status, this.network = false});

  @override
  String toString() => message;
}

class AuthResult {
  final String token;
  final Player player;
  const AuthResult(this.token, this.player);
}

class LoginResult {
  final AuthResult? auth;
  final bool needOtp;
  const LoginResult({this.auth, this.needOtp = false});
}

class Api {
  /// Atur lewat: flutter build apk --dart-define=API_URL=https://server-kamu
  static String get base {
    const v = String.fromEnvironment('API_URL');
    final url = v.isEmpty ? 'http://10.0.2.2:8080' : v;
    return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }

  static Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? token,
  }) async {
    final uri = Uri.parse('$base$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    try {
      final res = method == 'GET'
          ? await http.get(uri, headers: headers).timeout(const Duration(seconds: 20))
          : await http
              .post(uri, headers: headers, body: jsonEncode(body ?? {}))
              .timeout(const Duration(seconds: 20));
      Map<String, dynamic> data;
      try {
        data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      } catch (_) {
        data = {};
      }
      if (res.statusCode >= 200 && res.statusCode < 300) return data;
      throw ApiException(
        (data['error'] as String?) ?? 'Terjadi kesalahan (${res.statusCode}).',
        status: res.statusCode,
      );
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException('Server tidak merespons. Coba lagi.', network: true);
    } on SocketException {
      throw const ApiException('Tidak bisa terhubung ke server.', network: true);
    } on http.ClientException {
      throw const ApiException('Tidak bisa terhubung ke server.', network: true);
    }
  }

  static AuthResult _auth(Map<String, dynamic> d) => AuthResult(
        d['token'] as String,
        Player.fromJson(d['player'] as Map<String, dynamic>),
      );

  // ---- daftar (email + OTP) ----
  static Future<void> registerStart({
    required String email,
    required String password,
    required String name,
    required String gender,
    required String country,
  }) async {
    await _send('POST', '/api/auth/register/start', body: {
      'email': email,
      'password': password,
      'name': name,
      'gender': gender,
      'country': country,
    });
  }

  static Future<AuthResult> registerVerify(String email, String code) async =>
      _auth(await _send('POST', '/api/auth/register/verify',
          body: {'email': email, 'code': code}));

  // ---- masuk (+ verifikasi 2 langkah) ----
  static Future<LoginResult> login(String email, String password) async {
    final d = await _send('POST', '/api/auth/login',
        body: {'email': email, 'password': password});
    if (d['needOtp'] == true) return const LoginResult(needOtp: true);
    return LoginResult(auth: _auth(d));
  }

  static Future<AuthResult> loginVerify(String email, String code) async =>
      _auth(await _send('POST', '/api/auth/login/verify',
          body: {'email': email, 'code': code}));

  // ---- lupa kata sandi ----
  static Future<void> forgot(String email) async {
    await _send('POST', '/api/auth/forgot', body: {'email': email});
  }

  static Future<void> reset(String email, String code, String password) async {
    await _send('POST', '/api/auth/reset',
        body: {'email': email, 'code': code, 'password': password});
  }

  // ---- akun ----
  static Future<Player> me(String token) async {
    final d = await _send('GET', '/api/me', token: token);
    return Player.fromJson(d['player'] as Map<String, dynamic>);
  }

  static Future<Player> setTwoFa(String token, bool enabled) async {
    final d = await _send('POST', '/api/me/2fa', token: token, body: {'enabled': enabled});
    return Player.fromJson(d['player'] as Map<String, dynamic>);
  }
}
