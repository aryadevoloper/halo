import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/countries.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/auth_shell.dart';
import '../widgets/country_picker.dart';
import '../widgets/primary_button.dart';
import 'forgot_screen.dart';
import 'lobby_screen.dart';
import 'otp_screen.dart';

final emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Masuk atau Daftar memakai email.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _register = false;
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _name = TextEditingController();
  String? _gender;
  Country _country = countries.first;
  bool _hide = true;
  bool _busy = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    _name.dispose();
    super.dispose();
  }

  void _fail(String msg) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = msg;
      _info = null;
    });
  }

  void _setTab(bool reg) => setState(() {
        _register = reg;
        _error = null;
        _info = null;
      });

  Future<void> _pickCountry() async {
    final c = await showCountryPicker(context);
    if (c != null) setState(() => _country = c);
  }

  Future<void> _submit() => _register ? _doRegister() : _doLogin();

  Future<void> _doLogin() async {
    final email = _email.text.trim().toLowerCase();
    final pass = _pass.text;
    if (!emailRe.hasMatch(email)) {
      _fail('Email tidak valid.');
      return;
    }
    if (pass.isEmpty) {
      _fail('Isi kata sandi.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      final r = await Api.login(email, pass);
      if (!mounted) return;
      if (r.needOtp) {
        setState(() => _busy = false);
        Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => OtpScreen(
            email: email,
            title: 'VERIFIKASI 2 LANGKAH',
            onVerify: (c) => Api.loginVerify(email, c),
            onResend: () async {
              await Api.login(email, pass);
            },
          ),
        ));
      } else {
        await Session.save(r.auth!.token, r.auth!.player);
        if (!mounted) return;
        openLobby(context);
      }
    } on ApiException catch (e) {
      _fail(e.message);
    } catch (_) {
      _fail('Terjadi kesalahan. Coba lagi.');
    }
  }

  Future<void> _doRegister() async {
    final email = _email.text.trim().toLowerCase();
    final pass = _pass.text;
    final name = _name.text.trim();
    if (!emailRe.hasMatch(email)) {
      _fail('Email tidak valid.');
      return;
    }
    if (pass.length < 8) {
      _fail('Kata sandi minimal 8 karakter.');
      return;
    }
    if (name.length < 3) {
      _fail('Nama minimal 3 karakter.');
      return;
    }
    if (_gender == null) {
      _fail('Pilih gender dulu.');
      return;
    }
    final gender = _gender!;
    final country = _country.code;
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    Future<void> start() => Api.registerStart(
          email: email,
          password: pass,
          name: name,
          gender: gender,
          country: country,
        );
    try {
      await start();
      if (!mounted) return;
      setState(() => _busy = false);
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => OtpScreen(
          email: email,
          title: 'VERIFIKASI EMAIL',
          onVerify: (c) => Api.registerVerify(email, c),
          onResend: start,
        ),
      ));
    } on ApiException catch (e) {
      _fail(e.message);
    } catch (_) {
      _fail('Terjadi kesalahan. Coba lagi.');
    }
  }

  Future<void> _forgot() async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ForgotScreen(initialEmail: _email.text.trim())),
    );
    if (ok == true && mounted) {
      setState(() {
        _register = false;
        _pass.clear();
        _error = null;
        _info = 'Kata sandi diubah. Silakan masuk.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(child: _Tab(label: 'MASUK', on: !_register, onTap: () => _setTab(false))),
            const SizedBox(width: 8),
            Expanded(child: _Tab(label: 'DAFTAR', on: _register, onTap: () => _setTab(true))),
          ]),
          const SizedBox(height: 14),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(labelText: 'Email', isDense: true),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _pass,
            obscureText: _hide,
            textInputAction: _register ? TextInputAction.next : TextInputAction.done,
            onSubmitted: (_) {
              if (!_register) _submit();
            },
            decoration: InputDecoration(
              labelText: _register ? 'Kata sandi (min. 8 karakter)' : 'Kata sandi',
              isDense: true,
              suffixIcon: IconButton(
                icon: Icon(_hide ? Icons.visibility_off : Icons.visibility, size: 20),
                onPressed: () => setState(() => _hide = !_hide),
              ),
            ),
          ),
          if (_register) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              maxLength: 16,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(labelText: 'Nama karakter', isDense: true, counterText: ''),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: _GenderButton(
                  label: 'Laki-laki',
                  icon: Icons.male,
                  selected: _gender == 'male',
                  onTap: () => setState(() => _gender = 'male'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _GenderButton(
                  label: 'Perempuan',
                  icon: Icons.female,
                  selected: _gender == 'female',
                  onTap: () => setState(() => _gender = 'female'),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: _pickCountry,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF0E1A3A),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: C.line),
                ),
                child: Row(children: [
                  Text(_country.flag, style: const TextStyle(fontSize: 24)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(_country.name)),
                  const Icon(Icons.arrow_drop_down, color: Colors.white54),
                ]),
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: C.danger, fontWeight: FontWeight.w600)),
          ],
          if (_info != null) ...[
            const SizedBox(height: 10),
            Text(_info!, style: const TextStyle(color: C.blueLight, fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: 16),
          PrimaryButton(
            label: _register ? 'DAFTAR' : 'MASUK',
            loading: _busy,
            onPressed: _submit,
          ),
          if (!_register)
            TextButton(
              onPressed: _busy ? null : _forgot,
              child: const Text('Lupa kata sandi?',
                  style: TextStyle(color: C.blueLight, fontWeight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;
  const _Tab({required this.label, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? C.blue.withAlpha(70) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: on ? C.blueLight : C.line, width: on ? 2 : 1),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontStyle: FontStyle.italic,
            letterSpacing: 1.5,
            color: on ? Colors.white : Colors.white54,
          ),
        ),
      ),
    );
  }
}

class _GenderButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _GenderButton({required this.label, required this.icon, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: selected ? C.blue.withAlpha(70) : const Color(0xFF0E1A3A),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? C.blueLight : C.line, width: selected ? 2 : 1),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: selected ? Colors.white : Colors.white54),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(fontWeight: FontWeight.w700, color: selected ? Colors.white : Colors.white70)),
          ],
        ),
      ),
    );
  }
}
