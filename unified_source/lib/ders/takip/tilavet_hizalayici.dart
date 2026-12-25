import 'dart:typed_data';

import '../fonem_motoru/engine/madd_timing.dart';
import '../fonem_motoru/engine/phoneme_aligner.dart';
import '../fonem_motoru/engine/quran_reference.dart';
import '../fonem_motoru/engine/quran_units.dart';

/// Bir kelimenin ders sonucundaki durumu.
enum KelimeSonucu { bekliyor, dogru, hareke, tecvid, harf, atlandi }

/// Bir kelimede algılanan tek bir ses farkı.
class SesFarki {
  final KelimeSonucu tur;
  final String beklenen;
  final String algilanan;
  final String aciklama;

  const SesFarki(this.tur, this.beklenen, this.algilanan, this.aciklama);
}

class KelimeDegerlendirmesi {
  final KelimeSonucu durum;
  final List<SesFarki> farklar;

  const KelimeDegerlendirmesi(this.durum, [this.farklar = const []]);
}

/// Hizalamanın o anki tam görüntüsü. Kelimeler `range.wordSpans` sırasındadır.
class TakipDurumu {
  final List<KelimeDegerlendirmesi> kelimeler;

  /// Okuyucunun bulunduğu kelime (wordSpans indeksi) veya -1.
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

  /// 0-100. Harf/hareke farkı tam, tecvid farkı yarım puan düşürür.
  int get puan => toplam == 0
      ? 0
      : (100 *
              (say(KelimeSonucu.dogru) + say(KelimeSonucu.tecvid) * .5) /
              toplam)
          .round();

  /// Usta bir okuyucuda bile model 100 kelimede 1-2 yanılır. Bu nedenle ders,
  /// kusursuz değil büyük ölçüde doğru okununca tamamlanır.
  bool get gecti =>
      toplam > 0 &&
      okunan >= toplam - _pay(.05) &&
      say(KelimeSonucu.harf) + say(KelimeSonucu.hareke) <= _pay(.08);

  int _pay(double oran) {
    final n = (toplam * oran).floor();
    return n < 1 ? 1 : n;
  }
}

/// Okunan sesleri sayfaya oturtan artımlı (Viterbi) hizalayıcı.
///
/// Gerçek bir derste okuyucu eûzü-besmeleyle başlar, takılır, geri dönüp
/// tekrar eder, bazen kelime atlar. Bunların her biri burada açıkça
/// modellenir; tek bir erken yanlış karar bütün dersi bozamaz, çünkü en iyi
/// yol her yeni sesle birlikte baştan sona yeniden seçilir.
class TilavetHizalayici {
  TilavetHizalayici({required this.range, required QuranUnitLexicon lexicon}) {
    _kur(lexicon);
  }

  static const _istiaze = 'ءَعُۥۥذُبِللَااهِمِنَششَيطَاانِررَجِۦۦم';
  static const _besmele = 'بِسمِللَااهِررَحمَاانِررَحِۦۦم';
  static const _geriDonus = 2.5;
  static const _ileriAtlama = 4.0;
  static const _ortadanBaslama = 1.5;
  static const _sonsuz = 1e9;

  static const _bas = 0, _fazla = 1, _eksik = 2, _eslesme = 3;
  static const _sicrama = 4, _bedava = 5;

  final QuranReferenceRange range;

  final List<QuranUnit> _birim = [];

  /// Birimin wordSpans indeksi; eûzü/besmele için -1.
  final List<int> _kelime = [];

  /// Birimin `range.units` indeksi; eûzü/besmele için -1.
  final List<int> _asil = [];
  final List<int> _kelimeBasi = [];
  late final Int32List _bedavaBas;

  late Float64List _maliyet;
  final List<Uint8List> _iz = [];
  final List<int> _sicramaKaynagi = [];
  final List<QuranUnit> _okunan = [];

  int get okunanBirim => _okunan.length;

