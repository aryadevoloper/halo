import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'chat.dart';
import 'game.dart';
import 'main.dart';
import 'rules.dart';
import 'ui.dart';

final _rnd = Random();
Map _player(String id, String name, bool bot) => {'id': id, 'user': name, 'level': 1, 'pv': '', 'bot': bot};

/// "Server" lokal: bentuk jawabannya sama dengan server, jadi layar game online dipakai lagi.
abstract class Local {
  int round = 0;
  DateTime at = DateTime.now();
  bool idle(int ms) => DateTime.now().difference(at).inMilliseconds >= ms;
  List<Map> get players;
  void reset();
  void step();
  void act(Map d);
  Map view();
  Future<Map?> api(String path, Map d) async {
    final a = d['a'];
    if (a == 'leave' || a == 'back') return {'v': 'lobby'};
    if (a == 'quick') {
      round++;
      at = DateTime.now();
      reset();
    } else if (a != null) {
      act(d);
    } else {
      step();
    }
    return jsonDecode(jsonEncode({
      'v': 'game',
      'room': {'id': '', 'name': 'Offline', 'host': 'me', 'size': players.length, 'players': players, 'chat': []},
      'game': {...view(), 'round': '$round', 'left': 0}
    }));
  }
}

class LocalLudo extends Local {
  final int humans;
  LocalLudo(this.humans);
  static const safe = [0, 8, 13, 21, 26, 34, 39, 47];
  late List<List<int>> tok;
  int turn = 0, dice = 0, sixes = 0, rolls = 0, moves = 0;
  String phase = 'roll';
  Map? last, over;
  @override
  List<Map> get players => [for (var i = 0; i < 4; i++) _player(i == 0 ? 'me' : 'p$i', i < humans ? 'Pemain ${i + 1}' : 'Bot ${i - humans + 1}', i >= humans)];
  @override
  void reset() {
    tok = List.generate(4, (_) => [-1, -1, -1, -1]);
    turn = dice = sixes = rolls = moves = 0;
    phase = 'roll';
    last = over = null;
  }

  int abs(int color, int p) => (color * 13 + p) % 52;
  List<int> movable() => [0, 1, 2, 3].where((i) => tok[turn][i] < 0 ? dice == 6 : tok[turn][i] + dice <= 56).toList();
  void next() {
    turn = (turn + 1) % 4;
    phase = 'roll';
    sixes = 0;
  }

  void roll() {
    dice = _rnd.nextInt(6) + 1;
    rolls++;
    sixes = dice == 6 ? sixes + 1 : 0;
    phase = sixes < 3 && movable().isNotEmpty ? 'move' : 'pass';
    at = DateTime.now();
  }

  List<List<int>> victims(int to) {
    if (to < 0 || to > 50 || safe.contains(abs(turn, to))) return [];
    return [
      for (var p = 0; p < 4; p++)
        for (var i = 0; i < 4; i++)
          if (p != turn && tok[p][i] >= 0 && tok[p][i] <= 50 && abs(p, tok[p][i]) == abs(turn, to)) [p, i]
    ];
  }

  void move(int i) {
    if (phase != 'move' || !movable().contains(i)) return;
    final from = tok[turn][i], to = from < 0 ? 0 : from + dice;
    final eaten = victims(to);
    tok[turn][i] = to;
    for (final e in eaten) {
      tok[e[0]][e[1]] = -1;
    }
    last = {'player': turn, 'token': i, 'from': from, 'to': to, 'eaten': eaten.length, 'n': ++moves};
    at = DateTime.now();
    if (tok[turn].every((p) => p == 56)) {
      final name = players[turn]['user'];
      over = {'winner': turn < humans ? 'me' : 'p$turn', 'title': '$name menang', 'reason': 'Semua bidak finis'};
      phase = 'over';
    } else if (dice == 6 || eaten.isNotEmpty || to == 56) {
      phase = 'roll';
    } else {
      next();
    }
  }

  // bot: utamakan finis, makan, keluar kandang, lalu bidak terdepan
  int best() {
    int score(int i) {
      final p = tok[turn][i], to = p < 0 ? 0 : p + dice;
      return to + (to == 56 ? 500 : 0) + victims(to).length * 400 + (p < 0 ? 200 : 0) + (safe.contains(abs(turn, to)) ? 60 : 0);
    }

    return movable().reduce((a, b) => score(a) >= score(b) ? a : b);
  }

  @override
  void step() {
    if (over != null) return;
    final bot = turn >= humans;
    if (phase == 'pass') {
      if (idle(1500)) {
        if (dice == 6 && sixes < 3) {
          phase = 'roll';
        } else {
          next();
        }
        at = DateTime.now();
      }
    } else if (phase == 'roll') {
      if (bot && idle(900)) roll();
    } else if (bot ? idle(1100) : movable().length == 1 && idle(900)) {
      move(best());
    }
  }

