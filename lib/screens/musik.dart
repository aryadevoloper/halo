import 'dart:async';
import 'package:dart_ytmusic_api/types.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../music/lyrics.dart';
import '../music/models.dart';
import '../music/music_service.dart';
import '../theme.dart';

/// Menu musik: tampilan potret ala Spotify lite.
class MusikScreen extends StatefulWidget {
  const MusikScreen({super.key});

  /// Supaya tidak terbuka dua kali (misal dari logo mengambang).
  static bool isOpen = false;

  @override
  State<MusikScreen> createState() => _MusikScreenState();
}

class _MusikScreenState extends State<MusikScreen> {
  final svc = MusicService.I;
  final _search = TextEditingController();
  final _focus = FocusNode();
  int _tab = 0;
  Timer? _debounce;

  SearchBundle? _results;
  bool _searching = false;
  String? _searchError;
  List<String> _suggest = [];

  @override
  void initState() {
    super.initState();
    MusikScreen.isOpen = true;
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    svc.addListener(_onSvc);
    _focus.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    MusikScreen.isOpen = false;
    svc.removeListener(_onSvc);
    _debounce?.cancel();
    _search.dispose();
    _focus.dispose();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    super.dispose();
  }

  void _onSvc() {
    if (!mounted) return;
    final e = svc.error;
    if (e != null) {
      svc.error = null;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e)));
    }
    setState(() {});
  }

  void _onChanged(String q) {
    _debounce?.cancel();
    if (q.trim().isEmpty) {
      setState(() => _suggest = []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      final s = await svc.suggestions(q);
      if (mounted && _search.text == q) setState(() => _suggest = s.take(8).toList());
    });
  }

  Future<void> _doSearch(String q) async {
    final query = q.trim();
    if (query.isEmpty) return;
    _search.text = query;
    _focus.unfocus();
    setState(() {
      _searching = true;
      _searchError = null;
      _suggest = [];
      _results = null;
    });
    try {
      final r = await svc.search(query);
      if (mounted) setState(() => _results = r);
    } catch (e) {
      if (mounted) {
        setState(() => _searchError = e.toString().replaceFirst('Exception: ', ''));
      }
    }
    if (mounted) setState(() => _searching = false);
  }

  void _clearSearch() {
    _search.clear();
    setState(() {
      _results = null;
      _searching = false;
      _searchError = null;
      _suggest = [];
    });
  }

  bool get _showSearch => _searching || _results != null || _searchError != null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: XColors.bg,
      body: SafeArea(
        child: Column(children: [
          _topBar(),
          Expanded(child: _content()),
          if (svc.current != null) _MiniPlayer(onOpen: _openPlayer),
        ]),
      ),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: XColors.surface,
          indicatorColor: XColors.primary.withOpacity(0.25),
          labelTextStyle: WidgetStateProperty.all(
              const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
        ),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) {
            _clearSearch();
            setState(() => _tab = i);
          },
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.library_music_outlined), selectedIcon: Icon(Icons.library_music), label: 'Playlist'),
            NavigationDestination(icon: Icon(Icons.download_outlined), selectedIcon: Icon(Icons.download), label: 'Unduh'),
            NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Pengaturan'),
          ],
        ),
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 12, 4),
      child: Row(children: [
        IconButton(
          icon: const Icon(Icons.chevron_left, size: 32),
          tooltip: 'Kembali',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        Expanded(
          child: TextField(
            controller: _search,
            focusNode: _focus,
            textInputAction: TextInputAction.search,
            onSubmitted: _doSearch,
            onChanged: _onChanged,
            decoration: InputDecoration(
              hintText: 'Cari lagu, artis, album, playlist',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.text.isEmpty && !_showSearch
                  ? null
                  : IconButton(icon: const Icon(Icons.close), onPressed: _clearSearch),
              filled: true,
              fillColor: XColors.surface2,
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _content() {
    if (_focus.hasFocus && _suggest.isNotEmpty && !_showSearch) {
      return ListView(children: [
        for (final s in _suggest)
          ListTile(
            leading: const Icon(Icons.search, color: XColors.textDim),
            title: Text(s),
            onTap: () => _doSearch(s),
          ),
      ]);
    }
    if (_showSearch) return _results_();
    switch (_tab) {
      case 1:
        return _PlaylistTab(onOpenPlayer: _openPlayer);
      case 2:
        return const _DownloadTab();
      case 3:
        return const _SettingsTab();
      default:
        return _HomeTab(onSearch: _doSearch);
    }
  }

  Widget _results_() {
    if (_searching) return const Center(child: CircularProgressIndicator());
    if (_searchError != null) {
      return Center(
          child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(_searchError!, textAlign: TextAlign.center)));
    }
    final r = _results!;
    if (r.isEmpty) return const Center(child: Text('Tidak ada hasil.'));
    return DefaultTabController(
      length: 4,
      child: Column(children: [
        const TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          indicatorColor: XColors.primary,
          tabs: [Tab(text: 'Lagu'), Tab(text: 'Artis'), Tab(text: 'Album'), Tab(text: 'Playlist')],
        ),
        Expanded(
          child: TabBarView(children: [
            ListView.builder(
              itemCount: r.songs.length,
              itemBuilder: (_, i) => TrackTile(
                track: r.songs[i],
                onTap: () => svc.setQueue(r.songs, i),
              ),
            ),
            ListView(children: [
              for (final a in r.artists)
                _EntityTile(
                  title: a.name,
                  subtitle: 'Artis',
                  thumb: a.thumbnails.isNotEmpty ? a.thumbnails.last.url : '',
                  round: true,
                  onTap: () => _openList(a.name, a.thumbnails, () => svc.artistSongs(a.artistId)),
                ),
            ]),
            ListView(children: [
              for (final a in r.albums)
                _EntityTile(
                  title: a.name,
                  subtitle: 'Album • ${a.artist.name}${a.year != null ? ' • ${a.year}' : ''}',
                  thumb: a.thumbnails.isNotEmpty ? a.thumbnails.last.url : '',
                  onTap: () => _openList(a.name, a.thumbnails, () => svc.albumTracks(a.albumId)),
                ),
            ]),
            ListView(children: [
              for (final p in r.playlists)
                _EntityTile(
                  title: p.name,
                  subtitle: 'Playlist • ${p.artist.name}',
                  thumb: p.thumbnails.isNotEmpty ? p.thumbnails.last.url : '',
                  onTap: () => _openList(p.name, p.thumbnails, () => svc.playlistTracks(p.playlistId)),
                ),
            ]),
          ]),
        ),
      ]),
    );
  }

  void _openList(String title, List<ThumbnailFull> thumbs, Future<List<Track>> Function() loader) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => TrackListPage(title: title, loader: loader)));
  }

  void _openPlayer() {
    Navigator.of(context).push(MaterialPageRoute(
        fullscreenDialog: true, builder: (_) => const NowPlayingPage()));
  }
}

