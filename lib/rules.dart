import 'package:flutter/material.dart';
import 'chat.dart';
import 'main.dart';
import 'ui.dart';

/// Mode Uno: id -> (nama, minimal pemain, maksimal pemain). Harus sama dengan uno.js di server.
const unoModes = <String, List<Object>>{
  'klasik': ['Klasik', 2, 10],
  'flip': ['Flip', 2, 10],
  'nomercy': ['No Mercy', 2, 6],
  'express': ['Express', 2, 4],
  'allwild': ['All Wild', 2, 10],
};
String unoName(Object? mode) => '${(unoModes[mode] ?? unoModes['klasik']!)[0]}';

List<List<String>> _unoRules(Tr tr, String mode) {
  final how = [
    tr('Cara Main', 'How to Play'),
    tr('Ketuk kartu yang terangkat untuk membuangnya. Kalau tidak bisa, ketuk tumpukan kartu untuk ambil.\nPemain yang pertama menghabiskan kartu menang (1 ronde).\nWaktu tiap giliran 30 detik, lewat dari itu dimainkan otomatis.',
        'Tap a raised card to play it. If you cannot, tap the deck to draw.\nFirst player to empty their hand wins (1 round).\nEach turn lasts 30 seconds, after that it is played for you.'),
  ];
  final call = [
    'UNO!',
    tr('Tekan tombol UNO! saat kartumu tinggal 2 (giliranmu) atau tinggal 1. Kalau lupa dan ada yang menekan Tangkap sebelum pemain berikutnya jalan, kamu ambil 2 kartu.',
        'Press UNO! when you have 2 cards (on your turn) or 1. If someone catches you before the next player moves, draw 2.'),
  ];
  String match = tr('Cocokkan warna, angka, atau simbol dengan kartu paling atas. Kartu wild bisa kapan saja.\nAmbil 1 kartu kalau tidak bisa jalan; kartu yang baru diambil boleh langsung dimainkan atau dilewati.\n2 pemain: Reverse sama dengan Skip.',
      'Match the colour, number or symbol of the top card. Wild cards can always be played.\nDraw 1 if you cannot play; you may play that card or pass.\nWith 2 players Reverse acts as Skip.');
  String challenge(String card, String guilty, String fair) => tr('$card hanya sah kalau kamu tidak punya warna yang sedang berjalan. Korban boleh Tantang: kalau kamu bohong, $guilty; kalau kamu jujur, $fair.',
      '$card is only legal if you hold no card of the current colour. The victim may Challenge: if you bluffed, $guilty; if not, $fair.');
  switch (mode) {
    case 'flip':
      return [
        how,
        [tr('Aturan Flip', 'Flip Rules'), '${tr('112 kartu dua sisi, 7 kartu per pemain. Mulai dari sisi TERANG. Kartu Flip membalik semua kartu (tangan, tumpukan, buangan) ke sisi GELAP, dan sebaliknya.', '112 double-sided cards, 7 each. Start on the LIGHT side. Flip turns every card over to the DARK side and back.')}\n$match'],
        [tr('Sisi Terang', 'Light Side'), tr('Draw One: lawan ambil 1 dan kehilangan giliran.\nSkip, Reverse, Wild.\nWild Draw Two: pilih warna, lawan ambil 2.', 'Draw One: next draws 1 and is skipped.\nSkip, Reverse, Wild.\nWild Draw Two: pick a colour, next draws 2.')],
        [tr('Sisi Gelap', 'Dark Side'), tr('Draw Five: lawan ambil 5 dan dilewati.\nSkip Everyone: semua dilewati, kamu jalan lagi.\nWild Draw Color: lawan terus ambil sampai dapat warna pilihanmu.', 'Draw Five: next draws 5 and is skipped.\nSkip Everyone: you play again.\nWild Draw Color: next draws until they get your colour.')],
        [tr('Tantangan', 'Challenge'), challenge('Wild Draw Two / Color', tr('kamu yang mengambil', 'you draw instead'), tr('penantang ambil penaltinya + 2', 'they draw the penalty + 2'))],
        call,
      ];
    case 'nomercy':
      return [
        how,
        [tr('Aturan No Mercy', 'No Mercy Rules'), tr('168 kartu, 7 kartu per pemain. Kalau tidak bisa jalan, ambil terus sampai dapat kartu yang bisa dimainkan, dan kartu itu wajib dimainkan.\nStacking: kartu tarik (+2, +4, +6, +10) boleh dibalas kartu tarik yang nilainya sama atau lebih besar. Yang tidak bisa membalas mengambil semua totalnya dan dilewati.\nMercy: pegang 25 kartu atau lebih = tersingkir. Pemain terakhir yang tersisa menang.',
            '168 cards, 7 each. If you cannot play, draw until you can, and you must play that card.\nStacking: answer a draw card with one of equal or higher value; whoever cannot draws the total.\nMercy: 25 or more cards knocks you out. Last player standing wins.')],
        [tr('Kartu Aksi', 'Action Cards'), tr('7: wajib tukar tangan dengan pemain pilihanmu.\n0: semua tangan digeser searah giliran.\nSkip Everyone: kamu jalan lagi.\nDiscard All: buang semua kartu warna itu.\nWild Reverse +4: arah dibalik lalu pemain berikutnya kena +4 (2 pemain: kamu sendiri yang kena, boleh ditumpuk).\nWild +6 dan +10.\nColor Roulette: pemain berikutnya pilih warna, buka kartu sampai warna itu keluar, semua diambil.',
            '7: swap hands with a player you choose.\n0: all hands pass along.\nSkip Everyone: play again.\nDiscard All: discard that colour.\nWild Reverse +4: reverse, next draws 4 (2 players: you do, stackable).\nWild +6 and +10.\nColor Roulette: next player picks a colour and reveals until it appears, keeping all.')],
        call,
      ];
    case 'express':
      return [
        how,
        [tr('Aturan Express', 'Express Rules'), '${tr('56 kartu, 2-4 pemain, hanya 5 kartu per pemain.', '56 cards, 2-4 players, 5 cards each.')}\n$match'],
        [tr('Kartu Aksi', 'Action Cards'), tr('Draw One: lawan ambil 1 dan dilewati.\nSkip, Reverse, Wild.\nWild Draw Two: pilih warna, lawan ambil 2.', 'Draw One: next draws 1 and is skipped.\nSkip, Reverse, Wild.\nWild Draw Two: pick a colour, next draws 2.')],
        [tr('Tantangan', 'Challenge'), challenge('Wild Draw Two', tr('kamu ambil 2', 'you draw 2'), tr('penantang ambil 4', 'they draw 4'))],
        call,
      ];
    case 'allwild':
      return [
        how,
        [tr('Aturan All Wild', 'All Wild Rules'), tr('112 kartu, semuanya wild: tidak ada warna atau angka, jadi kartu apa pun boleh dimainkan. 7 kartu per pemain.', '112 cards, all wild: no colours or numbers, any card can be played. 7 each.')],
        [tr('Kartu Aksi', 'Action Cards'), tr('Skip: 1 pemain dilewati. Skip Two: 2 pemain dilewati.\nReverse: arah dibalik.\n+2 dan +4: pemain berikutnya ambil dan dilewati.\nTarget +2: pilih siapa saja, dia ambil 2 tapi tidak kehilangan giliran.\nForced Swap: wajib tukar tangan. Kalau ini kartu terakhirmu, penerima tangan kosong yang menang.',
            'Skip and Skip Two.\nReverse.\n+2 and +4: next draws and is skipped.\nTargeted +2: pick anyone, they draw 2 but keep their turn.\nForced Swap: you must swap. As your last card, whoever ends up empty wins.')],
        call,
      ];
  }
  return [
    how,
    [tr('Aturan Klasik', 'Classic Rules'), '${tr('108 kartu, 2-10 pemain, 7 kartu per pemain. Kartu tarik tidak bisa ditumpuk.', '108 cards, 2-10 players, 7 each. Draw cards do not stack.')}\n$match'],
    [tr('Kartu Aksi', 'Action Cards'), tr('Skip: pemain berikutnya dilewati.\nReverse: arah dibalik.\n+2: pemain berikutnya ambil 2 dan dilewati.\nWild: pilih warna.\nWild +4: pilih warna, lawan ambil 4 dan dilewati.', 'Skip. Reverse.\n+2: next draws 2 and is skipped.\nWild: pick a colour.\nWild +4: pick a colour, next draws 4 and is skipped.')],
    [tr('Tantangan +4', '+4 Challenge'), challenge('Wild +4', tr('kamu yang ambil 4', 'you draw 4'), tr('penantang ambil 6', 'they draw 6'))],
    call,
  ];
}

