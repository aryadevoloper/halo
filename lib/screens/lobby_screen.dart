import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/countries.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'auth_screen.dart';

void openLobby(BuildContext context) {
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const LobbyScreen()),
    (_) => false,
  );
}

/// Lobi bergaya MOBA mobile: profil + mata uang di atas, menu kiri,
/// tombol BATTLE kanan bawah, navigasi bawah (Toko, Hero, dll).
class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key});

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  static const _modes = ['Klasik', 'Ranked', 'Brawl'];
  int _mode = 0;

  void _soon(String title, [String? msg]) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0B1330),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontStyle: FontStyle.italic)),
        content: Text(msg ?? 'Fitur ini segera hadir.'),
        actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK'))],
      ),
    );
  }

  void _catalog(String title, List<String> tabs, {required bool priced}) {
    showDialog<void>(
      context: context,
      builder: (_) => _CatalogDialog(title: title, tabs: tabs, priced: priced),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Session.player;
    if (p == null) return const Scaffold();
    final h = MediaQuery.sizeOf(context).height;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/loading_bg.jpg', fit: BoxFit.cover),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x99030612), Color(0x33030612), Color(0xF0030612)],
              ),
            ),
          ),
          // Panggung hero (sementara logo, nanti diganti model hero)
          Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 40),
              child: Opacity(opacity: 0.85, child: Image.asset('assets/images/logo_ec.png', height: h * 0.4)),
            ),
          ),
          SafeArea(
            child: Stack(
              fit: StackFit.expand,
              children: [
                // ---- bar atas ----
                Positioned(
                  top: 6,
                  left: 12,
                  right: 12,
                  child: Row(
                    children: [
                      _ProfileCard(p: p, onTap: _openSettings),
                      const Spacer(),
                      _Currency(value: p.gold, icon: const _CoinIcon()),
                      const SizedBox(width: 8),
                      _Currency(value: p.diamonds, icon: const _GemIcon()),
                      const SizedBox(width: 8),
                      _RoundBtn(icon: Icons.mail_outline, onTap: () => _soon('Pesan', 'Belum ada pesan.')),
                      const SizedBox(width: 6),
                      _RoundBtn(icon: Icons.settings, onTap: _openSettings),
                    ],
                  ),
                ),
                // ---- menu kiri ----
                Positioned(
                  left: 12,
                  top: 78,
                  child: Column(
                    children: [
                      _SideBtn(icon: Icons.campaign, label: 'Event', onTap: () => _soon('Event')),
                      const SizedBox(height: 12),
                      _SideBtn(icon: Icons.assignment, label: 'Misi', onTap: () => _soon('Misi')),
                      const SizedBox(height: 12),
                      _SideBtn(icon: Icons.emoji_events, label: 'Peringkat', onTap: () => _soon('Peringkat')),
                    ],
                  ),
                ),
                // ---- mode + BATTLE ----
                Positioned(
                  right: 16,
                  bottom: 76,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < _modes.length; i++) ...[
                            if (i > 0) const SizedBox(width: 6),
                            _ModeChip(label: _modes[i], on: _mode == i, onTap: () => setState(() => _mode = i)),
                          ],
                        ],
                      ),
                      const SizedBox(height: 10),
                      GestureDetector(
                        onTap: () => _soon('Battle', 'Mode ${_modes[_mode]} 5v5 belum bisa dimainkan. Matchmaking dan gameplay masih dalam pengerjaan.'),
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.skewX(-0.25),
                          child: Container(
                            width: 230,
                            height: 62,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [C.blue, C.blueLight]),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.white54, width: 2),
                              boxShadow: [BoxShadow(color: C.blue.withAlpha(150), blurRadius: 22)],
                            ),
                            child: const Text(
                              'BATTLE',
                              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, letterSpacing: 3),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // ---- navigasi bawah ----
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    height: 62,
                    decoration: const BoxDecoration(
                      color: Color(0xDD060B1C),
                      border: Border(top: BorderSide(color: C.line)),
                    ),
                    child: Row(
                      children: [
                        _NavItem(icon: Icons.storefront, label: 'Toko', onTap: () => _catalog('TOKO', const ['Hero', 'Skin', 'Emblem', 'Diamond'], priced: true)),
                        _NavItem(icon: Icons.military_tech, label: 'Hero', onTap: () => _catalog('HERO', const ['Semua', 'Tank', 'Fighter', 'Mage', 'Marksman', 'Support'], priced: false)),
                        _NavItem(icon: Icons.inventory_2, label: 'Inventori', onTap: () => _catalog('INVENTORI', const ['Skin', 'Emblem', 'Item'], priced: false)),
                        _NavItem(icon: Icons.casino, label: 'Undian', onTap: () => _soon('Undian')),
                        _NavItem(icon: Icons.groups, label: 'Tim', onTap: () => _soon('Tim', 'Buat tim 5 pemain di sini. Segera hadir.')),
                        _NavItem(icon: Icons.people, label: 'Teman', onTap: () => _soon('Teman')),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openSettings() {
    showDialog<void>(context: context, builder: (_) => const _SettingsDialog());
  }
}

// ---------------- komponen kecil ----------------

String _shortId(String id) {
  final s = id.startsWith('p_') ? id.substring(2) : id;
  return (s.length > 6 ? s.substring(0, 6) : s).toUpperCase();
}

class _ProfileCard extends StatelessWidget {
  final Player p;
  final VoidCallback onTap;
  const _ProfileCard({required this.p, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
        decoration: BoxDecoration(
          color: const Color(0xAA060B1C),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: C.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(colors: [C.blue, C.blueLight]),
                border: Border.all(color: Colors.white70, width: 2),
              ),
              child: Icon(p.gender == 'female' ? Icons.female : Icons.male, size: 26),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${flagOf(p.country)}  ${p.name}', style: const TextStyle(fontWeight: FontWeight.w800)),
                Text('Lv.${p.level}  ·  ID ${_shortId(p.id)}', style: const TextStyle(fontSize: 11, color: Colors.white60)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CoinIcon extends StatelessWidget {
  const _CoinIcon();
  @override
  Widget build(BuildContext context) => Container(
        width: 20,
        height: 20,
        alignment: Alignment.center,
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFE9B44C)),
        child: const Text('B', style: TextStyle(color: Color(0xFF5A3C00), fontSize: 12, fontWeight: FontWeight.w900)),
      );
}

class _GemIcon extends StatelessWidget {
  const _GemIcon();
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 20,
        height: 20,
        child: Center(
          child: Transform.rotate(
            angle: 0.785398,
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(color: C.blueLight, border: Border.all(color: Colors.white, width: 1.5)),
            ),
          ),
        ),
      );
}

class _Currency extends StatelessWidget {
  final int value;
  final Widget icon;
  const _Currency({required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 5, 12, 5),
      decoration: BoxDecoration(
        color: const Color(0xAA060B1C),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: C.line),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        icon,
        const SizedBox(width: 6),
        Text('$value', style: const TextStyle(fontWeight: FontWeight.w800)),
      ]),
    );
  }
}

