import 'package:shared_preferences/shared_preferences.dart';

/// Game populer yang otomatis tampil kalau terpasang di HP.
const Map<String, String> knownGames = {
  'com.dts.freefireth': 'Free Fire',
  'com.dts.freefiremax': 'Free Fire MAX',
  'com.tencent.ig': 'PUBG Mobile',
  'com.pubg.krmobile': 'PUBG Mobile KR',
  'com.pubg.imobile': 'BGMI',
  'com.vng.pubgmobile': 'PUBG Mobile VN',
  'com.mobile.legends': 'Mobile Legends',
  'com.activision.callofduty.shooter': 'Call of Duty Mobile',
  'com.miHoYo.GenshinImpact': 'Genshin Impact',
  'com.HoYoverse.hkrpgoversea': 'Honkai: Star Rail',
  'com.roblox.client': 'Roblox',
  'com.mojang.minecraftpe': 'Minecraft',
  'com.supercell.brawlstars': 'Brawl Stars',
  'com.supercell.clashofclans': 'Clash of Clans',
  'com.supercell.clashroyale': 'Clash Royale',
  'com.garena.game.codm': 'Call of Duty Mobile (Garena)',
  'com.proximabeta.mf.uamo': 'Arena Breakout',
  'com.levelinfinite.sgameGlobal': 'Honor of Kings',
};

class GameStore {
  static const _kAdded = 'added_games';

  static Future<List<String>> added() async {
    final p = await SharedPreferences.getInstance();
    return p.getStringList(_kAdded) ?? [];
  }

  static Future<void> add(String package) async {
    final p = await SharedPreferences.getInstance();
    final l = p.getStringList(_kAdded) ?? [];
    if (!l.contains(package)) {
      l.add(package);
      await p.setStringList(_kAdded, l);
    }
  }

  static Future<void> remove(String package) async {
    final p = await SharedPreferences.getInstance();
    final l = p.getStringList(_kAdded) ?? [];
    l.remove(package);
    await p.setStringList(_kAdded, l);
  }
}