  @override
  void act(Map d) {
    if (over != null || turn >= humans) return;
    if (d['a'] == 'roll' && phase == 'roll') roll();
    if (d['a'] == 'token') move(d['i']);
  }

  @override
  Map view() => {'kind': 'Ludo', 'you': turn < humans ? turn : -1, 'seats': [for (final p in players) p['id']], 'colors': [0, 1, 2, 3], 'tokens': tok, 'turn': turn, 'phase': phase, 'dice': dice, 'rolls': rolls, 'movable': turn < humans && phase == 'move' ? movable() : [], 'last': last, 'over': over};
}

class _Pos {
  List<String> b;
  List<int> ids;
  String turn, castle;
  int ep, half;
  List<int>? last;
  _Pos(this.b, this.ids, this.turn, this.castle, this.ep, this.half, this.last);
  String get key => '${b.map((p) => p.isEmpty ? '.' : p).join()}$turn$castle$ep';
}

class _M {
  final int f, t;
  final String promo;
  _M(this.f, this.t, [this.promo = '']);
}

const _n = [[1, 2], [2, 1], [-1, 2], [-2, 1], [1, -2], [2, -1], [-1, -2], [-2, -1]];
const _diag = [[1, 1], [1, -1], [-1, 1], [-1, -1]];
const _line = [[1, 0], [-1, 0], [0, 1], [0, -1]];
const _all = [..._diag, ..._line];
const _val = {'p': 100, 'n': 320, 'b': 330, 'r': 500, 'q': 900, 'k': 0};
String _side(String p) => p.isEmpty ? '' : p == p.toUpperCase() ? 'w' : 'b';
int _at(int x, int y) => x >= 0 && x < 8 && y >= 0 && y < 8 ? y * 8 + x : -1;

bool _attacked(List<String> b, int s, String c) {
  final x = s % 8, y = s ~/ 8;
  bool has(int i, String t) => i >= 0 && _side(b[i]) == c && t.contains(b[i].toLowerCase());
  final py = c == 'w' ? y + 1 : y - 1;
  if (has(_at(x - 1, py), 'p') || has(_at(x + 1, py), 'p')) return true;
  if (_n.any((d) => has(_at(x + d[0], y + d[1]), 'n'))) return true;
  for (final d in _all) {
    if (has(_at(x + d[0], y + d[1]), 'k')) return true;
    for (var k = 1; k < 8; k++) {
      final i = _at(x + d[0] * k, y + d[1] * k);
      if (i < 0) break;
      if (b[i].isNotEmpty) {
        if (has(i, d[0] != 0 && d[1] != 0 ? 'bq' : 'rq')) return true;
        break;
      }
    }
  }
  return false;
}

bool _check(List<String> b, String c) => _attacked(b, b.indexOf(c == 'w' ? 'K' : 'k'), c == 'w' ? 'b' : 'w');

List<_M> _pseudo(_Pos g) {
  final b = g.b, c = g.turn, out = <_M>[];
  for (var s = 0; s < 64; s++) {
    if (_side(b[s]) != c) continue;
    final x = s % 8, y = s ~/ 8, type = b[s].toLowerCase();
    if (type == 'p') {
      final d = c == 'w' ? -1 : 1;
      void push(int t) {
        if (t ~/ 8 == (c == 'w' ? 0 : 7)) {
          for (final q in ['q', 'r', 'b', 'n']) {
            out.add(_M(s, t, q));
          }
        } else {
          out.add(_M(s, t));
        }
      }

      final one = _at(x, y + d);
      if (one >= 0 && b[one].isEmpty) {
        push(one);
        if (y == (c == 'w' ? 6 : 1) && b[_at(x, y + 2 * d)].isEmpty) out.add(_M(s, _at(x, y + 2 * d)));
      }
      for (final dx in [-1, 1]) {
        final t = _at(x + dx, y + d);
        if (t >= 0 && ((b[t].isNotEmpty && _side(b[t]) != c) || t == g.ep)) push(t);
      }
    } else if (type == 'n' || type == 'k') {
      for (final d in type == 'n' ? _n : _all) {
        final t = _at(x + d[0], y + d[1]);
        if (t >= 0 && _side(b[t]) != c) out.add(_M(s, t));
      }
    } else {
      for (final d in type == 'b' ? _diag : type == 'r' ? _line : _all) {
        for (var k = 1; k < 8; k++) {
          final t = _at(x + d[0] * k, y + d[1] * k);
          if (t < 0 || _side(b[t]) == c) break;
          out.add(_M(s, t));
          if (b[t].isNotEmpty) break;
        }
      }
    }
  }
  final r = c == 'w' ? 56 : 0, e = c == 'w' ? 'b' : 'w', k = r + 4;
  String own(String p) => c == 'w' ? p.toUpperCase() : p;
  if (b[k] == own('k') && !_attacked(b, k, e)) {
    if (g.castle.contains(own('k')) && b[r + 7] == own('r') && b[r + 5].isEmpty && b[r + 6].isEmpty && !_attacked(b, r + 5, e)) out.add(_M(k, r + 6));
    if (g.castle.contains(own('q')) && b[r] == own('r') && b[r + 1].isEmpty && b[r + 2].isEmpty && b[r + 3].isEmpty && !_attacked(b, r + 3, e)) out.add(_M(k, r + 2));
  }
  return out;
}

