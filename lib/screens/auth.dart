import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import '../ui.dart';
import 'home.dart';

void _goHome(BuildContext context) =>
    Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const HomePage()), (_) => false);

Widget _spinner() => const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2));

/// Kerangka halaman masuk: logo di atas, isi di kartu bawah.
class _AuthFrame extends StatelessWidget {
  const _AuthFrame({required this.children, this.onBack});
  final List<Widget> children;
  final VoidCallback? onBack;
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: green,
        body: SafeArea(
          bottom: false,
          child: Column(children: [
            Expanded(
              child: Stack(children: [
                Center(child: Image.asset('icons/logo.png', width: 220)),
                if (onBack != null) IconButton(onPressed: onBack, icon: const Icon(Icons.arrow_back, color: Colors.white)),
              ]),
            ),
            Flexible(
              flex: 2,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                  ),
                  child: SingleChildScrollView(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: children),
                  ),
                ),
              ),
            ),
          ]),
        ),
      );
}

/// Langkah 1: masukkan email.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController();
  bool busy = false;

  @override
  void initState() {
    super.initState();
    resume();
  }

  @override
  void dispose() {
    email.dispose();
    super.dispose();
  }

  /// Kalau aplikasi ditutup saat menunggu kode, lanjutkan lagi.
  Future<void> resume() async {
    final p = await SharedPreferences.getInstance();
    final saved = p.getString('otpEmail') ?? '';
    final at = p.getInt('otpAt') ?? 0;
    if (!mounted || saved.isEmpty) return;
    email.text = saved;
    // kode berlaku 10 menit; lewat dari itu cukup isi emailnya saja
    if (DateTime.now().millisecondsSinceEpoch - at < 600000) open(context, CodePage(saved));
  }

  Future<void> next() async {
    final address = email.text.trim().toLowerCase();
    setState(() => busy = true);
    await attempt(context, () async {
      final r = await Api.post('/auth/otp', {'email': address});
      final p = await SharedPreferences.getInstance();
      await p.setString('otpEmail', address);
      if (r['sent'] == true) await p.setInt('otpAt', DateTime.now().millisecondsSinceEpoch);
      if (mounted) open(context, CodePage(address));
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => _AuthFrame(children: [
        const Text('Masuk ke Digora', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        const Text('Chat dan jual beli akun game. Masuk pakai email.'),
        const SizedBox(height: 16),
        TextField(
          controller: email,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          onSubmitted: (_) => next(),
          decoration: const InputDecoration(hintText: 'nama@email.com', prefixIcon: Icon(Icons.mail_outline)),
        ),
        const SizedBox(height: 16),
        FilledButton(onPressed: busy ? null : next, child: busy ? _spinner() : const Text('Lanjutkan')),
      ]);
}

/// Langkah 2: masukkan kode, dengan hitung mundur kirim ulang dari server.
class CodePage extends StatefulWidget {
  const CodePage(this.email, {super.key});
  final String email;
  @override
  State<CodePage> createState() => _CodePageState();
}

class _CodePageState extends State<CodePage> with WidgetsBindingObserver {
  final code = TextEditingController();
  DateTime? until;
  Timer? timer;
  bool busy = false;

  int get left {
    final ms = until?.difference(DateTime.now()).inMilliseconds ?? 0;
    return ms > 0 ? (ms / 1000).ceil() : 0;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
    sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    code.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) sync();
  }

  void setWait(num seconds) {
    if (mounted) setState(() => until = DateTime.now().add(Duration(seconds: seconds.toInt())));
  }

  Future<void> sync() async {
    try {
      setWait((await Api.post('/auth/status', {'email': widget.email}))['wait'] as num);
    } catch (_) {}
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    await attempt(context, action);
    if (mounted) setState(() => busy = false);
  }

  Future<void> resend() => run(() async {
        final r = await Api.post('/auth/otp', {'email': widget.email});
        setWait(r['wait'] as num);
        if (r['sent'] == true) {
          final p = await SharedPreferences.getInstance();
          await p.setInt('otpAt', DateTime.now().millisecondsSinceEpoch);
          if (mounted) toast(context, 'Kode baru dikirim');
        }
      });

  Future<void> verify() => run(() async {
        final r = await Api.post('/auth/verify', {'email': widget.email, 'code': code.text.trim()});
        final p = await SharedPreferences.getInstance();
        await p.remove('otpEmail');
        await p.remove('otpAt');
        if (r['needProfile'] == true) {
          if (mounted) await open(context, ProfileFormPage(regToken: r['regToken'] as String));
        } else {
          await Api.signIn(r['token'] as String, Map<String, dynamic>.from(r['user']));
          if (mounted) _goHome(context);
        }
      });

  String clock(int s) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = s ~/ 3600;
    return '${h > 0 ? '$h:' : ''}${two(s % 3600 ~/ 60)}:${two(s % 60)}';
  }

  @override
  Widget build(BuildContext context) => _AuthFrame(onBack: () => Navigator.pop(context), children: [
        const Text('Masukkan kode', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text('Kode 6 angka dikirim ke ${widget.email}. Cek juga folder spam.'),
        const SizedBox(height: 16),
        TextField(
          controller: code,
          keyboardType: TextInputType.number,
          maxLength: 6,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 26, letterSpacing: 10),
          onChanged: (v) {
            if (v.length == 6) verify();
          },
          decoration: const InputDecoration(counterText: '', hintText: '······'),
        ),
        const SizedBox(height: 16),
        FilledButton(onPressed: busy ? null : verify, child: busy ? _spinner() : const Text('Verifikasi')),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: busy || left > 0 ? null : resend,
          icon: Icon(left > 0 ? Icons.timer_outlined : Icons.refresh),
          label: Text(left > 0 ? 'Kirim ulang dalam ${clock(left)}' : 'Kirim ulang kode'),
        ),
      ]);
}