class _RoundBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _RoundBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xAA060B1C),
          border: Border.all(color: C.line),
        ),
        child: Icon(icon, size: 20, color: C.silver),
      ),
    );
  }
}

class _SideBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _SideBtn({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: const Color(0xAA060B1C),
            border: Border.all(color: C.blueLight.withAlpha(120)),
          ),
          child: Icon(icon, color: C.blueLight),
        ),
        const SizedBox(height: 3),
        Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, shadows: [Shadow(color: Colors.black, blurRadius: 4)])),
      ]),
    );
  }
}

class _ModeChip extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;
  const _ModeChip({required this.label, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: on ? C.blue.withAlpha(190) : const Color(0xAA060B1C),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: on ? Colors.white70 : C.line),
        ),
        child: Text(label, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: on ? Colors.white : Colors.white60)),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _NavItem({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: C.silver, size: 26),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

// ---------------- dialog katalog (Toko / Hero / Inventori) ----------------

class _CatalogDialog extends StatefulWidget {
  final String title;
  final List<String> tabs;
  final bool priced;
  const _CatalogDialog({required this.title, required this.tabs, required this.priced});

  @override
  State<_CatalogDialog> createState() => _CatalogDialogState();
}

class _CatalogDialogState extends State<_CatalogDialog> {
  int _tab = 0;
  String? _note;

  String _price(int i) => widget.tabs[_tab] == 'Diamond' ? 'Rp ${(i + 1) * 15}.000' : '${(i + 1) * 2000} BP';

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      backgroundColor: const Color(0xFF0B1330),
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 680, maxHeight: size.height * 0.88),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(children: [
                Text(widget.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, letterSpacing: 1.5)),
                const Spacer(),
                IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close)),
              ]),
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (var i = 0; i < widget.tabs.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _ModeChip(label: widget.tabs[i], on: _tab == i, onTap: () => setState(() => _tab = i)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: GridView.count(
                  crossAxisCount: 4,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.05,
                  children: [
                    for (var i = 0; i < 8; i++)
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => _note = widget.priced ? 'Pembelian belum tersedia.' : 'Belum ada item.'),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: C.line),
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xFF16275A), Color(0xFF0B1330)],
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(widget.priced ? Icons.shield_outlined : Icons.lock_outline, size: 34, color: C.blueLight),
                              const SizedBox(height: 6),
                              Text('${widget.tabs[_tab]} ${i + 1}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                              if (widget.priced)
                                Container(
                                  margin: const EdgeInsets.only(top: 6),
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(color: C.blue.withAlpha(90), borderRadius: BorderRadius.circular(10)),
                                  child: Text(_price(i), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(_note ?? 'Isi contoh. Belum terhubung ke server.', style: const TextStyle(fontSize: 12, color: Colors.white54)),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------- pengaturan ----------------

class _SettingsDialog extends StatefulWidget {
  const _SettingsDialog();

  @override
  State<_SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<_SettingsDialog> {
  bool _tf = Session.player?.twofa ?? false;
  bool _busy = false;
  String? _err;

  Future<void> _toggle(bool v) async {
    final t = Session.token;
    if (t == null) return;
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final p = await Api.setTwoFa(t, v);
      await Session.save(t, p);
      if (mounted) setState(() {
        _tf = p.twofa;
        _busy = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() {
        _busy = false;
        _err = e.message;
      });
    }
  }

  Future<void> _logout() async {
    await Session.clear();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AuthScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Session.player;
    return Dialog(
      backgroundColor: const Color(0xFF0B1330),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('PENGATURAN', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, letterSpacing: 1.5)),
              const SizedBox(height: 10),
              Text(p?.email ?? 'Akun tanpa email', style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Verifikasi 2 langkah', style: TextStyle(fontWeight: FontWeight.w700)),
                subtitle: const Text('Minta kode OTP ke email setiap masuk.'),
                value: _tf,
                onChanged: (_busy || p?.email == null) ? null : _toggle,
              ),
              if (_err != null) Text(_err!, style: const TextStyle(color: C.danger, fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _logout,
                icon: const Icon(Icons.logout),
                label: const Text('Keluar'),
              ),
              TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Tutup')),
            ],
          ),
        ),
      ),
    );
  }
}
