import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dart_ytmusic_api/types.dart';
import 'package:dart_ytmusic_api/yt_music.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart' as yte;
import '../services/native_bridge.dart';
import 'lyrics.dart';
import 'models.dart';

/// Pusat musik: pencarian (YouTube Music), pemutar, antrean, playlist lokal,
/// unduhan/cache, lirik (LRCLIB) dan jembatan ke jendela mengambang.
class MusicService extends ChangeNotifier with WidgetsBindingObserver {
  MusicService._();
  static final MusicService I = MusicService._();

  final YTMusic _ytm = YTMusic();
  final yte.YoutubeExplode _yt = yte.YoutubeExplode();
  final LyricsService _lyricsSvc = LyricsService();
  late final AudioPlayer player;

  bool _inited = false;
  bool _ytmReady = false;
  SharedPreferences? _prefs;

  // ---- antrean & status ----
  List<Track> queue = [];
  int index = -1;
  Track? get current => (index >= 0 && index < queue.length) ? queue[index] : null;
  bool playing = false;
  bool loading = false;
  String? error;
  Duration duration = Duration.zero;
  int _token = 0;

  // ---- lirik ----
  Lyrics? lyrics;
  bool lyricsLoading = false;
  int lyricIndex = -1;

  // ---- pengaturan ----
  bool floatingOn = false;
  bool lyricsOverlayOn = false;
  bool _appVisible = true;

  // ---- data lokal ----
  Map<String, List<Track>> playlists = {};
  List<Track> downloads = [];
  List<Track> recents = [];
  final Map<String, double> progress = {};

  // hasil pencarian dari jendela mengambang
  List<Track> _floatResults = [];

  Future<void> init() async {
    if (_inited) return;
    _inited = true;
    player = AudioPlayer();
    _prefs = await SharedPreferences.getInstance();
    _loadPrefs();

    player.playerStateStream.listen((s) {
      final wasPlaying = playing;
      playing = s.playing;
      if (s.processingState == ProcessingState.completed) {
        next();
      }
      if (wasPlaying != playing) {
        _pushState();
        notifyListeners();
      }
    });
    player.durationStream.listen((d) {
      duration = d ?? Duration.zero;
      notifyListeners();
    });
    player.positionStream.listen(_onPosition);

    NativeBridge.setHandler(_onNative);
    WidgetsBinding.instance.addObserver(this);
    _pushConfig();
  }

  // ------------------------------------------------------------- prefs

  void _loadPrefs() {
    final p = _prefs!;
    floatingOn = p.getBool('m_float') ?? false;
    lyricsOverlayOn = p.getBool('m_lyrics') ?? false;
    try {
      final pl = p.getString('m_playlists');
      if (pl != null) {
        final m = jsonDecode(pl) as Map<String, dynamic>;
        playlists = m.map((k, v) => MapEntry(
            k,
            (v as List)
                .map((e) => Track.fromJson(Map<String, dynamic>.from(e as Map)))
                .toList()));
      }
      downloads = _readList(p.getString('m_downloads'));
      recents = _readList(p.getString('m_recents'));
    } catch (_) {}
    // hanya simpan unduhan yang filenya masih ada
    _pruneDownloads();
  }

