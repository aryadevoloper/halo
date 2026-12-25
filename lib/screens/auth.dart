import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api.dart';
import '../ui.dart';
import 'home.dart';

void _goHome(BuildContext context) =>
    Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const HomePage()), (_) => false);

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController(), code = TextEditingController();
  bool sent = false, busy = false;

  @override
  void dispose() {
    email.dispose();
    code.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    await attempt(context, action);
    if (mounted) setState(() => busy = false);
  }

  Future<void> sendCode() => run(() async {
        await Api.post('/auth/otp', {'email': email.text.trim()});
        if (mounted) setState(() => sent = true);
      });

  Future<void> verify() => run(() async {
        final r = await Api.post('/auth/verify', {'email': email.text.trim(), 'code': code.text.trim()});
        if (r['needProfile'] == true) {
          if (mounted) await open(context, ProfileFormPage(regToken: r['regToken'] as String));
        } else {
          await Api.signIn(r['token'] as String, Map<String, dynamic>.from(r['user']));
          if (mounted) _goHome(context);
        }
      });

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: green,
        body: SafeArea(
          child: Column(children: [
            Expanded(child: Center(child: Image.asset('icons/logo.png', width: 220))),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              ),
              child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  Text(sent ? 'Masukkan kode' : 'Masuk ke Digora',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(sent ? 'Kode 6 angka dikirim ke ${email.text.trim()}' : 'Chat dan jual beli akun game. Masuk pakai email.'),
                  const SizedBox(height: 16),
                  if (!sent)
                    TextField(
                      controller: email,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      decoration: const InputDecoration(hintText: 'nama@email.com', prefixIcon: Icon(Icons.mail_outline)),
                    )
                  else
                    TextField(
                      controller: code,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 26, letterSpacing: 10),
                      decoration: const InputDecoration(counterText: '', hintText: '······'),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: busy ? null : (sent ? verify : sendCode),
                    child: busy
                        ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(sent ? 'Verifikasi' : 'Kirim kode OTP'),
                  ),
                  if (sent)
                    TextButton(onPressed: busy ? null : () => setState(() { sent = false; code.clear(); }), child: const Text('Ganti email')),
                ]),
              ),
            ),
          ]),
        ),
      );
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
