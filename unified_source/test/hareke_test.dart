import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hafizlik_app/ders/takip/ders_metni.dart';
import 'package:hafizlik_app/ders/takip/hareke_dinleyici.dart';
import 'package:hafizlik_app/ders/takip/hareke_yargici.dart';
import 'package:hafizlik_app/ders/takip/tilavet_hizalayici.dart';
import 'package:hafizlik_app/hafizlik/quran_veri.dart';

void main() {
  late OkunusTablosu tablo;
  late Map<String, dynamic> veri;
  final ayetler = <String, Ayet>{};

  setUpAll(() {
    tablo = OkunusTablosu(OkunusTablosu.coz(
        File('assets/hareke/okunuslar.json.gz').readAsBytesSync()));
    veri = jsonDecode(File('test/veri/hareke.json').readAsStringSync())
        as Map<String, dynamic>;
    final v = jsonDecode(File('assets/quran/sayfalar.json').readAsStringSync())
        as Map<String, dynamic>;
    for (final e in v.entries) {
      for (final a in e.value as List) {
        ayetler['${(a as List)[0]}:${a[1]}'] = Ayet(
            sure: a[0] as int,
            numara: a[1] as int,
            metin: a[2] as String,
            sayfa: int.parse(e.key));
      }
    }
  });

  List<Okunus> okunuslar(String ayet) =>
      tablo.metnin(DersMetni.kur([ayetler[ayet]!]))!;
  DuyulanOkunus duyulan(dynamic s, dynamic p) => DuyulanOkunus(
      s as String, [for (final x in p as List) (x as int) / 100]);
  Map<int, List<SesFarki>> bak(String ayet, DuyulanOkunus d) {
    final o = okunuslar(ayet);
    return HarekeYargici.degerlendir(
        kelimeler: [for (var i = 0; i < o.length; i++) i],
        okunuslar: o,
        duyulan: d);
  }

  test('okunuş tablosu mushafın her kelimesini kapsar', () {
    expect(ayetler, hasLength(6236));
    for (final k in ayetler.keys) {
      expect(tablo.metnin(DersMetni.kur([ayetler[k]!])), isNotNull, reason: k);
    }
  });

  test('ses tablosu modelin beklediği değerlerle aynıdır', () {
    final ses = Float32List.fromList([
      for (var n = 0; n < 8000; n++)
        .3 * math.sin(2 * math.pi * 440 * n / 16000) +
            .2 * math.sin(2 * math.pi * (300 + n * .2) * n / 16000),
    ]);
    final (mel, kare) = melSpektrum(ses);
    expect(kare, 50);
    for (final x in veri['mel'] as List) {
      final [b, k, d] = x as List;
      expect(mel[(b as int) * kare + (k as int)], closeTo(d as num, .002),
          reason: '$b $k');
    }
  });

  test('doğru okuyan kârîye yanlış uyarı verilmez', () {
    var kelime = 0, uyari = 0;
    for (final x in veri['kari'] as List) {
      final [ayet, s, p] = x as List;
      final r = bak(ayet as String, duyulan(s, p));
      kelime += r.length;
      uyari += r.values.where((f) => f.isNotEmpty).length;
    }
    expect(kelime, greaterThan(400));
    expect(uyari, lessThanOrEqualTo(3));
  });

  test('bilerek yanlış harekeyle okunan kelimeler yakalanır', () {
    var yakalanan = 0;
    final liste = veri['bozuk'] as List;
    for (final x in liste) {
      final [ayet, s, p, dogru, yanlis] = x as List;
      final d = dogru as String, y = yanlis as String;
      final i = [for (var i = 0; i < d.length; i++) i]
          .firstWhere((i) => d[i] != y[i]);
      final farklar = bak(ayet as String, duyulan(s, p)).values.expand((f) => f);
      if (farklar.any((f) =>
          f.tur == KelimeSonucu.hareke &&
          f.beklenen.endsWith(d[i]) &&
          f.algilanan.endsWith(y[i]))) {
        yakalanan++;
      }
    }
    expect(yakalanan / liste.length, greaterThan(.78));
  });

  test('gerçek öğrencilerde kalkale ve gunne', () {
    // Mâide 109'un son bölümü: "قالوا لا علم لنا إنك أنت علام الغيوب"
    final o = okunuslar('5:109');
    final ilk = o.length - 8;
    var kalkale = 0, kalkaleHatali = 0, gunne = 0, yanlisUyari = 0, hareke = 0;
    for (final x in veri['ogrenci'] as List) {
      final [kh as bool, gh as bool, s, p] = x as List;
      final f = HarekeYargici.degerlendir(
              kelimeler: [for (var i = ilk; i < o.length; i++) i],
              okunuslar: o,
              duyulan: duyulan(s, p))
          .values
          .expand((f) => f)
          .toList();
      final k = f.any((x) => x.aciklama.contains('kalkale'));
      final g = f.any((x) => x.aciklama.contains('Gunne'));
      if (kh) kalkaleHatali++;
      if (kh && k) kalkale++;
      if (gh && g) gunne++;
      if (!kh && k || !gh && g) yanlisUyari++;
      hareke += f.where((x) => x.tur == KelimeSonucu.hareke).length;
    }
    expect(kalkale, greaterThan(kalkaleHatali * .5));
    expect(gunne, greaterThan(10));
    expect(yanlisUyari, lessThanOrEqualTo(1));
    expect(hareke, lessThanOrEqualTo(3));
  });

  test('sesler ayete uymuyorsa hüküm verilmez', () {
    const baska = 'قُلهُوَللَااهُءَحَدڇ';
    final r = bak('67:1', duyulan(baska, List.filled(baska.length, 99)));
    expect(r, isEmpty);
  });

  test('okunan kelimeler tekrar ve besmeleyle birlikte bulunur', () {
    final m = DersMetni.kur([ayetler['67:1']!]);
    String y(int i, int j) =>
        m.kelimeler.sublist(i, j).map((k) => k.harfler).join();
    final h = TilavetHizalayici(m);
    const besmele = 'بسماللهالرحمنالرحيم';
    final s = besmele + y(0, 4) + y(2, 9);
    h.guncelle(s.split(''));
    expect(h.okunanKelimeler(0, s.length),
        [-2, 0, 1, 2, 3, 2, 3, 4, 5, 6, 7, 8]);
    expect(h.okunanKelimeler(besmele.length, besmele.length + y(0, 4).length),
        [0, 1, 2, 3]);
  });

  test('hareke farkı harfi doğru kelimeye işlenir', () {
    const f = SesFarki('هُ', 'هِ', '', KelimeSonucu.hareke);
    const t = SesFarki('', '', '', KelimeSonucu.tecvid);
    const d = TakipDurumu([
      KelimeDegerlendirmesi(KelimeSonucu.dogru),
      KelimeDegerlendirmesi(KelimeSonucu.harf),
      KelimeDegerlendirmesi(KelimeSonucu.dogru),
      KelimeDegerlendirmesi(KelimeSonucu.dogru),
    ], 3);
    final s = d.harekeyle({0: [f, t], 1: [f], 2: [t], 3: []});
    expect(s.kelimeler.map((k) => k.durum), [
      KelimeSonucu.hareke, KelimeSonucu.harf, //
      KelimeSonucu.tecvid, KelimeSonucu.dogru,
    ]);
    expect(s.puan, inInclusiveRange(57, 58));
  });
}