  List<Track> _readList(String? s) {
    if (s == null) return [];
    return (jsonDecode(s) as List)
        .map((e) => Track.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> _pruneDownloads() async {
    final keep = <Track>[];
    for (final t in downloads) {
      if (await (await _fileFor(t.id)).exists()) keep.add(t);
    }
    if (keep.length != downloads.length) {
      downloads = keep;
      _saveDownloads();
      notifyListeners();
    }
  }

  void _savePlaylists() => _prefs?.setString(
      'm_playlists',
      jsonEncode(playlists.map((k, v) => MapEntry(k, v.map((t) => t.toJson()).toList()))));
  void _saveDownloads() =>
      _prefs?.setString('m_downloads', jsonEncode(downloads.map((t) => t.toJson()).toList()));
  void _saveRecents() =>
      _prefs?.setString('m_recents', jsonEncode(recents.map((t) => t.toJson()).toList()));

  // ---------------------------------------------------------- pengaturan

  /// Mengembalikan false kalau izin "tampil di atas aplikasi lain" belum ada.
  Future<bool> setFloating(bool on) async {
    if (on && !(await NativeBridge.permissions())['overlay']!) {
      await NativeBridge.openPermission('overlay');
      return false;
    }
    floatingOn = on;
    await _prefs?.setBool('m_float', on);
    _pushConfig();
    notifyListeners();
    return true;
  }

  Future<bool> setLyricsOverlay(bool on) async {
    if (on && !(await NativeBridge.permissions())['overlay']!) {
      await NativeBridge.openPermission('overlay');
      return false;
    }
    lyricsOverlayOn = on;
    await _prefs?.setBool('m_lyrics', on);
    _pushConfig();
    if (!on) NativeBridge.lyricLine('');
    notifyListeners();
    return true;
  }

  void _pushConfig() {
    NativeBridge.musicConfig(bubble: floatingOn, lyrics: lyricsOverlayOn);
    NativeBridge.musicVisible(_appVisible);
    _pushState();
  }

  void _pushState() {
    final t = current;
    NativeBridge.musicState(t?.title ?? '', t?.artist ?? '', playing);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _appVisible = true;
      NativeBridge.musicVisible(true);
    } else if (state == AppLifecycleState.paused) {
      _appVisible = false;
      NativeBridge.musicVisible(false);
      _pushLyricToOverlay();
    }
  }

  // -------------------------------------------------------------- pencarian

  Future<bool> _ensureYtm() async {
    if (_ytmReady) return true;
    try {
      await _ytm.initialize();
      _ytmReady = true;
    } catch (_) {
      _ytmReady = false;
    }
    return _ytmReady;
  }

  Future<List<String>> suggestions(String q) async {
    if (q.trim().isEmpty || !await _ensureYtm()) return [];
    try {
      return await _ytm.getSearchSuggestions(q);
    } catch (_) {
      return [];
    }
  }

  /// Cari lagu, artis, album dan playlist sekaligus. Melempar error kalau jaringan gagal.
  Future<SearchBundle> search(String q) async {
    if (!await _ensureYtm()) {
      throw Exception('Tidak bisa terhubung ke YouTube Music. Cek koneksi internet.');
    }
    final songsF = _ytm.searchSongs(q);
    final artistsF = _ytm.searchArtists(q).catchError((_) => <ArtistDetailed>[]);
    final albumsF = _ytm.searchAlbums(q).catchError((_) => <AlbumDetailed>[]);
    final playlistsF =
        _ytm.searchPlaylists(q).catchError((_) => <PlaylistDetailed>[]);
    final songs = await songsF;
    return SearchBundle(
      songs.map((s) => Track.fromSong(s)).toList(),
      await artistsF,
      await albumsF,
      await playlistsF,
    );
  }

  Future<List<Track>> artistSongs(String artistId) async {
    if (!await _ensureYtm()) throw Exception('Tidak ada koneksi');
    final l = await _ytm.getArtistSongs(artistId);
    return l.map((s) => Track.fromSong(s)).toList();
  }

  Future<List<Track>> albumTracks(String albumId) async {
    if (!await _ensureYtm()) throw Exception('Tidak ada koneksi');
    final a = await _ytm.getAlbum(albumId);
    final fb = a.thumbnails.isNotEmpty ? a.thumbnails.last.url : '';
    return a.songs.map((s) => Track.fromSong(s, fallbackThumb: fb)).toList();
  }

  Future<List<Track>> playlistTracks(String playlistId) async {
    if (!await _ensureYtm()) throw Exception('Tidak ada koneksi');
    final l = await _ytm.getPlaylistVideos(playlistId);
    return l.map((v) => Track.fromVideo(v)).toList();
  }

  // --------------------------------------------------------------- pemutar

  Future<void> setQueue(List<Track> tracks, int start) async {
    if (tracks.isEmpty) return;
    queue = List<Track>.from(tracks);
    index = start.clamp(0, queue.length - 1);
    await _playCurrent();
  }

  Future<void> playOne(Track t) => setQueue([t], 0);

  Future<void> next() async {
    if (index + 1 < queue.length) {
      index++;
      await _playCurrent();
    } else {
      await player.pause();
      await player.seek(Duration.zero);
    }
  }

  Future<void> prev() async {
    if (player.position.inSeconds > 3 || index <= 0) {
      await player.seek(Duration.zero);
    } else {
      index--;
      await _playCurrent();
    }
  }

  Future<void> toggle() async {
    if (current == null) return;
    if (player.playing) {
      await player.pause();
    } else {
      player.play();
    }
  }

  Future<void> seek(Duration d) => player.seek(d);

  MediaItem _tag(Track t) => MediaItem(
        id: t.id,
        title: t.title,
        artist: t.artist,
        album: t.album.isEmpty ? null : t.album,
        artUri: t.thumb.isEmpty ? null : Uri.tryParse(bigThumb(t.thumb)),
      );

  Future<void> _playCurrent() async {
    final t = current;
    if (t == null) return;
    final token = ++_token;
    loading = true;
    error = null;
    lyrics = null;
    lyricIndex = -1;
    duration = Duration.zero;
    notifyListeners();
    _pushState();
    NativeBridge.lyricLine('');
    _loadLyrics(t);

    try {
      await _load(t, token);
      if (token != _token) return;
      player.play(); // tidak di-await: selesai saat lagu habis
      _addRecent(t);
    } catch (e) {
      if (token == _token) {
        error = 'Tidak bisa memutar lagu ini. Coba lagu lain.';
      }
    }
    if (token == _token) {
      loading = false;
      notifyListeners();
      _pushState();
    }
  }

  /// Putar dari file unduhan kalau ada; kalau tidak, dari stream YouTube.
  Future<void> _load(Track t, int token) async {
    final f = await _fileFor(t.id);
    if (await f.exists() && await f.length() > 0) {
      await player.setAudioSource(AudioSource.uri(Uri.file(f.path), tag: _tag(t)));
      return;
    }
    Object? last;
    final attempts = <List<yte.YoutubeApiClient>?>[
      null,
      [yte.YoutubeApiClient.androidVr],
      [yte.YoutubeApiClient.safari],
    ];
    for (final clients in attempts) {
      if (token != _token) return;
      try {
        final manifest = clients == null
            ? await _yt.videos.streams.getManifest(t.id)
            : await _yt.videos.streams.getManifest(t.id, ytClients: clients);
        final info = manifest.audioOnly.withHighestBitrate();
        await player.setAudioSource(AudioSource.uri(info.url, tag: _tag(t)));
        return;
      } catch (e) {
        last = e;
      }
    }
    throw last ?? Exception('stream tidak ditemukan');
  }

  void _addRecent(Track t) {
    recents.removeWhere((e) => e.id == t.id);
    recents.insert(0, t);
    if (recents.length > 20) recents = recents.sublist(0, 20);
    _saveRecents();
  }

  // ----------------------------------------------------------------- lirik

  Future<void> _loadLyrics(Track t) async {
    lyricsLoading = true;
    notifyListeners();
    final l = await _lyricsSvc.load(t);
    if (current?.id != t.id) return;
    lyrics = l;
    lyricsLoading = false;
    notifyListeners();
  }

  void _onPosition(Duration p) {
    final l = lyrics;
    if (l == null || !l.hasSynced) return;
    var idx = -1;
    final lines = l.synced;
    // cari baris terakhir yang waktunya sudah lewat
    var lo = 0, hi = lines.length - 1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (lines[mid].time <= p) {
        idx = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    if (idx != lyricIndex) {
      lyricIndex = idx;
      notifyListeners();
      _pushLyricToOverlay();
    }
  }

  void _pushLyricToOverlay() {
    if (!lyricsOverlayOn) return;
    final l = lyrics;
    final text = (l != null && l.hasSynced && lyricIndex >= 0)
        ? l.synced[lyricIndex].text
        : '';
    NativeBridge.lyricLine(text);
  }

  // -------------------------------------------------------------- playlist

  void createPlaylist(String name) {
    final n = name.trim();
    if (n.isEmpty || playlists.containsKey(n)) return;
    playlists[n] = [];
    _savePlaylists();
    notifyListeners();
  }

  void deletePlaylist(String name) {
    playlists.remove(name);
    _savePlaylists();
    notifyListeners();
  }

  void addToPlaylist(String name, Track t) {
    final l = playlists[name];
    if (l == null || l.contains(t)) return;
    l.add(t);
    _savePlaylists();
    notifyListeners();
  }

  void removeFromPlaylist(String name, Track t) {
    playlists[name]?.remove(t);
    _savePlaylists();
    notifyListeners();
  }

  // --------------------------------------------------------------- unduhan

  Future<Directory> _musicDir() async {
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/music');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  Future<File> _fileFor(String id) async =>
      File('${(await _musicDir()).path}/$id.audio');

  bool isDownloaded(String id) => downloads.any((t) => t.id == id);

  Future<void> download(Track t) async {
    if (isDownloaded(t.id) || progress.containsKey(t.id)) return;
    progress[t.id] = 0;
    notifyListeners();
    final target = await _fileFor(t.id);
    final tmp = File('${target.path}.part');
    try {
      yte.StreamManifest? manifest;
      Object? last;
      for (final clients in <List<yte.YoutubeApiClient>?>[
        null,
        [yte.YoutubeApiClient.androidVr],
        [yte.YoutubeApiClient.safari],
      ]) {
        try {
          manifest = clients == null
              ? await _yt.videos.streams.getManifest(t.id)
              : await _yt.videos.streams.getManifest(t.id, ytClients: clients);
          break;
        } catch (e) {
          last = e;
        }
      }
      if (manifest == null) throw last ?? Exception('manifest kosong');
      final info = manifest.audioOnly.withHighestBitrate();
      final total = info.size.totalBytes;
      final sink = tmp.openWrite();
      var got = 0;
      var shown = 0;
      await for (final chunk in _yt.videos.streams.get(info)) {
        sink.add(chunk);
        got += chunk.length;
        if (total > 0) {
          final pct = (got * 100 ~/ total);
          if (pct != shown) {
            shown = pct;
            progress[t.id] = got / total;
            notifyListeners();
          }
        }
      }
      await sink.flush();
      await sink.close();
      await tmp.rename(target.path);
      downloads.insert(0, t);
      _saveDownloads();
      _lyricsSvc.load(t); // simpan lirik juga untuk offline
    } catch (_) {
      error = 'Unduhan gagal: ${t.title}';
      try {
        if (await tmp.exists()) await tmp.delete();
      } catch (_) {}
    }
    progress.remove(t.id);
    notifyListeners();
  }

  Future<void> deleteDownload(Track t) async {
    try {
      final f = await _fileFor(t.id);
      if (await f.exists()) await f.delete();
    } catch (_) {}
    downloads.removeWhere((e) => e.id == t.id);
    _saveDownloads();
    notifyListeners();
  }

  // -------------------------------------------- jendela mengambang (native)

  Future<dynamic> _onNative(MethodCall c) async {
    if (c.method != 'cmd') return null;
    final a = Map<String, dynamic>.from(c.arguments as Map);
    switch (a['cmd']) {
      case 'toggle':
        await toggle();
        break;
      case 'next':
        await next();
        break;
      case 'prev':
        await prev();
        break;
      case 'search':
        await _floatSearch((a['q'] as String?) ?? '');
        break;
      case 'playResult':
        final i = (a['index'] as num?)?.toInt() ?? -1;
        if (i >= 0 && i < _floatResults.length) {
          await setQueue(_floatResults, i);
        }
        break;
    }
    return null;
  }

  Future<void> _floatSearch(String q) async {
    if (q.trim().isEmpty) return;
    try {
      final b = await search(q);
      _floatResults = b.songs.take(15).toList();
    } catch (_) {
      _floatResults = [];
    }
    NativeBridge.musicResults(_floatResults
        .map((t) => {'title': t.title, 'artist': t.artist})
        .toList());
  }
}