List<List<String>> _rules(Tr tr, String game) {
  switch (game) {
    case 'Catur':
      return [
        [tr('Cara Main', 'How to Play'), tr('Ketuk bidakmu, lalu ketuk titik hijau untuk melangkah. Putih jalan dulu.', 'Tap your piece, then a green dot. White moves first.')],
        [tr('Gerak Bidak', 'Moves'), tr('Pion: maju 1 (2 dari posisi awal), makan serong.\nBenteng: lurus. Gajah: serong. Menteri: lurus dan serong.\nKuda: huruf L, bisa melompat. Raja: 1 kotak.\nRokade, en passant, dan promosi pion berlaku.', 'Pawn, rook, bishop, queen, knight and king move as in standard chess. Castling, en passant and promotion apply.')],
        [tr('Menang & Seri', 'Win & Draw'), tr('Menang dengan skakmat, lawan menyerah, keluar, atau kehabisan waktu (90 detik per langkah).\nSeri: pat, 50 langkah tanpa makan / gerak pion, posisi berulang 3 kali, atau bidak tidak cukup.', 'Win by checkmate, resignation, leaving or timeout (90s per move).\nDraw by stalemate, 50-move rule, threefold repetition or insufficient material.')],
      ];
    case 'Ludo':
      return [
        [tr('Cara Main', 'How to Play'), tr('Ketuk dadu, lalu ketuk bidak yang menyala. Bawa 4 bidak ke tengah lebih dulu.', 'Tap the die, then a glowing token. Get all 4 tokens home first.')],
        [tr('Aturan', 'Rules'), tr('Butuh angka 6 untuk keluar kandang.\nDapat 6, memakan lawan, atau bidak finis = jalan lagi.\nTiga kali 6 berturut-turut: giliran hangus.\nMendarat di bidak lawan mengirimnya ke kandang, kecuali di kotak bintang / kotak start.\nMasuk finis harus angka pas.\n20 detik per giliran.', 'Roll a 6 to leave base.\nA 6, a capture or finishing gives another roll.\nThree 6s in a row forfeits the turn.\nStar and start squares are safe.\nExact roll needed to finish.\n20 seconds per turn.')],
      ];
  }
  return [
    [tr('Cara Main', 'How to Play'), tr('4 pemain, 7 kartu. Ronde pertama balak 0 jalan duluan, berikutnya pemenang ronde lalu (keluarkan balak kalau punya). Tidak punya angka yang cocok = lewat.', '4 players, 7 tiles. Double blank opens; later the last winner leads (a double if held). No match = pass.')],
    [tr('Gaple', 'Blocked'), tr('Tidak ada yang bisa jalan: sisa titik paling kecil menang. Kalau kedua ujung sama, misal 5, pemegang balak 5 membuka ronde berikutnya.', 'Nobody can move: lowest pips wins. If both ends match, that double leads next.')],
    [tr('Poin Partner (sampai 21)', 'Partner scoring (to 21)'), tr('Sisa titik 3 pemain lain (teman ikut) dibagi 10, dibulatkan ke bawah. Balak 0 yang masih dipegang dihitung 30. Habis dengan balak 6 = langsung 21.', 'Pips of the other 3 players (partner included) divided by 10, rounded down. A held double blank counts 30. Finishing with double six = 21.')],
  ];
}