/// Dipakai untuk daftar akun baru (regToken diisi) dan edit profil.
class ProfileFormPage extends StatefulWidget {
  const ProfileFormPage({super.key, this.regToken});
  final String? regToken;
  @override
  State<ProfileFormPage> createState() => _ProfileFormPageState();
}

class _ProfileFormPageState extends State<ProfileFormPage> {
  late final bool isNew = widget.regToken != null;
  late final Map<String, dynamic> old = isNew ? {} : Api.me;
  late final name = TextEditingController(text: '${old['name'] ?? ''}');
  late final username = TextEditingController(text: '${old['username'] ?? ''}');
  late final age = TextEditingController(text: '${old['age'] ?? ''}');
  late final bio = TextEditingController(text: '${old['bio'] ?? ''}');
  late String gender = '${old['gender'] ?? 'rahasia'}';
  late String photo = '${old['photo'] ?? ''}';
  late bool hideAge = old['hideAge'] == true;
  bool busy = false;

  @override
  void dispose() {
    for (final c in [name, username, age, bio]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> pickPhoto() async {
    await attempt(context, () async {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 640, imageQuality: 75);
      if (x == null) return;
      final url = await Api.upload(await x.readAsBytes(), widget.regToken);
      if (mounted) setState(() => photo = url);
    });
  }

  Future<void> save() async {
    final years = int.tryParse(age.text.trim());
    if (years == null) return toast(context, 'Umur wajib diisi');
    setState(() => busy = true);
    await attempt(context, () async {
      final body = {
        'name': name.text.trim(),
        'username': username.text.trim().toLowerCase(),
        'gender': gender,
        'age': years,
        'photo': photo,
        if (!isNew) 'bio': bio.text.trim(),
        if (!isNew) 'hideAge': hideAge,
      };
      if (isNew) {
        final r = await Api.post('/auth/register', body, widget.regToken);
        await Api.signIn(r['token'] as String, Map<String, dynamic>.from(r['user']));
        if (mounted) _goHome(context);
      } else {
        await Api.setMe(Map<String, dynamic>.from(await Api.post('/me', body)));
        if (mounted) Navigator.pop(context);
      }
    });
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: digoraBar(isNew ? 'Buat akun' : 'Edit profil'),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Center(
            child: GestureDetector(
              onTap: pickPhoto,
              child: Stack(children: [
                Avatar(name.text, photo, radius: 56),
                const Positioned(
                  right: 0,
                  bottom: 0,
                  child: CircleAvatar(radius: 18, backgroundColor: amber, child: Icon(Icons.camera_alt, size: 18, color: deepGreen)),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 24),
          TextField(controller: name, maxLength: 40, textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nama')),
          TextField(controller: username, maxLength: 20, autocorrect: false,
              decoration: const InputDecoration(labelText: 'Username', prefixText: '@')),
          const Text('Jenis kelamin'),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'pria', label: Text('Pria')),
              ButtonSegment(value: 'wanita', label: Text('Wanita')),
              ButtonSegment(value: 'rahasia', label: Text('Rahasia')),
            ],
            selected: {gender},
            onSelectionChanged: (s) => setState(() => gender = s.first),
          ),
          const SizedBox(height: 16),
          TextField(controller: age, keyboardType: TextInputType.number, maxLength: 3,
              decoration: const InputDecoration(labelText: 'Umur (wajib)')),
          if (!isNew) ...[
            TextField(controller: bio, maxLength: 150, maxLines: 2, decoration: const InputDecoration(labelText: 'Bio')),
            SwitchListTile(title: const Text('Sembunyikan umur'), value: hideAge, onChanged: (v) => setState(() => hideAge = v)),
          ],
          const SizedBox(height: 12),
          FilledButton(onPressed: busy ? null : save, child: Text(isNew ? 'Daftar' : 'Simpan')),
        ]),
      );
}
