import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api.dart';
import '../core/theme.dart';
import '../widgets/auth_shell.dart';
import '../widgets/primary_button.dart';
import 'auth_screen.dart' show emailRe;

/// Lupa kata sandi: kirim kode ke email, lalu atur kata sandi baru.
class ForgotScreen extends StatefulWidget {
  final String initialEmail;
  const ForgotScreen({super.key, this.initialEmail = ''});

  @override
  State<ForgotScreen> createState() => _ForgotScreenState();
}

class _ForgotScreenState extends State<ForgotScreen> {
  late final TextEditingController _email = TextEditingController(text: widget.initialEmail);
  final _code = TextEditingController();
  final _pass = TextEditingController();
  bool _sent = false;
  bool _hide = true;
  bool _busy = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _pass.dispose();
    super.dispose();
  }

  void _fail(String m) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = m;
      _info = null;
    });
  }

  Future<void> _sendCode() async {
    final email = _email.text.trim().toLowerCase();
    if (!emailRe.hasMatch(email)) {
      _fail('Email tidak valid.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      await Api.forgot(email);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _sent = true;
        _info = 'Jika email terdaftar, kode sudah dikirim.';
      });
    } on ApiException catch (e) {
      _fail(e.message);
    } catch (_) {
      _fail('Terjadi kesalahan. Coba lagi.');
    }
  }

  Future<void> _reset() async {
    final email = _email.text.trim().toLowerCase();
    if (_code.text.trim().length != 6) {
      _fail('Masukkan 6 digit kode.');
      return;
    }
    if (_pass.text.length < 8) {
      _fail('Kata sandi baru minimal 8 karakter.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      await Api.reset(email, _code.text.trim(), _pass.text);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      _fail(e.message);
    } catch (_) {
      _fail('Terjadi kesalahan. Coba lagi.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'LUPA KATA SANDI',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, letterSpacing: 1.5),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _email,
            enabled: !_sent,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Email akun', isDense: true),
          ),
          if (_sent) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'Kode 6 digit', isDense: true, counterText: ''),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _pass,
              obscureText: _hide,
              decoration: InputDecoration(
                labelText: 'Kata sandi baru (min. 8 karakter)',
                isDense: true,
                suffixIcon: IconButton(
                  icon: Icon(_hide ? Icons.visibility_off : Icons.visibility, size: 20),
                  onPressed: () => setState(() => _hide = !_hide),
                ),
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
            label: _sent ? 'UBAH KATA SANDI' : 'KIRIM KODE',
            loading: _busy,
            onPressed: _sent ? _reset : _sendCode,
          ),
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
            child: const Text('Kembali', style: TextStyle(color: Colors.white54)),
          ),
        ],
      ),
    );
  }
}