// ======================================================================
// Home

class _HomeTab extends StatelessWidget {
  final void Function(String) onSearch;
  const _HomeTab({required this.onSearch});

  static const _ideas = [
    'Lagu populer Indonesia',
    'Lo-fi santai',
    'Musik semangat gaming',
    'Top hits dunia',
    'Akustik galau',
    'Dangdut hits',
  ];

  @override
  Widget build(BuildContext context) {
    final svc = MusicService.I;
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Musik', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
      const SizedBox(height: 4),
      const Text('Cari lagu di atas, atau mulai dari ide di bawah.',
          style: TextStyle(color: XColors.textDim)),
      const SizedBox(height: 16),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final i in _ideas)
          ActionChip(
            label: Text(i),
            backgroundColor: XColors.surface2,
            side: BorderSide.none,
            onPressed: () => onSearch(i),
          ),
      ]),
      const SizedBox(height: 24),
      const Text('Terakhir diputar',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      if (svc.recents.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Text('Belum ada lagu yang diputar.',
              style: TextStyle(color: XColors.textDim)),
        )
      else
        for (var i = 0; i < svc.recents.length; i++)
          TrackTile(
            track: svc.recents[i],
            onTap: () => svc.setQueue(svc.recents, i),
          ),
    ]);
  }
}

// ======================================================================
// Playlist