_Pos _apply(_Pos g, _M m) {
  final b = [...g.b], ids = [...g.ids], c = g.turn, type = b[m.f].toLowerCase();
  var capture = b[m.t].isNotEmpty;
  void move(int f, int t) {
    b[t] = b[f];
    ids[t] = ids[f];
    b[f] = '';
    ids[f] = 0;
  }

  if (type == 'p' && m.t == g.ep) {
    final v = m.t + (c == 'w' ? 8 : -8);
    b[v] = '';
    ids[v] = 0;
    capture = true;
  }
  move(m.f, m.t);
  if (m.promo.isNotEmpty) b[m.t] = c == 'w' ? m.promo.toUpperCase() : m.promo;
  if (type == 'k' && (m.t - m.f).abs() == 2) m.t > m.f ? move(m.f + 3, m.f + 1) : move(m.f - 4, m.f - 1);
  var castle = g.castle;
  const lost = {0: 'q', 7: 'k', 56: 'Q', 63: 'K', 4: 'kq', 60: 'KQ'};
  for (final ch in '${lost[m.f] ?? ''}${lost[m.t] ?? ''}'.split('')) {
    castle = castle.replaceAll(ch, '');
  }
  return _Pos(b, ids, c == 'w' ? 'b' : 'w', castle, type == 'p' && (m.t - m.f).abs() == 16 ? (m.f + m.t) ~/ 2 : -1, type == 'p' || capture ? 0 : g.half + 1, [m.f, m.t]);
}

List<_M> _legal(_Pos g) => _pseudo(g).where((m) => !_check(_apply(g, m).b, g.turn)).toList();

int _score(_Pos g) {
  var s = 0;
  for (var i = 0; i < 64; i++) {
    if (g.b[i].isEmpty) continue;
    final t = g.b[i].toLowerCase(), w = _side(g.b[i]) == 'w';
    final center = 6 - ((i % 8) - 3.5).abs().toInt() - ((i ~/ 8) - 3.5).abs().toInt();
    var v = _val[t]!;
    if (t == 'n' || t == 'b') v += center * 8;
    if (t == 'p') v += (w ? 6 - i ~/ 8 : i ~/ 8 - 1) * 7 + center * 3;
    s += w ? v : -v;
  }
  return g.turn == 'w' ? s : -s;
}

// alpha-beta: d langkah, q = lanjutan hitung makan
int _search(_Pos g, int d, int a, int b, int q) {
  var moves = _pseudo(g);
  if (d <= 0) {
    final s = _score(g);
    if (q >= 3 || s >= b) return s;
    if (s > a) a = s;
    moves = moves.where((m) => g.b[m.t].isNotEmpty).toList();
  }
  var any = false;
  for (final m in moves) {
    final n = _apply(g, m);
    if (_check(n.b, g.turn)) continue;
    any = true;
    final v = -_search(n, d - 1, -b, -a, d <= 0 ? q + 1 : q);
    if (v >= b) return v;
    if (v > a) a = v;
  }
  if (any || d <= 0) return a;
  return _check(g.b, g.turn) ? -100000 - d : 0;
}

class LocalChess extends Local {
  final bool bot;
  LocalChess(this.bot);
  late _Pos g;
  Map<String, int> seen = {};
  Map? over;
  @override
  List<Map> get players => [_player('me', bot ? 'Kamu' : 'Pemain 1', false), _player('p1', bot ? 'Bot' : 'Pemain 2', bot)];
  @override
  void reset() {
    final start = 'rnbqkbnrpppppppp${'.' * 32}PPPPPPPPRNBQKBNR'.split('').map((c) => c == '.' ? '' : c).toList();
    g = _Pos(start, [for (var i = 0; i < 64; i++) start[i].isEmpty ? 0 : i + 1], 'w', 'KQkq', -1, 0, null);
    seen = {g.key: 1};
    over = null;
  }

