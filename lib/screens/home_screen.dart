import 'dart:async';
import 'package:flutter/material.dart';
import '../services/game_store.dart';
import '../services/native_bridge.dart';
import '../theme.dart';
import '../widgets/app_picker.dart';
import '../widgets/game_card.dart';
import '../widgets/hud_bar.dart';
import '../widgets/info_sheets.dart';
import 'musik.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final _pc = PageController(viewportFraction: 0.42);
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(seconds: 2))
        ..repeat(reverse: true);

  List<InstalledApp> _all = [];
  List<String> _added = [];
  DeviceStats _stats = DeviceStats.empty;
  Timer? _timer;
  bool _loading = true;
  bool _busy = false;
  int _sel = 0;
  int _tickN = 0;
  final Map<String, int> _play = {};

  List<InstalledApp> get _games => _all
      .where((a) => knownGames.containsKey(a.package) || _added.contains(a.package))
      .toList();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkRoute();
    _load();
    _tick();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pulse.dispose();
    _timer?.cancel();
    _pc.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load();
      _checkRoute();
    }
  }

  Future<void> _load() async {
    final apps = await NativeBridge.apps();
    final added = await GameStore.added();
    if (!mounted) return;
    setState(() {
      _all = apps;
      _added = added;
      _loading = false;
      if (_sel >= _games.length) _sel = 0;
    });
  }

  Future<void> _tick() async {
    final s = await NativeBridge.stats();
    if (mounted) setState(() => _stats = s);
    // Waktu main game yang dipilih, diperbarui tiap 10 detik
    if (_tickN++ % 10 == 0) {
      final g = _games;
      if (g.isNotEmpty && _sel < g.length) {
        final pkg = g[_sel].package;
        final t = await NativeBridge.playTime(pkg);
        if (mounted) setState(() => _play[pkg] = t);
      }
    }
  }

  String _fmtPlay(int sec) {
    if (sec < 60) return '${sec}s';
    final m = sec ~/ 60;
    if (m < 60) return '${m}m';
    return '${m ~/ 60}j ${m % 60}m';
  }

  Future<void> _add() async {
    final taken = _games.map((e) => e.package).toSet();
    final candidates = _all.where((a) => !taken.contains(a.package)).toList();
    final picked = await showAppPicker(context, candidates);
    if (picked == null) return;
    await GameStore.add(picked.package);
    await _load();
    final idx = _games.indexWhere((g) => g.package == picked.package);
    if (idx >= 0 && _pc.hasClients) {
      _pc.animateToPage(idx,
          duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
    }
  }

  Future<void> _remove(InstalledApp g) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: XColors.surface,
        title: const Text('Hapus dari daftar?'),
        content: Text('${g.name} tidak dihapus dari HP, hanya dari daftar XBoost.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok == true) {
      await GameStore.remove(g.package);
      await _load();
    }
  }

  /// Mulai: fokuskan HP ke game (tutup latar belakang, Jangan Ganggu,
  /// overlay FPS + CPU), lalu buka game.
  Future<void> _start(InstalledApp g) async {
    if (_busy) return;
    setState(() => _busy = true);
    await NativeBridge.boost(package: g.package);
    final ok = await NativeBridge.launch(g.package);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      await NativeBridge.stopBoost();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Gagal membuka game')));
    }
  }

  void _music() {
    if (MusikScreen.isOpen) return;
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const MusikScreen()));
  }

  /// Logo musik mengambang bisa meminta "buka menu musik".
  Future<void> _checkRoute() async {
    final r = await NativeBridge.consumeRoute();
    if (r == 'music' && mounted) _music();
  }

  @override
  Widget build(BuildContext context) {
    final games = _games;
    final pad = MediaQuery.of(context).padding;
    return Scaffold(
      backgroundColor: XColors.bg,
      body: LayoutBuilder(builder: (_, box) {
        final w = box.maxWidth;
        final h = box.maxHeight;
        return Stack(children: [
          // latar: dibentangkan penuh supaya bingkai & panggung selalu pas
          Positioned.fill(
            child: Image.asset('assets/images/bg_home.webp', fit: BoxFit.fill),
          ),
          // tiga kotak status tetap di dalam bingkai atas
          // kiri: CPU + RAM
          Positioned(
            left: w * 0.215,
            width: w * 0.145,
            top: h * 0.012,
            height: h * 0.08,
            child: Center(child: HudLeft(stats: _stats)),
          ),
          // tengah (kotak kecil yang lebih tinggi): suhu, baterai, sinyal
          Positioned(
            left: w * 0.39,
            width: w * 0.22,
            top: h * 0.004,
            height: h * 0.055,
            child: Center(child: HudCenter(stats: _stats)),
          ),
          // kanan: ROM + FPS
          Positioned(
            left: w * 0.64,
            width: w * 0.145,
            top: h * 0.012,
            height: h * 0.08,
            child: Center(child: HudRight(stats: _stats)),
          ),
          // tombol musik & tambah di kotak pojok
          Positioned(
            left: w * 0.115 - h * 0.062,
            top: h * 0.012,
            child: _iconButton(Icons.music_note_rounded, _music, h * 0.08),
          ),
          Positioned(
            left: w * 0.885 - h * 0.062,
            top: h * 0.012,
            child: _iconButton(Icons.add, _loading ? null : _add, h * 0.08),
          ),
          // kartu game berdiri di atas panggung
          Positioned(
            top: h * 0.17,
            left: 0,
            right: 0,
            height: h * 0.54,
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : games.isEmpty
                    ? _empty()
                    : _stage(games),
          ),
          // footer
          Positioned(
            left: pad.left + 14,
            right: pad.right + 14,
            bottom: pad.bottom + 6,
            height: 36,
            child: _footer(),
          ),
        ]);
      }),
    );
  }

  Widget _iconButton(IconData icon, VoidCallback? onTap, double bh) {
    final bw = bh * 1.55;
    return GestureDetector(
      onTap: onTap,
      child: Transform(
        transform: Matrix4.skewX(-0.22),
        child: Container(
          width: bw,
          height: bh,
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.45),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: XColors.primary, width: 1.2),
          ),
          child: Transform(
              transform: Matrix4.skewX(0.22),
              alignment: Alignment.center,
              child: Icon(icon, color: Colors.white, size: bh * 0.62)),
        ),
      ),
    );
  }

  Widget _stage(List<InstalledApp> games) {
    return LayoutBuilder(builder: (_, box) {
      return Stack(alignment: Alignment.center, children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          bottom: 0,
          child: PageView.builder(
            controller: _pc,
            clipBehavior: Clip.none,
            itemCount: games.length,
            onPageChanged: (i) => setState(() => _sel = i),
            itemBuilder: (_, i) {
              final g = games[i];
              final isAdded = _added.contains(g.package) && !knownGames.containsKey(g.package);
              return AnimatedBuilder(
                animation: Listenable.merge([_pc, _pulse]),
                builder: (_, child) {
                  double page = _sel.toDouble();
                  if (_pc.hasClients && _pc.position.haveDimensions) {
                    page = _pc.page ?? page;
                  }
                  final delta = (i - page).clamp(-1.6, 1.6).toDouble();
                  final d = delta.abs().clamp(0.0, 1.0).toDouble();
                  return Opacity(
                    opacity: 1 - d * 0.5,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0012)
                        ..rotateY(delta * 0.5)
                        ..scale(1 - d * 0.16),
                      child: child,
                    ),
                  );
                },
                child: AnimatedBuilder(
                  animation: _pulse,
                  builder: (_, __) => GameCard(
                    app: g,
                    selected: i == _sel,
                    added: isAdded,
                    busy: _busy,
                    playTime: _fmtPlay(_play[g.package] ?? 0),
                    glow: _pulse.value,
                    onStart: () => _start(g),
                    onTap: () {
                      if (i != _sel) {
                        _pc.animateToPage(i,
                            duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
                      }
                    },
                    onLongPress: _added.contains(g.package) ? () => _remove(g) : null,
                  ),
                ),
              );
            },
          ),
        ),
      ]);
    });
  }

  Widget _empty() {
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.sports_esports, size: 52, color: XColors.primary),
        const SizedBox(height: 8),
        const Text('Belum ada game terdaftar',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        const Text('Game populer tampil otomatis kalau terpasang.\nTekan + untuk menambah game lain.',
            textAlign: TextAlign.center, style: TextStyle(color: XColors.textDim)),
      ]),
    );
  }

  Widget _footer() {
    return SizedBox(
      height: 44,
      child: Stack(alignment: Alignment.center, children: [
        Image.asset('assets/images/xboost_wordmark.png', height: 30),
        Align(
          alignment: Alignment.centerRight,
          child: GestureDetector(
            onTap: () => showCreditDialog(context),
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: XColors.primary.withOpacity(0.15),
                border: Border.all(color: XColors.primary, width: 1.5),
              ),
              child: const Icon(Icons.info_outline, size: 20, color: Colors.white),
            ),
          ),
        ),
        // logo X di pojok kiri bawah
        Align(
          alignment: Alignment.centerLeft,
          child: Image.asset('assets/images/xlogo.png', height: 24),
        ),
      ]),
    );
  }
}