  void _kur(QuranUnitLexicon lexicon) {
    final bedava = <int, int>{};
    void istegeBagli(String fonem) {
      final bas = _birim.length;
      for (final u in lexicon.segment(fonem)) {
        _birim.add(u);
        _kelime.add(-1);
        _asil.add(-1);
      }
      if (_birim.length > bas) bedava[_birim.length] = bas;
    }

    istegeBagli(_istiaze);
    var oncekiAyet = -1;
    for (var i = 0; i < range.units.length; i++) {
      final v = range.unitVerseIdx[i];
      if (v != oncekiAyet) {
        final k = range.keyOfVerse(v);
        final fatihaBasi = k.suraIdx == 1 && k.ayaIdx == 1;
        // Tevbe besmelesizdir; Fatiha'nın besmelesi zaten ilk ayettir.
        if (!fatihaBasi &&
            (v == 0 || (k.ayaIdx == 1 && k.suraIdx != 9))) {
          istegeBagli(_besmele);
        }
        oncekiAyet = v;
      }
      final s = range.spanIndexAt(i);
      if (s >= 0 && range.wordSpans[s].startUnit == i) {
        _kelimeBasi.add(_birim.length);
      }
      _birim.add(range.units[i]);
      _kelime.add(s);
      _asil.add(i);
    }

    final n = _birim.length;
    _bedavaBas = Int32List(n + 1)..fillRange(0, n + 1, -1);
    bedava.forEach((son, bas) => _bedavaBas[son] = bas);

    _maliyet = Float64List(n + 1)..fillRange(0, n + 1, _sonsuz);
    final iz = Uint8List(n + 1);
    for (final b in _kelimeBasi) {
      _maliyet[b] = _ortadanBaslama;
    }
    _maliyet[0] = 0;
    _yay(_maliyet, iz);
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

  void ekle(QuranUnit p) {
    final eski = _maliyet;
    final n = _birim.length;
    final d = Float64List(n + 1);
    final iz = Uint8List(n + 1);
    final fazlaBedeli = p.isNoiseInsert ? .3 : 1.0;
    d[0] = eski[0] + fazlaBedeli * .6;
    iz[0] = _fazla;
    var enIyi = 0;
    for (var i = 1; i <= n; i++) {
      final r = _birim[i - 1];
      final c = eski[i - 1] +
          (r.symbol == p.symbol
              ? 0
              : r.letter == p.letter
                  ? .2
                  : 1);
      final f = eski[i] + fazlaBedeli;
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
    _maliyet = d;
    _iz.add(iz);
    _sicramaKaynagi.add(enIyi);
    _okunan.add(p);
  }

  int _enIyiSon() {
    var e = 0;
    for (var i = 1; i < _maliyet.length; i++) {
      if (_maliyet[i] < _maliyet[e]) e = i;
    }
    return e;
  }

  /// En iyi yol: (tür, birim, okunan) baştan sona sırayla.
  List<(int, int, int)> _yol() {
    var i = _enIyiSon();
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

  /// Güncel değerlendirme. [zamanlar] verilirse uzun medlerin süresi de
  /// (okuyucunun kendi hızına göre) kontrol edilir.
  TakipDurumu degerlendir({List<double> zamanlar = const []}) {
    final spanlar = range.wordSpans;
    final enIyi = List<_Okuyus?>.filled(spanlar.length, null);
    _Okuyus? acik;
    var konum = -1;

    void kapat() {
      final o = acik;
      acik = null;
      if (o == null) return;
      final s = spanlar[o.kelime];
      // Kelimenin yarısı bile duyulmadıysa "okundu" sayma.
      if (o.eslesen * 2 < s.endUnit - s.startUnit + 1) return;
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
        if (o != null &&
            i < _kelime.length &&
            _kelime[i] == o.kelime &&
            !_okunan[j].isNoiseInsert) {
          o.farklar.add(SesFarki(
              KelimeSonucu.harf, '', _okunan[j].symbol, 'Fazladan ses'));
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
        acik = _Okuyus(k);
      }
      final o = acik!;
      final ref = _birim[i];
      if (tur == _eksik) {
        o.farklar.add(_eksikFarki(ref));
        continue;
      }
      final p = _okunan[j];
      if (ref.letter == p.letter) {
        o.eslesen++;
        o.ciftler.add((_asil[i], j));
      }
      final fark = _fark(ref, p);
      if (fark != null) o.farklar.add(fark);
    }
    kapat();

    if (zamanlar.length == _okunan.length && zamanlar.isNotEmpty) {
      _medSureleri(enIyi, zamanlar);
    }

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

  void _medSureleri(List<_Okuyus?> okuyuslar, List<double> zamanlar) {
    final ops = <UnitAlignOp>[
      for (final o in okuyuslar)
        if (o != null)
          for (final (r, p) in o.ciftler)
            UnitAlignOp(type: 'match', refIdx: r, predIdx: p),
    ];
    final hukumler = judgeMaddTimings(
      ops: ops,
      refUnits: range.units,
      predCount: _okunan.length,
      predTimestamps: zamanlar,
      totalDurationSec: zamanlar.last,
    );
    for (final h in hukumler) {
      if (h.ok) continue;
      final o = okuyuslar[range.spanIndexAt(h.refIdx)];
      if (o == null || o.farklar.any((f) => f.tur == KelimeSonucu.tecvid)) {
        continue;
      }
      o.farklar.add(SesFarki(KelimeSonucu.tecvid,
          range.units[h.refIdx].symbol, _okunan[h.predIdx].symbol,
          'Uzatma (med) kısa kalmış olabilir'));
    }
  }

  static SesFarki _eksikFarki(QuranUnit r) {
    final tecvidli =
        r.isMadd || r.isShadda || r.qalqalah || r.ghunna || r.ikhfaa;
    return SesFarki(tecvidli ? KelimeSonucu.tecvid : KelimeSonucu.harf,
        r.symbol, '', r.isMadd ? 'Uzatma duyulmadı' : 'Bu ses duyulmadı');
  }

  static SesFarki? _fark(QuranUnit r, QuranUnit p) {
    if (r.letter != p.letter) {
      return SesFarki(
          KelimeSonucu.harf, r.symbol, p.symbol, 'Farklı harf duyuldu');
    }
    if (r.symbol == p.symbol) return null;
    if (r.isMadd && p.isMadd) {
      final g = r.maddLength!, a = p.maddLength!;
      // Dört ve üzeri medlerde kısa okuyuş vechi meşrudur.
      if (g >= 4 ? (a >= 2 && a <= g + 2) : a == g) return null;
      return SesFarki(KelimeSonucu.tecvid, r.symbol, p.symbol,
          a < g ? 'Uzatma kısa' : 'Uzatma fazla');
    }
    final kurallar = <String>[
      if (r.isMadd != p.isMadd) 'Uzatma (med)',
      if (r.isShadda != p.isShadda) 'Şedde',
      if (r.qalqalah != p.qalqalah) 'Kalkale',
      if (r.ghunna != p.ghunna) 'Gunne',
      if (r.ikhfaa != p.ikhfaa) 'İhfâ',
    ];
    if (kurallar.isNotEmpty) {
      return SesFarki(KelimeSonucu.tecvid, r.symbol, p.symbol,
          '${kurallar.join(', ')} farkı');
    }
    return SesFarki(KelimeSonucu.hareke, r.symbol, p.symbol,
        'Beklenen ${harekeAdi(r.symbol)}, duyulan ${harekeAdi(p.symbol)}');
  }
}

String harekeAdi(String s) {
  if (s.contains('\u064e')) return 'üstün';
  if (s.contains('\u0650')) return 'esre';
  if (s.contains('\u064f')) return 'ötre';
  return 'sükûn';
}

class _Okuyus {
  _Okuyus(this.kelime);
  final int kelime;
  int eslesen = 0;
  final List<SesFarki> farklar = [];
  final List<(int, int)> ciftler = [];

  int get kalite => eslesen - farklar.length * 2;

  KelimeSonucu get durum {
    for (final t in const [
      KelimeSonucu.harf,
      KelimeSonucu.hareke,
      KelimeSonucu.tecvid
    ]) {
      if (farklar.any((f) => f.tur == t)) return t;
    }
    return KelimeSonucu.dogru;
  }
}