/// Jendela "cara main & aturan" (tombol tanda seru).
void showRules(BuildContext context, Tr tr, String game, [String mode = 'klasik']) {
  var pick = mode;
  popup(context,
      title: '${tr('Cara main', 'How to play')} $game',
      width: 520,
      builder: (c) => StatefulBuilder(
          builder: (c, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                if (game == 'Uno')
                  Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Wrap(spacing: 6, runSpacing: 6, children: [
                        for (final m in unoModes.keys) Btn(unoName(m), kind: pick == m ? Kind.main : Kind.plain, onTap: () => set(() => pick = m)),
                      ])),
                for (final part in [
                  ...(game == 'Uno' ? _unoRules(tr, pick) : _rules(tr, game)),
                  if (game == 'Uno' && pick != 'allwild')
                    [tr('Tumpuk Angka Sama', 'Stack Same Numbers'), tr('Aturan rumah AryaGame: ketuk kartu angka yang bisa jalan, kartu angka sama akan menyala emas. Pilih yang mau ditumpuk, lalu ketuk kartu pertama lagi. Kartu yang dipilih terakhir ada di paling atas dan menentukan warna.' '${pick == 'nomercy' ? ' Angka 0 dan 7 tidak bisa ditumpuk.' : ''}', 'House rule: tap a playable number card, matching numbers glow gold. Pick them, then tap the first card again. The last one picked ends on top and sets the colour.')],
                ]) ...[
                  Text(part[0], style: TextStyle(color: accent, fontWeight: FontWeight.w900, fontSize: 14)),
                  const SizedBox(height: 3),
                  Text(part[1], style: const TextStyle(color: ink, fontSize: 12.5, height: 1.45)),
                  const SizedBox(height: 10),
                ],
              ])));
}
