import 'dart:typed_data';
import 'package:flutter/services.dart';

class InstalledApp {
  final String name;
  final String package;
  final Uint8List? icon;
  const InstalledApp(this.name, this.package, this.icon);
}

class DeviceStats {
  final int totalMb;
  final int availMb;
  final int battery;
  final bool charging;
  final double tempC;
  final int cpu; // persen, -1 = tidak terbaca di HP ini
  final double romFreeGb;
  final double romTotalGb;
  final double hz; // refresh rate layar
  final String net; // Kuat / Sedang / Lemah / Seluler / Offline
  const DeviceStats(this.totalMb, this.availMb, this.battery, this.charging,
      this.tempC, this.cpu, this.romFreeGb, this.romTotalGb, this.hz, this.net);

  static const empty = DeviceStats(0, 0, 0, false, 0, -1, 0, 0, 0, '...');
}

class BoostResult {
  final int freedMb;
  final int killed;
  final bool dndOn;
  final bool overlayOn;
  final bool fpsOn; // true kalau izin rekam layar diberikan, FPS terbaca
  const BoostResult(this.freedMb, this.killed, this.dndOn, this.overlayOn, this.fpsOn);
}

class NativeBridge {
  static const _ch = MethodChannel('xboost/native');

  static Future<Map<String, bool>> permissions() async {
    try {
      final m = await _ch.invokeMapMethod<String, dynamic>('permissions');
      return {
        'overlay': m?['overlay'] == true,
        'dnd': m?['dnd'] == true,
        'usage': m?['usage'] == true,
        'notif': m?['notif'] == true,
      };
    } catch (_) {
      return {'overlay': false, 'dnd': false, 'usage': false, 'notif': false};
    }
  }

  static Future<void> openPermission(String name) async {
    try {
      await _ch.invokeMethod('openPermission', {'name': name});
    } catch (_) {}
  }

  static Future<List<InstalledApp>> apps() async {
    try {
      final list = await _ch.invokeListMethod<dynamic>('apps') ?? [];
      return list.map((e) {
        final m = Map<String, dynamic>.from(e as Map);
        return InstalledApp(
            m['name'] as String, m['package'] as String, m['icon'] as Uint8List?);
      }).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<DeviceStats> stats() async {
    try {
      final m = await _ch.invokeMapMethod<String, dynamic>('stats');
      return DeviceStats(
        (m?['totalMb'] as num?)?.toInt() ?? 0,
        (m?['availMb'] as num?)?.toInt() ?? 0,
        (m?['battery'] as num?)?.toInt() ?? 0,
        m?['charging'] == true,
        (m?['tempC'] as num?)?.toDouble() ?? 0,
        (m?['cpu'] as num?)?.toInt() ?? -1,
        (m?['romFreeGb'] as num?)?.toDouble() ?? 0,
        (m?['romTotalGb'] as num?)?.toDouble() ?? 0,
        (m?['hz'] as num?)?.toDouble() ?? 0,
        (m?['net'] as String?) ?? '...',
      );
    } catch (_) {
      return DeviceStats.empty;
    }
  }

  /// Lama game dibuka hari ini (detik). 0 kalau izin akses penggunaan belum aktif.
  static Future<int> playTime(String package) async {
    try {
      return (await _ch.invokeMethod<num>('playtime', {'package': package}))?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Fokus game: bersihkan RAM, Jangan Ganggu, izin rekam layar (hitung FPS), overlay.
  static Future<BoostResult> boost({required String package}) async {
    try {
      final m = await _ch.invokeMapMethod<String, dynamic>('boost', {'package': package});
      return BoostResult(
        (m?['freedMb'] as num?)?.toInt() ?? 0,
        (m?['killed'] as num?)?.toInt() ?? 0,
        m?['dndOn'] == true,
        m?['overlayOn'] == true,
        m?['fpsOn'] == true,
      );
    } catch (_) {
      return const BoostResult(0, 0, false, false, false);
    }
  }

  static Future<void> openUrl(String url) async {
    try {
      await _ch.invokeMethod('openUrl', {'url': url});
    } catch (_) {}
  }

  static Future<bool> launch(String package) async {
    try {
      return (await _ch.invokeMethod<bool>('launch', {'package': package})) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stopBoost() async {
    try {
      await _ch.invokeMethod('stopBoost');
    } catch (_) {}
  }

  // ---------------------------------------------------------- musik

  /// Terima perintah dari jendela mengambang (cmd: toggle/next/prev/search/playResult).
  static void setHandler(Future<dynamic> Function(MethodCall) h) =>
      _ch.setMethodCallHandler(h);

  static Future<void> musicConfig({required bool bubble, required bool lyrics}) async {
    try {
      await _ch.invokeMethod('musicConfig', {'bubble': bubble, 'lyrics': lyrics});
    } catch (_) {}
  }

  static Future<void> musicState(String title, String artist, bool playing) async {
    try {
      await _ch.invokeMethod(
          'musicState', {'title': title, 'artist': artist, 'playing': playing});
    } catch (_) {}
  }

  /// true = aplikasi di layar (logo musik disembunyikan), false = di latar belakang.
  static Future<void> musicVisible(bool visible) async {
    try {
      await _ch.invokeMethod('musicVisible', {'visible': visible});
    } catch (_) {}
  }

  static Future<void> lyricLine(String text) async {
    try {
      await _ch.invokeMethod('lyricLine', {'text': text});
    } catch (_) {}
  }

  static Future<void> musicResults(List<Map<String, String>> items) async {
    try {
      await _ch.invokeMethod('musicResults', {'items': items});
    } catch (_) {}
  }

  /// Rute yang diminta dari luar aplikasi (misal "music"), lalu dikosongkan.
  static Future<String?> consumeRoute() async {
    try {
      return await _ch.invokeMethod<String>('consumeRoute');
    } catch (_) {
      return null;
    }
  }
}