class _PlaylistTab extends StatelessWidget {
  final VoidCallback onOpenPlayer;
  const _PlaylistTab({required this.onOpenPlayer});

  Future<void> _create(BuildContext context) async {
    final c = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: XColors.surface,
        title: const Text('Playlist baru'),
        content: TextField(
            controller: c, autofocus: true, decoration: const InputDecoration(hintText: 'Nama playlist')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(context, c.text), child: const Text('Buat')),
        ],
      ),
    );
    if (name != null) MusicService.I.createPlaylist(name);
  }

  @override
  Widget build(BuildContext context) {
    final svc = MusicService.I;
    final names = svc.playlists.keys.toList();
    return ListView(children: [
      ListTile(
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(color: XColors.surface2, borderRadius: BorderRadius.circular(8)),
          child: const Icon(Icons.add, color: XColors.primary),
        ),
        title: const Text('Buat playlist'),
        onTap: () => _create(context),
      ),
      if (names.isEmpty)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Text('Belum ada playlist. Tambahkan lagu lewat menu ⋮ di tiap lagu.',
              style: TextStyle(color: XColors.textDim)),
        ),
      for (final n in names)
        ListTile(
          leading: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: XColors.surface2, borderRadius: BorderRadius.circular(8)),
            child: const Icon(Icons.queue_music, color: XColors.glow),
          ),
          title: Text(n),
          subtitle: Text('${svc.playlists[n]!.length} lagu'),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () => svc.deletePlaylist(n),
          ),
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => PlaylistPage(name: n))),
        ),
    ]);
  }
}

class PlaylistPage extends StatelessWidget {
  final String name;
  const PlaylistPage({super.key, required this.name});

  @override
  Widget build(BuildContext context) {
    final svc = MusicService.I;
    return Scaffold(
      appBar: AppBar(title: Text(name), backgroundColor: XColors.bg),
      body: ListenableBuilder(
        listenable: svc,
        builder: (_, __) {
          final tracks = svc.playlists[name] ?? [];
          if (tracks.isEmpty) {
            return const Center(child: Text('Playlist kosong.'));
          }
          return ListView.builder(
            itemCount: tracks.length,
            itemBuilder: (_, i) => TrackTile(
              track: tracks[i],
              onTap: () => svc.setQueue(tracks, i),
              extraMenu: PopupMenuItem(
                value: 'remove',
                child: const Text('Hapus dari playlist'),
                onTap: () => svc.removeFromPlaylist(name, tracks[i]),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ======================================================================
// Unduhan

class _DownloadTab extends StatelessWidget {
  const _DownloadTab();

  @override
  Widget build(BuildContext context) {
    final svc = MusicService.I;
    final active = svc.progress.entries.toList();
    if (svc.downloads.isEmpty && active.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Belum ada lagu terunduh.\nUnduh lewat menu ⋮ di tiap lagu supaya bisa diputar offline.',
              textAlign: TextAlign.center, style: TextStyle(color: XColors.textDim)),
        ),
      );
    }
    return ListView(children: [
      for (final e in active)
        ListTile(
          leading: const SizedBox(
              width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)),
          title: Text(svc.queue.followedBy(svc.recents).where((t) => t.id == e.key).map((t) => t.title).firstOrNull ?? 'Mengunduh…'),
          subtitle: LinearProgressIndicator(value: e.value == 0 ? null : e.value),
        ),
      for (var i = 0; i < svc.downloads.length; i++)
        TrackTile(
          track: svc.downloads[i],
          downloaded: true,
          onTap: () => svc.setQueue(svc.downloads, i),
          extraMenu: PopupMenuItem(
            value: 'del',
            child: const Text('Hapus unduhan'),
            onTap: () => svc.deleteDownload(svc.downloads[i]),
          ),
        ),
    ]);
  }
}

// ======================================================================
// Pengaturan

class _SettingsTab extends StatelessWidget {
  const _SettingsTab();

  void _need(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
          content: Text('Izinkan "Tampil di atas aplikasi lain", lalu nyalakan lagi.')));
  }

  @override
  Widget build(BuildContext context) {
    final svc = MusicService.I;
    return ListView(padding: const EdgeInsets.all(8), children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Text('Pengaturan',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
      ),
      SwitchListTile(
        activeColor: XColors.primary,
        title: const Text('Jendela Mengambang'),
        subtitle: const Text(
            'Logo musik muncul di layar saat kamu keluar dari aplikasi (misal di dalam game). Klik untuk ganti musik.'),
        value: svc.floatingOn,
        onChanged: (v) async {
          final ok = await svc.setFloating(v);
          if (!ok && context.mounted) _need(context);
        },
      ),
      SwitchListTile(
        activeColor: XColors.primary,
        title: const Text('Lirik Berjalan'),
        subtitle: const Text(
            'Teks lirik berjalan di atas layar tanpa latar dan tidak bisa disentuh, jadi tidak mengganggu game.'),
        value: svc.lyricsOverlayOn,
        onChanged: (v) async {
          final ok = await svc.setLyricsOverlay(v);
          if (!ok && context.mounted) _need(context);
        },
      ),
    ]);
  }
}

// ======================================================================
// Komponen bersama

class TrackTile extends StatelessWidget {
  final Track track;
  final VoidCallback onTap;
  final bool downloaded;
  final PopupMenuItem<String>? extraMenu;
  const TrackTile({
    super.key,
    required this.track,
    required this.onTap,
    this.downloaded = false,
    this.extraMenu,
  });

