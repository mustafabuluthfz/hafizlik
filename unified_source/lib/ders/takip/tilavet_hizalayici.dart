import 'dart:typed_data';

import 'ders_metni.dart';

/// Bir kelimenin ders sonucundaki durumu.
enum KelimeSonucu { bekliyor, dogru, tecvid, supheli, hareke, harf, atlandi }

/// Bir kelimede algılanan tek bir fark.
class SesFarki {
  final String beklenen;
  final String algilanan;
  final String aciklama;

  final KelimeSonucu tur;

  const SesFarki(this.beklenen, this.algilanan, this.aciklama,
      [this.tur = KelimeSonucu.harf]);
}

class KelimeDegerlendirmesi {
  final KelimeSonucu durum;
  final List<SesFarki> farklar;

  const KelimeDegerlendirmesi(this.durum, [this.farklar = const []]);
}

/// Hizalamanın o anki tam görüntüsü. Kelimeler [DersMetni] sırasındadır.
class TakipDurumu {
  final List<KelimeDegerlendirmesi> kelimeler;

  /// Okuyucunun bulunduğu kelime veya -1.
  final int konum;

  const TakipDurumu(this.kelimeler, this.konum);

  int say(KelimeSonucu s) => kelimeler.where((k) => k.durum == s).length;
  int get toplam => kelimeler.length;

  /// Okunduğu anlaşılan kelimeler (hatalı okunanlar dahil).
  int get okunan => kelimeler
      .where((k) =>
          k.durum != KelimeSonucu.bekliyor && k.durum != KelimeSonucu.atlandi)
      .length;
  bool get sonaUlasti =>
      kelimeler.isNotEmpty &&
      kelimeler.last.durum != KelimeSonucu.bekliyor &&
      kelimeler.last.durum != KelimeSonucu.atlandi;

  /// 0-100. Şüpheli ve harekesi farklı kelime yarım puan alır; tecvid farkı
  /// puanı az etkiler.
  int get puan => toplam == 0
      ? 0
      : (100 *
              (say(KelimeSonucu.dogru) +
                  say(KelimeSonucu.tecvid) * .8 +
                  (say(KelimeSonucu.supheli) + say(KelimeSonucu.hareke)) * .5) /
              toplam)
          .round();

  /// Model usta bir okuyucuda bile bazen yanılır. Bu nedenle ders, kusursuz
  /// değil büyük ölçüde doğru okununca tamamlanır.
  bool get gecti =>
      toplam > 0 &&
      okunan >= toplam - _pay(.05) &&
      say(KelimeSonucu.harf) + say(KelimeSonucu.hareke) <= _pay(.08);

  /// Hareke ve tecvid dinlemesinin sonucunu kelimelere işler. Harfi yanlış
  /// veya okunmamış kelimenin harekesine bakılmaz.
  TakipDurumu harekeyle(Map<int, List<SesFarki>> farklar) => TakipDurumu([
        for (var i = 0; i < kelimeler.length; i++)
          if (farklar[i] case final f?
              when f.isNotEmpty &&
                  (kelimeler[i].durum == KelimeSonucu.dogru ||
                      kelimeler[i].durum == KelimeSonucu.supheli))
            KelimeDegerlendirmesi(
                f.any((x) => x.tur == KelimeSonucu.hareke)
                    ? KelimeSonucu.hareke
                    : kelimeler[i].durum == KelimeSonucu.supheli
                        ? KelimeSonucu.supheli
                        : KelimeSonucu.tecvid,
                [...f, ...kelimeler[i].farklar])
          else
            kelimeler[i],
      ], konum);

  int _pay(double oran) {
    final n = (toplam * oran).floor();
    return n < 1 ? 1 : n;
  }
}

/// Okunan harfleri sayfaya oturtan artımlı (Viterbi) hizalayıcı.
///
/// Gerçek bir derste okuyucu eûzü-besmeleyle başlar, takılır, geri dönüp
/// tekrar eder, bazen kelime atlar. Bunların her biri burada açıkça
/// modellenir; tek bir erken yanlış karar bütün dersi bozamaz, çünkü en iyi
/// yol her yeni sesle birlikte baştan sona yeniden seçilir.
class TilavetHizalayici {
  TilavetHizalayici(this.metin) {
    _kur();
  }

  static const _istiaze = 'اعوذباللهمنالشيطنالرجيم';
  static const _besmele = 'بسماللهالرحمنالرحيم';
  static const _geriDonus = 2.5;
  static const _ileriAtlama = 4.0;
  static const _ortadanBaslama = 1.5;
  static const _sonsuz = 1e9;

  /// Kulağa yakın geldiği için modelin de karıştırabildiği harfler.
  static const _yakinlar = [
    'سصثزش', 'تطد', 'طق', 'هح', 'ذزظض', 'قكغ', 'ءعا', //
    'دضج', 'غخ', 'خح', 'منب', 'وي', 'فث',
  ];

  static const _bas = 0, _fazla = 1, _eksik = 2, _eslesme = 3;
  static const _sicrama = 4, _bedava = 5;

  final DersMetni metin;

  final List<String> _birim = [];

