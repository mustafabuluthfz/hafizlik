import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hafizlik_app/ders/fonem_motoru/engine/quran_reference.dart';
import 'package:hafizlik_app/ders/fonem_motoru/engine/quran_units.dart';
import 'package:hafizlik_app/ders/takip/tilavet_hizalayici.dart';
import 'package:hafizlik_app/kuran/ayet_arama.dart';

const _veri = 'assets/quran_lab';
const _istiaze = 'ءَعُۥۥذُبِللَااهِمِنَششَيطَاانِررَجِۦۦم';
const _besmele = 'بِسمِللَااهِررَحمَاانِررَحِۦۦم';

void main() {
  late QuranUnitLexicon sozluk;
  late QuranPhonemeReference ref;
  late Map<String, dynamic> sayfalar;

  setUpAll(() async {
    sozluk = QuranUnitLexicon.fromTokensText(
        File('$_veri/tokens.txt').readAsStringSync());
    ref = QuranPhonemeReference(lexicon: sozluk);
    await ref.load(filePath: '$_veri/ordered_quran_phonemes.json.gz');
    sayfalar = jsonDecode(File('assets/quran/sayfalar.json').readAsStringSync())
        as Map<String, dynamic>;
  });

  QuranReferenceRange sayfa(int no) => ref.getRange([
        for (final a in sayfalar['$no'] as List)
          (suraIdx: (a as List)[0] as int, ayaIdx: a[1] as int),
      ])!;

  TakipDurumu oku(QuranReferenceRange r, List<QuranUnit> sesler,
      {List<double> zamanlar = const []}) {
    final h = TilavetHizalayici(range: r, lexicon: sozluk);
    sesler.forEach(h.ekle);
    return h.degerlendir(zamanlar: zamanlar);
  }

  List<QuranUnit> parca(QuranReferenceRange r, int ilk, int son) => r.units
      .sublist(r.wordSpans[ilk].startUnit, r.wordSpans[son].endUnit + 1);

  test('604 sayfanın tamamının ses bilgisi eksiksizdir', () {
    for (var s = 1; s <= 604; s++) {
      final r = sayfa(s);
      expect(r.wordSpans, isNotEmpty, reason: 'sayfa $s');
      expect(r.units.length, greaterThan(50), reason: 'sayfa $s');
    }
  });

  test('eûzü-besmele ile başlamak hiçbir sayfada dersi bozmaz', () {
    final giris = [...sozluk.segment(_istiaze), ...sozluk.segment(_besmele)];
    expect(giris.length, greaterThan(30));
    for (final s in [2, 50, 106, 187, 255, 312, 440, 531, 562, 582, 604]) {
      final r = sayfa(s);
      final d = oku(r, [...giris, ...r.units]);
      expect(d.say(KelimeSonucu.dogru), d.toplam, reason: 'sayfa $s');
      expect(d.gecti, isTrue);
      expect(d.sonaUlasti, isTrue);
    }
  });

  test('geri dönüp tekrar etmek hata sayılmaz', () {
    final r = sayfa(562);
    final n = r.wordSpans.length;
    final d = oku(r, [
      ...parca(r, 0, 40),
      ...parca(r, 34, 70),
      ...parca(r, 62, n - 1),
    ]);
    expect(d.say(KelimeSonucu.dogru), n);
  });

  test('yanlış okuyup düzelten talebenin doğru okuyuşu esas alınır', () {
    final r = sayfa(562);
    final n = r.wordSpans.length;
    final yanlis = [...parca(r, 0, 20)];
    yanlis[yanlis.length - 2] = sozluk.bySymbol['قَ']!;
    final d = oku(r, [...yanlis, ...parca(r, 18, n - 1)]);
    expect(d.say(KelimeSonucu.dogru), n);
  });

  test('atlanan kelimeler ve okunmayan son ayrı gösterilir', () {
    final r = sayfa(562);
    final d = oku(r, [...parca(r, 0, 20), ...parca(r, 26, 60)]);
    expect(d.say(KelimeSonucu.atlandi), 5);
    expect(d.say(KelimeSonucu.bekliyor), r.wordSpans.length - 61);
    expect(d.konum, 60);
    expect(d.gecti, isFalse);
  });

  test('sayfanın ortasından başlanabilir', () {
    final r = sayfa(562);
    final d = oku(r, parca(r, 50, 80));
    expect(d.kelimeler[49].durum, KelimeSonucu.bekliyor);
    expect(d.kelimeler[50].durum, KelimeSonucu.dogru);
    expect(d.okunan, 31);
  });

  test('harf hatası doğru kelimede yakalanır', () {
    final r = sayfa(582);
    final rast = Random(7);
    final harfler = sozluk.bySymbol.values
        .where((u) => !u.isNoiseInsert && !u.isMadd)
        .toList();
    for (var i = 0; i < 30; i++) {
      final sesler = [...r.units];
      final yer = rast.nextInt(sesler.length);
      QuranUnit yeni;
      do {
        yeni = harfler[rast.nextInt(harfler.length)];
      } while (yeni.letter == sesler[yer].letter);
      sesler[yer] = yeni;
      final d = oku(r, sesler);
      expect(d.say(KelimeSonucu.dogru), lessThan(d.toplam), reason: '$yer');
      expect(d.say(KelimeSonucu.dogru), greaterThanOrEqualTo(d.toplam - 2));
    }
  });

  test('başka sayfa okunursa ders kabul edilmez', () {
    final d = oku(sayfa(562), sayfa(300).units);
    expect(d.okunan, lessThan(d.toplam * .1));
    expect(d.gecti, isFalse);
  });

  test('sessizlikte hiçbir kelime okunmuş görünmez', () {
    final d = oku(sayfa(562), const []);
    expect(d.okunan, 0);
    expect(d.konum, -1);
    expect(d.say(KelimeSonucu.bekliyor), d.toplam);
  });

  test('gerçek tilavet kaydı: besmele ve ayet tekrarıyla ders geçer', () {
    // Modelin gerçek bir kârî kaydından ürettiği çıktı (ses içermez).
    final v = jsonDecode(File('test/veri/ders_562.json').readAsStringSync())
        as Map<String, dynamic>;
    final d = oku(
      sayfa(562),
      [for (final s in v['birimler'] as List) sozluk.bySymbol['$s']!],
      zamanlar: [for (final z in v['zamanlar'] as List) (z as num).toDouble()],
    );
    expect(d.okunan, d.toplam);
    expect(d.gecti, isTrue);
    expect(d.puan, greaterThanOrEqualTo(95));
  });

  test('gerçek kayıtlardan ayet bulunur', () {
    final dizin = AyetDizini.kur(ref.fonemler);
    final v = jsonDecode(File('test/veri/ayet_bul.json').readAsStringSync())
        as Map<String, dynamic>;
    var ilk = 0;
    v.forEach((ayet, duyulan) {
      final a = dizin.bul('$duyulan');
      if (a.isNotEmpty && '${a.first.sure}:${a.first.numara}' == ayet) ilk++;
    });
    expect(ilk, greaterThanOrEqualTo(v.length - 1));
    expect(dizin.bul('بَ'), isEmpty);
  });
}
