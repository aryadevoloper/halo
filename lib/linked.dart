import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api.dart';
import 'screens/chat.dart';
import 'screens/rooms.dart';
import 'ui.dart';

final _link = RegExp(r'https?://\S+|(?<![\w./@])aryagame\.my\.id/\S+|(?<![\w.])(?:dm\.me/|@)[a-zA-Z0-9_]{3,20}');

/// Teks dengan link biru: URL, @user (profil), dm.me/user (chat).
class LinkedText extends StatefulWidget {
  const LinkedText(this.text, {super.key, this.style, this.align});
  final String text;
  final TextStyle? style;
  final TextAlign? align;
  @override
  State<LinkedText> createState() => _LinkedTextState();
}

class _LinkedTextState extends State<LinkedText> {
  final taps = <TapGestureRecognizer>[];

  void clear() {
    for (final t in taps) {
      t.dispose();
    }
    taps.clear();
  }

  @override
  void dispose() {
    clear();
    super.dispose();
  }

  Future<void> go(String tapped) => attempt(context, () async {
        final link = tapped.startsWith('aryagame.') ? 'https://$tapped' : tapped;
        final chat = link.startsWith('dm.me/');
        var name = '';
        if (chat || link.startsWith('@')) {
          name = link.substring(chat ? 6 : 1);
        } else if (link.startsWith('$baseUrl/')) {
          name = link.substring(baseUrl.length + 1);
        }
        if (!RegExp(r'^[a-zA-Z0-9_]{3,20}$').hasMatch(name)) {
          await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
          return;
        }
        final r = await Api.get('/resolve?u=${name.toLowerCase()}');
        if (!mounted) return;
        final u = r['user'] as Map<String, dynamic>?;
        if (u == null) {
          await open(context, ChatPage(r['chat'] as Map<String, dynamic>));
        } else if (u['id'] == Api.me['id']) {
          toast(context, 'Itu akunmu sendiri');
        } else if (chat) {
          await startChat(context, '${u['id']}');
        } else {
          await open(context, UserPage('${u['id']}', initial: u));
        }
      });

  @override
  Widget build(BuildContext context) {
    clear();
    final dark = Theme.of(context).brightness == Brightness.dark;
    final blue = TextStyle(color: dark ? const Color(0xFF6AB0FF) : const Color(0xFF1565D8));
    final spans = <InlineSpan>[];
    widget.text.splitMapJoin(_link, onMatch: (m) {
      final raw = m[0]!;
      final link = raw.replaceFirst(RegExp(r'[.,!?)]+$'), '');
      final tap = TapGestureRecognizer()..onTap = () => go(link);
      taps.add(tap);
      spans.add(TextSpan(text: link, style: blue, recognizer: tap));
      spans.add(TextSpan(text: raw.substring(link.length)));
      return '';
    }, onNonMatch: (t) {
      spans.add(TextSpan(text: t));
      return '';
    });
    return Text.rich(TextSpan(children: spans), style: widget.style, textAlign: widget.align);
  }
}