  /// Birimin kelime sırası; eûzü için -1, besmele için -2.
  final List<int> _kelime = [];
  final List<int> _kelimeBasi = [];
  late final Int32List _bedavaBas;

  // Son sesler yeni bilgiyle düzelebildiği için bütün sütunlar saklanır.
  final List<Float64List> _maliyet = [];
  final List<Uint8List> _iz = [];
  final List<int> _sicramaKaynagi = [];
  final List<String> _okunan = [];

  static bool yakinMi(String a, String b) =>
      _yakinlar.any((g) => g.contains(a) && g.contains(b));

  void _kur() {
    final bedava = <int, int>{};
    void harfler(String s, int kelime) {
      for (var i = 0; i < s.length; i++) {
        _birim.add(s[i]);
        _kelime.add(kelime);
      }
    }

    void istegeBagli(String s, int tur) {
      final bas = _birim.length;
      harfler(s, tur);
      bedava[_birim.length] = bas;
    }

    istegeBagli(_istiaze, -1);
    var oncekiAyet = -1;
    for (var i = 0; i < metin.kelimeler.length; i++) {
      final k = metin.kelimeler[i];
      if (k.ayet != oncekiAyet) {
        final a = metin.ayetler[k.ayet];
        final fatihaBasi = a.sure == 1 && a.numara == 1;
        // Tevbe besmelesizdir; Fatiha'nın besmelesi zaten ilk ayettir.
        if (!fatihaBasi &&
            (k.ayet == 0 || (a.numara == 1 && a.sure != 9))) {
          istegeBagli(_besmele, -2);
        }
        oncekiAyet = k.ayet;
      }
      _kelimeBasi.add(_birim.length);
      harfler(k.harfler, i);
    }

    final n = _birim.length;
    _bedavaBas = Int32List(n + 1)..fillRange(0, n + 1, -1);
    bedava.forEach((son, bas) => _bedavaBas[son] = bas);

    final d = Float64List(n + 1)..fillRange(0, n + 1, _sonsuz);
    final iz = Uint8List(n + 1);
    for (final b in _kelimeBasi) {
      d[b] = _ortadanBaslama;
    }
    d[0] = 0;
    _yay(d, iz);
    _maliyet.add(d);
    _iz.add(iz);
    _sicramaKaynagi.add(0);
  }

  /// Aynı sütunda okunmadan geçilen birimler.
  void _yay(Float64List d, Uint8List iz) {
    for (var i = 1; i < d.length; i++) {
      final eksik = d[i - 1] + 1;
      if (eksik < d[i]) {
        d[i] = eksik;
        iz[i] = _eksik;
      }
      final b = _bedavaBas[i];
      if (b >= 0 && d[b] < d[i]) {
        d[i] = d[b];
        iz[i] = _bedava;
      }
    }
  }

  /// Duyulanların güncel tamamını verir. Değişmeyen baş taraf yeniden
  /// hesaplanmaz; model son kelimeleri düzelttiyse yalnız orası yenilenir.
  void guncelle(List<String> harfler) {
    var ortak = 0;
    while (ortak < harfler.length &&
        ortak < _okunan.length &&
        harfler[ortak] == _okunan[ortak]) {
      ortak++;
    }
    _okunan.length = ortak;
    _maliyet.length = ortak + 1;
    _iz.length = ortak + 1;
    _sicramaKaynagi.length = ortak + 1;
    for (var i = ortak; i < harfler.length; i++) {
      _ekle(harfler[i]);
    }
  }

  void _ekle(String p) {
    final eski = _maliyet.last;
    final n = _birim.length;
    final d = Float64List(n + 1);
    final iz = Uint8List(n + 1);
    d[0] = eski[0] + .6;
    iz[0] = _fazla;
    final bedel = <String, double>{};
    var enIyi = 0;
    for (var i = 1; i <= n; i++) {
      final r = _birim[i - 1];
      final c = eski[i - 1] +
          (r == p ? 0 : bedel[r] ??= yakinMi(r, p) ? .6 : 1);
      final f = eski[i] + 1;
      if (c <= f) {
        d[i] = c;
        iz[i] = _eslesme;
      } else {
        d[i] = f;
        iz[i] = _fazla;
      }
      if (d[i] < d[enIyi]) enIyi = i;
    }
    final taban = d[enIyi];
    for (final b in _kelimeBasi) {
      final s = taban + (b <= enIyi ? _geriDonus : _ileriAtlama);
      if (s < d[b]) {
        d[b] = s;
        iz[b] = _sicrama;
      }
    }
    _yay(d, iz);
    _maliyet.add(d);
    _iz.add(iz);
    _sicramaKaynagi.add(enIyi);
    _okunan.add(p);
  }