  @override
  Widget build(BuildContext context) {
    final svc = MusicService.I;
    final isCur = svc.current?.id == track.id;
    return ListTile(
      leading: Thumb(url: track.thumb),
      title: Text(track.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: isCur ? XColors.primary : null, fontWeight: FontWeight.w600)),
      subtitle: Row(children: [
        if (downloaded || svc.isDownloaded(track.id))
          const Padding(
            padding: EdgeInsets.only(right: 4),
            child: Icon(Icons.download_done, size: 14, color: XColors.good),
          ),
        Expanded(
          child: Text(
            track.durationSec > 0
                ? '${track.artist} • ${fmtDur(track.durationSec)}'
                : track.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: XColors.textDim),
          ),
        ),
      ]),
      trailing: PopupMenuButton<String>(
        icon: const Icon(Icons.more_vert),
        color: XColors.surface2,
        onSelected: (v) {
          if (v == 'dl') svc.download(track);
          if (v == 'pl') showAddToPlaylist(context, track);
        },
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'pl', child: Text('Tambah ke playlist')),
          if (!svc.isDownloaded(track.id))
            const PopupMenuItem(value: 'dl', child: Text('Unduh')),
          if (extraMenu != null) extraMenu!,
        ],
      ),
      onTap: onTap,
    );
  }
}

Future<void> showAddToPlaylist(BuildContext context, Track t) async {
  final svc = MusicService.I;
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: XColors.surface,
    builder: (ctx) => ListenableBuilder(
      listenable: svc,
      builder: (_, __) => ListView(shrinkWrap: true, children: [
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('Tambah ke playlist',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ),
        if (svc.playlists.isEmpty)
          const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Belum ada playlist. Buat dulu di tab Playlist.',
                  style: TextStyle(color: XColors.textDim))),
        for (final n in svc.playlists.keys)
          ListTile(
            leading: const Icon(Icons.queue_music),
            title: Text(n),
            onTap: () {
              svc.addToPlaylist(n, t);
              Navigator.pop(ctx);
            },
          ),
      ]),
    ),
  );
}

class Thumb extends StatelessWidget {
  final String url;
  final double size;
  final bool round;
  final int res;
  const Thumb({super.key, required this.url, this.size = 48, this.round = false, this.res = 256});

  @override
  Widget build(BuildContext context) {
    final ph = Container(
      width: size,
      height: size,
      color: XColors.surface2,
      child: Icon(Icons.music_note, color: XColors.glow, size: size * 0.5),
    );
    final child = url.isEmpty
        ? ph
        : Image.network(bigThumb(url, size: res),
            width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, __, ___) => ph);
    return ClipRRect(
        borderRadius: BorderRadius.circular(round ? size : 8), child: child);
  }
}

class _EntityTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final String thumb;
  final bool round;
  final VoidCallback onTap;
  const _EntityTile({
    required this.title,
    required this.subtitle,
    required this.thumb,
    required this.onTap,
    this.round = false,
  });

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Thumb(url: thumb, round: round),
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: XColors.textDim)),
        onTap: onTap,
      );
}

