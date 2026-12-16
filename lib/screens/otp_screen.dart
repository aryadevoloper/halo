import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/auth_shell.dart';
import '../widgets/primary_button.dart';
import 'lobby_screen.dart';

/// Layar kode OTP 6 digit. Dipakai untuk daftar dan verifikasi 2 langkah.
class OtpScreen extends StatefulWidget {
  final String email;
  final String title;
  final Future<AuthResult> Function(String code) onVerify;
  final Future<void> Function() onResend;
  const OtpScreen({
    super.key,
    required this.email,
    required this.title,
    required this.onVerify,
    required this.onResend,
  });

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _info;
  int _cool = 45;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startCool();
  }

  void _startCool() {
    _cool = 45;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_cool <= 1) {
        t.cancel();
        setState(() => _cool = 0);
      } else {
        setState(() => _cool--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final code = _code.text.trim();
    if (code.length != 6) {
      setState(() => _error = 'Masukkan 6 digit kode.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      final r = await widget.onVerify(code);
      await Session.save(r.token, r.player);
      if (!mounted) return;
      openLobby(context);
    } on ApiException catch (e) {
      if (mounted) setState(() {
        _busy = false;
        _error = e.message;
      });
    } catch (_) {
      if (mounted) setState(() {
        _busy = false;
        _error = 'Terjadi kesalahan. Coba lagi.';
      });
    }
  }

  Future<void> _resend() async {
    if (_cool > 0 || _busy) return;
    setState(() {
      _error = null;
      _info = null;
    });
    try {
      await widget.onResend();
      if (!mounted) return;
      setState(() {
        _startCool();
        _info = 'Kode baru sudah dikirim.';
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Gagal mengirim ulang kode.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, letterSpacing: 1.5),
          ),
          const SizedBox(height: 8),
          Text('Kode 6 digit sudah dikirim ke ${widget.email}. Cek juga folder spam.',
              style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 14),
          TextField(
            controller: _code,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 12),
            onSubmitted: (_) => _verify(),
            decoration: const InputDecoration(hintText: '------', counterText: ''),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: C.danger, fontWeight: FontWeight.w600)),
          ],
          if (_info != null) ...[
            const SizedBox(height: 10),
            Text(_info!, style: const TextStyle(color: C.blueLight, fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: 16),
          PrimaryButton(label: 'VERIFIKASI', loading: _busy, onPressed: _verify),
          const SizedBox(height: 6),
          TextButton(
            onPressed: _cool > 0 ? null : _resend,
            child: Text(
              _cool > 0 ? 'Kirim ulang kode ($_cool dtk)' : 'Kirim ulang kode',
              style: TextStyle(color: _cool > 0 ? Colors.white38 : C.blueLight, fontWeight: FontWeight.w700),
            ),
          ),
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: const Text('Kembali', style: TextStyle(color: Colors.white54)),
          ),
        ],
      ),
    );
  }
}
