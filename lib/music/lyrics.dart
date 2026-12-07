import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'models.dart';

class LyricLine {
  final Duration time;
  final String text;
  const LyricLine(this.time, this.text);
}

/// Mengurai format LRC: baris seperti "[01:23.45] teks".
List<LyricLine> parseLrc(String lrc) {
  final stamp = RegExp(r'\[(\d+):(\d+)(?:[.:](\d+))?\]');
  final out = <LyricLine>[];
  for (final raw in lrc.split('\n')) {
    final matches = stamp.allMatches(raw).toList();
    if (matches.isEmpty) continue;
    final text = raw.replaceAll(stamp, '').trim();
    for (final m in matches) {
      final min = int.parse(m.group(1)!);
      final sec = int.parse(m.group(2)!);
      final frac = m.group(3);
      final ms = frac == null ? 0 : int.parse(frac.padRight(3, '0').substring(0, 3));
      out.add(LyricLine(Duration(minutes: min, seconds: sec, milliseconds: ms), text));
    }
  }
  out.sort((a, b) => a.time.compareTo(b.time));
  return out;
}

class Lyrics {
  final String? plain;
  final String? syncedRaw;
  final bool instrumental;
  final List<LyricLine> synced;

  Lyrics({this.plain, this.syncedRaw, this.instrumental = false})
      : synced = (syncedRaw == null || syncedRaw.trim().isEmpty)
            ? const []
            : parseLrc(syncedRaw);

  bool get hasSynced => synced.isNotEmpty;
  bool get hasPlain => (plain ?? '').trim().isNotEmpty;
  bool get hasAny => hasSynced || hasPlain;

  Map<String, dynamic> toJson() =>
      {'plain': plain, 'synced': syncedRaw, 'instr': instrumental};

  factory Lyrics.fromJson(Map<String, dynamic> m) => Lyrics(
        plain: m['plain'] as String?,
        syncedRaw: m['synced'] as String?,
        instrumental: m['instr'] == true,
      );
}

/// Lirik dari LRCLIB (https://lrclib.net/docs). Tanpa API key.
/// Hasil disimpan ke penyimpanan lokal supaya bisa dibuka offline.
class LyricsService {
  static const _host = 'lrclib.net';
  static const _headers = {
    'User-Agent': 'XBoost/2.0 (https://adfayafathinarya.my.id)',
  };

  Future<File> _cacheFile(String id) async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/lyrics');
    if (!await dir.exists()) await dir.create(recursive: true);
    return File('${dir.path}/$id.json');
  }

  Future<Lyrics?> load(Track t) async {
    // 1) cache lokal (offline)
    try {
      final f = await _cacheFile(t.id);
      if (await f.exists()) {
        final m = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
        return Lyrics.fromJson(m);
      }
    } catch (_) {}

    // 2) LRCLIB
    final l = await _fetch(t);
    if (l != null) {
      try {
        final f = await _cacheFile(t.id);
        await f.writeAsString(jsonEncode(l.toJson()));
      } catch (_) {}
    }
    return l;
  }

  String _clean(String s) => s
      .replaceAll(RegExp(r'\(.*?\)|\[.*?\]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  Future<Lyrics?> _fetch(Track t) async {
    try {
      // /api/get: cocok lewat judul + artis (+ album + durasi)
      final q = <String, String>{
        'track_name': t.title,
        'artist_name': t.artist,
        if (t.album.isNotEmpty) 'album_name': t.album,
        if (t.durationSec >= 1 && t.durationSec <= 3600)
          'duration': '${t.durationSec}',
      };
      final r = await http
          .get(Uri.https(_host, '/api/get', q), headers: _headers)
          .timeout(const Duration(seconds: 12));
      if (r.statusCode == 200) {
        final l = _fromRecord(jsonDecode(r.body) as Map<String, dynamic>);
        if (l != null && (l.hasAny || l.instrumental)) return l;
      }

      // /api/search: cadangan kalau /api/get tidak ketemu (404)
      final s = await http
          .get(
              Uri.https(_host, '/api/search', {
                'track_name': _clean(t.title),
                'artist_name': t.artist,
              }),
              headers: _headers)
          .timeout(const Duration(seconds: 12));
      if (s.statusCode != 200) return null;
      final list = (jsonDecode(s.body) as List).cast<Map<String, dynamic>>();
      if (list.isEmpty) return null;
      list.sort((a, b) {
        int score(Map<String, dynamic> m) {
          var sc = 0;
          if ((m['syncedLyrics'] as String?)?.isNotEmpty == true) sc -= 100000;
          final d = (m['duration'] as num?)?.toInt() ?? 0;
          if (t.durationSec > 0) sc += (d - t.durationSec).abs();
          return sc;
        }

        return score(a).compareTo(score(b));
      });
      return _fromRecord(list.first);
    } catch (_) {
      return null;
    }
  }

  Lyrics? _fromRecord(Map<String, dynamic> m) {
    final l = Lyrics(
      plain: m['plainLyrics'] as String?,
      syncedRaw: m['syncedLyrics'] as String?,
      instrumental: m['instrumental'] == true,
    );
    return l;
  }
}