class TrackListPage extends StatefulWidget {
  final String title;
  final Future<List<Track>> Function() loader;
  const TrackListPage({super.key, required this.title, required this.loader});

  @override
  State<TrackListPage> createState() => _TrackListPageState();
}

class _TrackListPageState extends State<TrackListPage> {
  late final Future<List<Track>> _f = widget.loader();

  @override
  Widget build(BuildContext context) {
    final svc = MusicService.I;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title), backgroundColor: XColors.bg),
      body: FutureBuilder<List<Track>>(
        future: _f,
        builder: (_, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError || (snap.data ?? []).isEmpty) {
            return const Center(child: Text('Tidak bisa memuat daftar lagu.'));
          }
          final tracks = snap.data!;
          return ListView.builder(
            itemCount: tracks.length + 1,
            itemBuilder: (_, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.all(12),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: XColors.primary),
                    onPressed: () => svc.setQueue(tracks, 0),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Putar semua'),
                  ),
                );
              }
              return TrackTile(track: tracks[i - 1], onTap: () => svc.setQueue(tracks, i - 1));
            },
          );
        },
      ),
    );
  }
}

// ======================================================================
// Mini player & layar pemutar

class _MiniPlayer extends StatelessWidget {
  final VoidCallback onOpen;
  const _MiniPlayer({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final svc = MusicService.I;
    final t = svc.current!;
    return GestureDetector(
      onTap: onOpen,
      child: Container(
        margin: const EdgeInsets.fromLTRB(8, 0, 8, 6),
        decoration: BoxDecoration(
          color: XColors.surface2,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 4, 4),
            child: Row(children: [
              Thumb(url: t.thumb, size: 44),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(svc.loading ? 'Memuat…' : t.artist,
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: XColors.textDim, fontSize: 12)),
                ]),
              ),
              IconButton(
                icon: Icon(svc.playing ? Icons.pause : Icons.play_arrow, size: 30),
                onPressed: svc.toggle,
              ),
              IconButton(icon: const Icon(Icons.skip_next, size: 28), onPressed: svc.next),
            ]),
          ),
          StreamBuilder<Duration>(
            stream: svc.player.positionStream,
            builder: (_, snap) {
              final p = snap.data?.inMilliseconds ?? 0;
              final d = svc.duration.inMilliseconds;
              return LinearProgressIndicator(
                value: d > 0 ? (p / d).clamp(0.0, 1.0) : null,
                minHeight: 2,
                backgroundColor: Colors.transparent,
                color: XColors.primary,
              );
            },
          ),
        ]),
      ),
    );
  }
}

class NowPlayingPage extends StatefulWidget {
  const NowPlayingPage({super.key});

  @override
  State<NowPlayingPage> createState() => _NowPlayingPageState();
}

