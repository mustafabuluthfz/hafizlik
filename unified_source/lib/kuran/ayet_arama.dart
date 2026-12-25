import 'dart:math' as math;

import '../hafizlik/quran_veri.dart';
import '../ortak/mushaf.dart';

/// Fonem yazımını aramaya uygun hâle getirir: hareke, uzatma ve şedde
/// farkları atılır, yalnızca harflerin sırası kalır.
String fonemSadelestir(String s) {
  final b = StringBuffer();
  var onceki = '';
  for (final r in s.runes) {
    var c = String.fromCharCode(r);
    if (_atilan.contains(c)) continue;
    if (c == 'ں' || c == '۾') c = 'ن';
    if (c == 'ٲ') c = 'ا';
    if (c == onceki) continue;
    b.write(c);
    onceki = c;
  }
  return b.toString();
}

const _atilan = {
  ' ', 'ـ', 'ڇ', //
  '\u064e', '\u064f', '\u0650', '\u06ea', '\u06dc', '\u0619',
};

class AyetAdayi {
  final int sure;
  final int numara;

  /// 0..1: duyulan ses parçalarının ne kadarı bu ayette var.
  final double oran;
  const AyetAdayi(this.sure, this.numara, this.oran);
}

/// Duyulan seslerden ayeti bulan, tamamen telefonda çalışan dizin.
class AyetDizini {
  AyetDizini._(this._anahtarlar, this._parcalar);

  static const _n = 4;
  final List<String> _anahtarlar;
  final Map<String, List<int>> _parcalar;

  static Set<String> _bol(String s) =>
      {for (var i = 0; i + _n <= s.length; i++) s.substring(i, i + _n)};

  /// [fonemler]: "sure:ayet" → fonem yazımı.
  factory AyetDizini.kur(Map<String, String> fonemler) {
    final anahtar = <String>[];
    final parca = <String, List<int>>{};
    fonemler.forEach((k, v) {
      final no = anahtar.length;
      anahtar.add(k);
      for (final p in _bol(fonemSadelestir(v))) {
        (parca[p] ??= []).add(no);
      }
    });
    return AyetDizini._(anahtar, parca);
  }

  List<AyetAdayi> bul(String duyulan, {int enCok = 5}) {
    final parcalar = _bol(fonemSadelestir(duyulan));
    if (parcalar.length < 3) return const [];
    final puan = <int, double>{};
    final adet = <int, int>{};
    for (final p in parcalar) {
      final yerler = _parcalar[p];
      if (yerler == null) continue;
      // Her yerde geçen parçalar ("...llah...") az, nadir olanlar çok sayar.
      final agirlik = 1 / math.log(2 + yerler.length);
      for (final y in yerler) {
        puan[y] = (puan[y] ?? 0) + agirlik;
        adet[y] = (adet[y] ?? 0) + 1;
      }
    }
    final sirali = puan.keys.toList()
      ..sort((a, b) => puan[b]!.compareTo(puan[a]!));
    return [
      for (final y in sirali.take(enCok))
        if (adet[y]! >= 3)
          () {
            final k = _anahtarlar[y].split(':');
            return AyetAdayi(int.parse(k[0]), int.parse(k[1]),
                adet[y]! / parcalar.length);
          }(),
    ];
  }
}

/// Yazılan Arapça metni arama için sadeleştirir. Mushaf imlası bazı elifleri
/// harf olarak yazmadığından ("العلمين"), elifler karşılaştırmaya girmez.
List<String> arapcaKelimeler(String s) => harekesiz(s)
    .replaceAll(RegExp('[ٱأإآٰا]'), '')
    .replaceAll('ى', 'ي')
    .replaceAll(RegExp('[^\u0621-\u063A\u0641-\u064A\\s]'), ' ')
    .split(RegExp(r'\s+'))
    .where((w) => w.length > 1)
    .toList();

List<(Ayet, double)> metinleAra(
    List<Ayet> ayetler, String metin, double esik) {
  final sorgu = arapcaKelimeler(metin).toSet();
  if (sorgu.isEmpty) return const [];
  final sonuc = <(Ayet, double)>[];
  for (final a in ayetler) {
    final k = arapcaKelimeler(a.metin).toSet();
    final oran = sorgu.where(k.contains).length / sorgu.length;
    if (oran > 0 && oran + 1e-9 >= esik) sonuc.add((a, oran));
  }
  sonuc.sort((a, b) => b.$2.compareTo(a.$2));
  return sonuc;
}
