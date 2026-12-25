import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hafizlik_app/ders/takip/canli_tanima.dart';
import 'package:hafizlik_app/ders/takip/ders_metni.dart';
import 'package:hafizlik_app/ders/takip/tilavet_hizalayici.dart';
import 'package:hafizlik_app/hafizlik/quran_veri.dart';
import 'package:hafizlik_app/kuran/ayet_arama.dart';

const _istiaze = 'اعوذباللهمنالشيطنالرجيم';
const _besmele = 'بسماللهالرحمنالرحيم';

void main() {
  late Map<int, List<Ayet>> sayfalar;

  setUpAll(() {
    final v = jsonDecode(File('assets/quran/sayfalar.json').readAsStringSync())
        as Map<String, dynamic>;
    sayfalar = {
      for (final e in v.entries)
        int.parse(e.key): [
          for (final a in e.value as List)
            Ayet(
                sure: (a as List)[0] as int,
                numara: a[1] as int,
                metin: a[2] as String,
                sayfa: int.parse(e.key)),
        ],
    };
  });

  DersMetni sayfa(int no) => DersMetni.kur(sayfalar[no]!);
  String yazi(DersMetni m, [int ilk = 0, int? son]) =>
      m.kelimeler.sublist(ilk, son == null ? null : son + 1)
          .map((k) => k.harfler).join();
  TakipDurumu oku(DersMetni m, String sesler) =>
      (TilavetHizalayici(m)..guncelle(sesler.split(''))).degerlendir();

  test('604 sayfanın her kelimesi harflere ayrılır', () {
    for (var s = 1; s <= 604; s++) {
      final m = sayfa(s);
      expect(m.kelimeler.length, greaterThan(15), reason: 'sayfa $s');
      for (final k in m.kelimeler) {
        expect(k.harfler, isNotEmpty, reason: '$s ${k.metin}');
      }
      // Hiçbir işaret veya kelime ekrandan düşmez.
      expect(m.kelimeler.map((k) => k.metin).join(' ').split(RegExp(r'\s+')),
          sayfalar[s]!.expand((a) => a.metin.trim().split(RegExp(r'\s+'))));
    }
    expect(sadeHarfler('ٱلۡحَيَوٰةَ'), 'الحيوه');
    expect(sadeHarfler('عَلَىٰ شَيۡءٖ'), 'عليشيء');
  });

  test('eûzü-besmele ile başlamak hiçbir sayfada dersi bozmaz', () {
    for (final s in [1, 2, 50, 106, 187, 255, 312, 440, 531, 562, 582, 604]) {
      final m = sayfa(s);
      final d = oku(m, _istiaze + (s == 1 ? '' : _besmele) + yazi(m));
      expect(d.say(KelimeSonucu.dogru), d.toplam, reason: 'sayfa $s');
      expect(d.gecti, isTrue);
      expect(d.sonaUlasti, isTrue);
    }
  });

  test('geri dönüp tekrar etmek hata sayılmaz', () {
    final m = sayfa(562);
    final d = oku(m, yazi(m, 0, 40) + yazi(m, 34, 70) + yazi(m, 62));
    expect(d.say(KelimeSonucu.dogru), d.toplam);
  });

  test('yanlış okuyup düzelten talebenin doğru okuyuşu esas alınır', () {
    final m = sayfa(562);
    final y = yazi(m, 0, 20);
    final d = oku(m, '${y.substring(0, y.length - 2)}قق${yazi(m, 18)}');
    expect(d.say(KelimeSonucu.dogru), d.toplam);
  });

  test('atlanan kelimeler ve okunmayan son ayrı gösterilir', () {
    final m = sayfa(562);
    final d = oku(m, yazi(m, 0, 20) + yazi(m, 26, 60));
    expect(d.say(KelimeSonucu.atlandi), 5);
    expect(d.say(KelimeSonucu.bekliyor), d.toplam - 61);
    expect(d.konum, 60);
    expect(d.gecti, isFalse);
  });

  test('sayfanın ortasından başlanabilir', () {
    final m = sayfa(562);
    final d = oku(m, yazi(m, 50, 80));
    expect(d.kelimeler[49].durum, KelimeSonucu.bekliyor);
    expect(d.kelimeler[50].durum, KelimeSonucu.dogru);
    expect(d.okunan, 31);
  });

  test('harf hatası doğru kelimede yakalanır', () {
    final m = sayfa(582);
    final hepsi = yazi(m);
    const harfler = 'ءابتثجحخدذرزسشصضطظعغفقكلمنهوي';
    final rast = Random(7);
    for (var i = 0; i < 40; i++) {
      final yer = rast.nextInt(hepsi.length);
      final yeni = harfler[rast.nextInt(harfler.length)];
      if (yeni == hepsi[yer]) continue;
      final d = oku(m, hepsi.replaceRange(yer, yer + 1, yeni));
      expect(d.say(KelimeSonucu.dogru), lessThan(d.toplam), reason: '$yer');
      expect(d.say(KelimeSonucu.dogru), greaterThanOrEqualTo(d.toplam - 2));
    }
  });

  test('başka sayfa okunursa ders kabul edilmez', () {
    final d = oku(sayfa(562), yazi(sayfa(300)));
    expect(d.okunan, lessThan(d.toplam * .25));
    expect(d.gecti, isFalse);
  });

  test('sessizlikte hiçbir kelime okunmuş görünmez', () {
    final d = oku(sayfa(562), '');
    expect(d.okunan, 0);
    expect(d.konum, -1);
  });

  test('sonradan düzelen sesler baştan hesaplanmış gibi sonuç verir', () {
    final m = sayfa(562);
    final tam = yazi(m).split('');
    final h = TilavetHizalayici(m);
    for (var i = 10; i <= tam.length; i += 7) {
      h.guncelle([...tam.sublist(0, i), 'ق', 'ق', 'خ']);
    }
    h.guncelle(tam);
    expect(h.degerlendir().say(KelimeSonucu.dogru), m.kelimeler.length);
    // Söylenmekte olan kelimeye canlı takipte hata denmez.
    final yarim = yazi(m, 0, 9);
    h.guncelle(yarim.substring(0, yarim.length - 1).split(''));
    final d = h.degerlendir(canli: true);
    expect(d.say(KelimeSonucu.harf) + d.say(KelimeSonucu.supheli), 0);
  });

  test('gerçek tilavet kaydıyla ders geçer', () {
    // Modelin gerçek bir kârî kaydından ürettiği çıktı (ses içermez).
    final v = jsonDecode(File('test/veri/ders_562.json').readAsStringSync())
        as Map<String, dynamic>;
    final d = oku(sayfa(562), v['harfler'] as String);
    expect(d.okunan, d.toplam);
    expect(d.gecti, isTrue);
    expect(d.puan, greaterThanOrEqualTo(97));
  });

  test('gerçek kayıtlardan ayet bulunur', () {
    final dizin =
        AyetDizini.kur(sayfalar.values.expand((a) => a).toList());
    final v = jsonDecode(File('test/veri/ayet_bul.json').readAsStringSync())
        as Map<String, dynamic>;
    var ilk = 0;
    v.forEach((ayet, duyulan) {
      final a = dizin.bul('$duyulan');
      if (a.isNotEmpty && '${a.first.sure}:${a.first.numara}' == ayet) ilk++;
    });
    expect(ilk, greaterThanOrEqualTo(v.length - 1));
    expect(dizin.bul('ب'), isEmpty);
  });

  group('canlı bölme', () {
    /// 0,5 saniyelik her "hece" bir harf; ses düzeyi harfi belirler.
    List<(double, String)> coz(Float32List s) {
      final sonuc = <(double, String)>[];
      for (var i = 0; i + 8000 <= s.length + 3200; i += 1600) {
        final d = i < s.length ? s[i].abs() : 0.0;
        if (d < .05) continue;
        sonuc.add((i / 16000, d > .15 ? 'ب' : 'ت'));
      }
      return sonuc;
    }

    Float32List ses(double sn, double duzey) => Float32List.fromList([
          for (var i = 0; i < sn * 16000; i++) i.isEven ? duzey : -duzey,
        ]);

    test('nefes araları bölümleri kesinleştirir, sessizlik harf üretmez', () {
      final c = CanliTanima(coz);
      for (var k = 0; k < 5; k++) {
        c.ekle(ses(1, 0));
        c.ekle(ses(2, k.isEven ? .2 : .1));
        c.isle();
      }
      c.ekle(ses(1, 0));
      c.isle(bitti: true);
      final h = c.harfler.join();
      expect(h, matches(RegExp(r'^ب+ت+ب+ت+ب+$')));
      expect(h.length, inInclusiveRange(90, 105));
    });

    test('uzun sessizlik ve parça parça gelen ses sorun çıkarmaz', () {
      final c = CanliTanima(coz);
      for (var i = 0; i < 1000; i++) {
        c.ekle(ses(.1, 0));
        c.isle();
      }
      expect(c.harfler, isEmpty);
      c.ekle(ses(3, .2));
      c.isle(bitti: true);
      expect(c.harfler, isNotEmpty);
    });
  });
}