class _NowPlayingPageState extends State<NowPlayingPage> {
  final svc = MusicService.I;
  bool _showLyrics = false;
  final _scroll = ScrollController();
  int _lastIdx = -2;
  static const _lineH = 56.0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _autoScroll(int idx, double viewport) {
    if (idx == _lastIdx || !_scroll.hasClients) return;
    _lastIdx = idx;
    final target = (idx * _lineH - viewport / 2 + _lineH / 2)
        .clamp(0.0, _scroll.position.maxScrollExtent);
    _scroll.animateTo(target,
        duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: svc,
      builder: (_, __) {
        final t = svc.current;
        if (t == null) {
          return const Scaffold(body: Center(child: Text('Tidak ada lagu.')));
        }
        return Scaffold(
          backgroundColor: XColors.bg,
          appBar: AppBar(
            backgroundColor: XColors.bg,
            leading: IconButton(
                icon: const Icon(Icons.keyboard_arrow_down, size: 32),
                onPressed: () => Navigator.pop(context)),
            title: const Text('Sedang diputar', style: TextStyle(fontSize: 14)),
            centerTitle: true,
            actions: [
              IconButton(
                icon: Icon(Icons.lyrics_outlined,
                    color: _showLyrics ? XColors.primary : null),
                tooltip: 'Lirik',
                onPressed: () => setState(() => _showLyrics = !_showLyrics),
              ),
            ],
          ),
          body: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(children: [
              Expanded(child: _showLyrics ? _lyricsView() : _artwork(t)),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    Text(t.artist, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: XColors.textDim)),
                  ]),
                ),
                IconButton(
                  icon: Icon(
                      svc.isDownloaded(t.id)
                          ? Icons.download_done
                          : (svc.progress.containsKey(t.id) ? Icons.downloading : Icons.download_outlined),
                      color: svc.isDownloaded(t.id) ? XColors.good : null),
                  onPressed: () => svc.download(t),
                ),
                IconButton(
                  icon: const Icon(Icons.playlist_add),
                  onPressed: () => showAddToPlaylist(context, t),
                ),
              ]),
              _seekBar(),
              _controls(),
              const SizedBox(height: 16),
            ]),
          ),
        );
      },
    );
  }

  Widget _artwork(Track t) => Center(
        child: AspectRatio(
          aspectRatio: 1,
          child: Thumb(url: t.thumb, size: 600, res: 544),
        ),
      );

  Widget _seekBar() {
    return StreamBuilder<Duration>(
      stream: svc.player.positionStream,
      builder: (_, snap) {
        final pos = snap.data ?? Duration.zero;
        final dur = svc.duration.inMilliseconds > 0
            ? svc.duration
            : Duration(seconds: svc.current?.durationSec ?? 0);
        final max = dur.inMilliseconds.toDouble();
        final val = pos.inMilliseconds.toDouble().clamp(0.0, max > 0 ? max : 1.0);
        return Column(children: [
          Slider(
            value: val,
            max: max > 0 ? max : 1.0,
            activeColor: XColors.primary,
            onChanged: max > 0
                ? (v) => svc.seek(Duration(milliseconds: v.toInt()))
                : null,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(fmtDur(pos.inSeconds), style: const TextStyle(color: XColors.textDim, fontSize: 12)),
              Text(fmtDur(dur.inSeconds), style: const TextStyle(color: XColors.textDim, fontSize: 12)),
            ]),
          ),
        ]);
      },
    );
  }

  Widget _controls() {
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      IconButton(iconSize: 36, icon: const Icon(Icons.skip_previous), onPressed: svc.prev),
      const SizedBox(width: 12),
      Container(
        decoration: const BoxDecoration(color: XColors.primary, shape: BoxShape.circle),
        child: svc.loading
            ? const Padding(
                padding: EdgeInsets.all(20),
                child: SizedBox(
                    width: 28, height: 28,
                    child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white)))
            : IconButton(
                iconSize: 44,
                padding: const EdgeInsets.all(10),
                icon: Icon(svc.playing ? Icons.pause : Icons.play_arrow),
                onPressed: svc.toggle),
      ),
      const SizedBox(width: 12),
      IconButton(iconSize: 36, icon: const Icon(Icons.skip_next), onPressed: svc.next),
    ]);
  }

  Widget _lyricsView() {
    if (svc.lyricsLoading) return const Center(child: CircularProgressIndicator());
    final l = svc.lyrics;
    if (l == null || (!l.hasAny)) {
      return Center(
        child: Text(
          l != null && l.instrumental
              ? 'Lagu instrumental (tanpa lirik).'
              : 'Lirik tidak ditemukan untuk lagu ini.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: XColors.textDim),
        ),
      );
    }
    if (!l.hasSynced) {
      return SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(l.plain!.trim(),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, height: 1.6)),
        ),
      );
    }
    return LayoutBuilder(builder: (_, box) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _autoScroll(svc.lyricIndex, box.maxHeight));
      return ListView.builder(
        controller: _scroll,
        itemExtent: _lineH,
        itemCount: l.synced.length,
        itemBuilder: (_, i) {
          final LyricLine line = l.synced[i];
          final active = i == svc.lyricIndex;
          return InkWell(
            onTap: () => svc.seek(line.time),
            child: Center(
              child: Text(
                line.text.isEmpty ? '♪' : line.text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                  color: active ? XColors.primary : XColors.textDim,
                ),
              ),
            ),
          );
        },
      );
    });
  }
}