  void play(_M m) {
    g = _apply(g, m);
    at = DateTime.now();
    final times = seen[g.key] = (seen[g.key] ?? 0) + 1;
    final rest = g.b.map((p) => p.toLowerCase()).where((p) => p.isNotEmpty && p != 'k').toList();
    String? draw;
    if (_legal(g).isEmpty) {
      if (_check(g.b, g.turn)) {
        final white = g.turn == 'b';
        over = {'winner': !bot || white ? 'me' : 'p1', 'title': bot ? (white ? 'Kamu menang' : 'Kamu kalah') : '${white ? 'Putih' : 'Hitam'} menang', 'reason': 'Skakmat'};
      } else {
        draw = 'Pat';
      }
    } else if (g.half >= 100) {
      draw = 'Aturan 50 langkah';
    } else if (times >= 3) {
      draw = 'Posisi berulang 3 kali';
    } else if (rest.isEmpty || (rest.length == 1 && 'bn'.contains(rest.first))) {
      draw = 'Bidak tidak cukup';
    }
    if (draw != null) over = {'winner': '', 'title': 'Seri', 'reason': draw};
  }

  @override
  void step() {
    if (!bot || over != null || g.turn != 'b' || !idle(900)) return;
    _M? top;
    var high = -1000000;
    for (final m in _legal(g)) {
      final n = _apply(g, m);
      final v = -_search(n, 1, -1000000, 1000000, 0) + _rnd.nextInt(30) - ((seen[n.key] ?? 0) > 0 ? 60 : 0);
      if (v > high) {
        high = v;
        top = m;
      }
    }
    if (top != null) play(top);
  }

  @override
  void act(Map d) {
    if (d['a'] != 'move' || over != null || (bot && g.turn == 'b')) return;
    final list = _legal(g).where((m) => m.f == d['f'] && m.t == d['t']).toList();
    if (list.isNotEmpty) play(list.firstWhere((m) => m.promo == d['promo'], orElse: () => list.first));
  }

  @override
  Map view() => {
        'kind': 'Catur',
        'you': bot ? 'w' : g.turn,
        'turn': g.turn,
        'white': 'me',
        'pieces': [for (var s = 0; s < 64; s++) if (g.b[s].isNotEmpty) [g.ids[s], g.b[s], s]],
        'legal': over == null && (!bot || g.turn == 'w') ? [for (final m in _legal(g)) [m.f, m.t]] : [],
        'last': g.last,
        'check': _check(g.b, g.turn) ? g.b.indexOf(g.turn == 'w' ? 'K' : 'k') : -1,
        'over': over
      };
}

/// Menu saat tidak ada internet: hanya Ludo, Catur, dan Muat ulang.
class OfflineMenu extends StatefulWidget {
  final Tr tr;
  final VoidCallback onReload;
  const OfflineMenu({super.key, required this.tr, required this.onReload});
  @override
  State<OfflineMenu> createState() => _OfflineMenuState();
}

class _OfflineMenuState extends State<OfflineMenu> {
  Local? local;
  String name = '';

  Future<void> choose(String game) async {
    clickSound?.call();
    final Map<String, Local Function()> options = game == 'Ludo'
        ? {for (final n in [2, 3, 4]) '$n Pemain': () => LocalLudo(n)}
        : {'1 vs 1': () => LocalChess(false), '1 vs Bot': () => LocalChess(true)};
    final pick = await popup<Local>(context,
        title: game,
        width: 340,
        builder: (c) => Column(mainAxisSize: MainAxisSize.min, children: [
              if (game == 'Ludo') const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('Sisa kursi diisi bot', style: TextStyle(color: muted, fontSize: 12))),
              Wrap(spacing: 8, runSpacing: 8, children: [for (final o in options.entries) Btn(o.key, kind: Kind.main, onTap: () => Navigator.pop(c, o.value()))]),
            ]));
    if (pick != null && mounted) {
      setState(() {
        local = pick;
        name = game;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = local;
    if (l != null) {
      return GamePage(local: true, api: l.api, me: {'id': 'me', 'user': l.players.first['user']}, game: name, quick: true, tr: widget.tr, onExit: () => setState(() => local = null));
    }
    return Stack(children: [
      Positioned(top: 0, right: 0, child: Btn(widget.tr('Muat ulang', 'Reload'), icon: Icons.refresh, onTap: widget.onReload)),
      Center(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final g in ['Ludo', 'Catur'])
          Padding(
              padding: const EdgeInsets.all(8),
              child: GestureDetector(
                  onTap: () => choose(g),
                  child: SizedBox(
                      width: 160,
                      height: 140,
                      child: Box(
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(g == 'Ludo' ? Icons.casino_outlined : Icons.grid_on, size: 48, color: accent),
                        const SizedBox(height: 8),
                        Text(g, style: const TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 18)),
                      ]))))),
      ])),
    ]);
  }
}