  /// En iyi yol: (tür, birim, okunan) baştan sona sırayla.
  List<(int, int, int)> _yol() {
    final son = _maliyet.last;
    var i = 0;
    for (var k = 1; k < son.length; k++) {
      if (son[k] < son[i]) i = k;
    }
    var j = _okunan.length;
    final yol = <(int, int, int)>[];
    while (true) {
      final k = _iz[j][i];
      if (k == _bas) break;
      switch (k) {
        case _eslesme:
          yol.add((k, i - 1, j - 1));
          i--;
          j--;
        case _fazla:
          yol.add((k, i, j - 1));
          j--;
        case _eksik:
          yol.add((k, i - 1, -1));
          i--;
        case _bedava:
          i = _bedavaBas[i];
        case _sicrama:
          yol.add((k, i, -1));
          i = _sicramaKaynagi[j];
      }
    }
    return yol.reversed.toList(growable: false);
  }

  /// Duyulan [ilk]..[son] harflerinde okunan kelimeler, okunuş sırasıyla.
  /// Tekrar edilen kelime yeniden yazılır; yarım kalan kelime alınmaz.
  List<int> okunanKelimeler(int ilk, int son) {
    final sonuc = <int>[];
    var kelime = -9, birim = -1, uyan = 0;
    void kapat() {
      if (kelime == -9) return;
      final uzunluk = switch (kelime) {
        -1 => _istiaze.length,
        -2 => _besmele.length,
        _ => metin.kelimeler[kelime].harfler.length,
      };
      if (uyan * 2 >= uzunluk) sonuc.add(kelime);
      kelime = -9;
    }

    for (final (tur, i, j) in _yol()) {
      if (tur != _eslesme || j < ilk || j >= son) continue;
      if (_kelime[i] != kelime || i <= birim) {
        kapat();
        kelime = _kelime[i];
        uyan = 0;
      }
      birim = i;
      if (_birim[i] == _okunan[j]) uyan++;
    }
    kapat();
    return sonuc;
  }

  /// Güncel değerlendirme. [canli] iken henüz söylenmekte olan son kelimeye
  /// hüküm verilmez.
  TakipDurumu degerlendir({bool canli = false}) {
    final kelimeler = metin.kelimeler;
    final enIyi = List<_Okuyus?>.filled(kelimeler.length, null);
    _Okuyus? acik;
    var konum = -1;

    void kapat() {
      final o = acik;
      acik = null;
      if (o == null) return;
      // Kelimenin yarısı bile duyulmadıysa "okundu" sayma.
      if (o.eslesen * 2 < kelimeler[o.kelime].harfler.length) return;
      if (canli && o.sonOkunan >= _okunan.length - 4) o.farklar.clear();
      konum = o.kelime;
      final onceki = enIyi[o.kelime];
      // Talebe takılıp düzelttiyse en iyi okuyuşu esas alınır.
      if (onceki == null || o.kalite >= onceki.kalite) enIyi[o.kelime] = o;
    }

    for (final (tur, i, j) in _yol()) {
      if (tur == _sicrama) {
        kapat();
        continue;
      }
      if (tur == _fazla) {
        final o = acik;
        if (o != null && i < _kelime.length && _kelime[i] == o.kelime) {
          o.farklar.add(SesFarki('', _okunan[j], 'Fazladan harf duyuldu'));
        }
        continue;
      }
      final k = _kelime[i];
      if (k < 0) {
        kapat();
        continue;
      }
      if (acik == null || acik!.kelime != k) {
        kapat();
        acik = _Okuyus(k, kelimeler[k].harfler.length);
      }
      final o = acik!;
      if (tur == _eksik) {
        o.farklar.add(SesFarki(_birim[i], '', 'Bu harf duyulmadı'));
        continue;
      }
      o.sonOkunan = j;
      if (_birim[i] == _okunan[j]) {
        o.eslesen++;
      } else {
        o.farklar
            .add(SesFarki(_birim[i], _okunan[j], 'Farklı harf duyuldu'));
      }
    }
    kapat();

    var ilk = -1, son = -1;
    for (var k = 0; k < enIyi.length; k++) {
      if (enIyi[k] == null) continue;
      if (ilk < 0) ilk = k;
      son = k;
    }
    return TakipDurumu([
      for (var k = 0; k < enIyi.length; k++)
        if (enIyi[k] case final o?)
          KelimeDegerlendirmesi(o.durum, List.unmodifiable(o.farklar))
        else
          KelimeDegerlendirmesi(k > ilk && k < son
              ? KelimeSonucu.atlandi
              : KelimeSonucu.bekliyor),
    ], konum);
  }
}

class _Okuyus {
  _Okuyus(this.kelime, this.uzunluk);
  final int kelime;
  final int uzunluk;
  int eslesen = 0;
  int sonOkunan = -1;
  final List<SesFarki> farklar = [];

  int get kalite => eslesen - farklar.length * 2;

  /// Tek ve küçük bir fark modelin yanılması da olabilir; "yanlış" denmez,
  /// kontrol edilmesi istenir.
  KelimeSonucu get durum {
    if (farklar.isEmpty) return KelimeSonucu.dogru;
    if (farklar.length > 1) return KelimeSonucu.harf;
    final f = farklar.single;
    final kucuk = f.beklenen.isEmpty || f.algilanan.isEmpty
        ? uzunluk >= 4
        : TilavetHizalayici.yakinMi(f.beklenen, f.algilanan);
    return kucuk ? KelimeSonucu.supheli : KelimeSonucu.harf;
  }
}
