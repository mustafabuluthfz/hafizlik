import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';

import '../../hafizlik/quran_veri.dart';
import 'ders_metni.dart';
import 'hareke_dinleyici.dart';
import 'tilavet_hizalayici.dart';

/// Kelimenin doğru okunuşu: geçerken, üzerinde durunca ve ondan başlayınca.
class Okunus {
  final String gecis, durus, baslangic;
  const Okunus(this.gecis, this.durus, this.baslangic);

  factory Okunus.coz(String s) {
    final p = s.split('|');
    return Okunus(p[0], p.length > 1 ? p[1] : p[0], p.length > 2 ? p[2] : p[0]);
  }
}

/// Her kelimenin tecvidli okunuşu (quran-transcript, MIT ile üretildi).
class OkunusTablosu {
  OkunusTablosu(this._ayetler);
  final Map<String, dynamic> _ayetler;

  static Future<OkunusTablosu>? _tek;
  static Future<OkunusTablosu> yukle() => _tek ??= () async {
        final v = await rootBundle.load('assets/hareke/okunuslar.json.gz');
        final b = Uint8List.sublistView(v);
        return OkunusTablosu(await Isolate.run(() => coz(b)));
      }();

  static Map<String, dynamic> coz(List<int> b) =>
      jsonDecode(utf8.decode(gzip.decode(b))) as Map<String, dynamic>;

  /// [metin]deki kelimelerin okunuşları; tablo uymuyorsa null.
  List<Okunus>? metnin(DersMetni metin) {
    final sonuc = <Okunus>[];
    for (final Ayet a in metin.ayetler) {
      final s = _ayetler['${a.sure}:${a.numara}'];
      if (s is! String) return null;
      sonuc.addAll(s.split(' ').map(Okunus.coz));
    }
    return sonuc.length == metin.kelimeler.length ? sonuc : null;
  }
}

/// Duyulan sesleri doğru okunuşla karşılaştırır.
///
/// Doğru okuyanı düzeltmek, bir hatayı kaçırmaktan kötüdür. Bu yüzden yalnız
/// modelin güvenilir olduğu ölçülen farklar söylenir: ayın ve gayının
/// harekesi, şedde ve harf farkları burada değerlendirilmez.
class HarekeYargici {
  static const _istiaze = 'ءَعُۥۥذُبِللَااهِمِنَششَيطَاانِررَجِۦۦم';
  static const _besmele = 'بِسمِللَااهِررَحمَاانِررَحِۦۦم';
  static const _hareke = '\u064e\u064f\u0650';
  static const _uzatma = 'ا\u06e5\u06e6';

  /// [kelimeler]: nefeste okunan kelimelerin sırası; -1 eûzü, -2 besmele.
  /// Sonuç: kelime → farklar. Kelime okunmuş ve temizse liste boştur.
  static Map<int, List<SesFarki>> degerlendir({
    required List<int> kelimeler,
    required List<Okunus> okunuslar,
    required DuyulanOkunus duyulan,
    bool nefesleBasladi = true,
    bool nefesleBitti = true,
  }) {
    if (kelimeler.isEmpty || duyulan.sesler.isEmpty) return const {};
    final a = <_Grup>[];
    for (var k = 0; k < kelimeler.length; k++) {
      final no = kelimeler[k];
      final son = k == kelimeler.length - 1 && nefesleBitti;
      final o = no >= 0 ? okunuslar[no] : null;
      final s = no == -1
          ? _istiaze
          : no == -2
              ? _besmele
              : son
                  ? o!.durus
                  : k == 0 && nefesleBasladi
                      ? o!.baslangic
                      : o!.gecis;
      for (var i = 0; i < s.length; i++) {
        if (a.isNotEmpty &&
            a.last.ses == s[i] &&
            (a.last.sira == k || !_hareke.contains(s[i]))) {
          a.last.adet++;
        } else {
          a.add(_Grup(s[i], k, 1, son));
        }
      }
    }
    final b = <_Grup>[];
    for (var i = 0; i < duyulan.sesler.length; i++) {
      final c = duyulan.sesler[i], p = duyulan.olasilik[i];
      if (b.isNotEmpty && b.last.ses == c) {
        b.last
          ..adet += 1
          ..olasilik = math.max(b.last.olasilik, p);
      } else {
        b.add(_Grup(c, 0, p, false));
      }
    }

    final n = a.length, m = b.length;
    final d = List.generate(n + 1, (_) => Float64List(m + 1));
    for (var i = 1; i <= n; i++) {
      d[i][0] = i.toDouble();
      for (var j = 1; j <= m; j++) {
        d[i][j] = math.min(d[i - 1][j - 1] + _bedel(a[i - 1].ses, b[j - 1].ses),
            math.min(d[i - 1][j], d[i][j - 1]) + 1);
      }
    }
    final es = List<int>.filled(n, -1);
    var i = n, j = m, uyan = 0;
    while (i > 0 && j > 0) {
      final c = _bedel(a[i - 1].ses, b[j - 1].ses);
      if ((d[i][j] - d[i - 1][j - 1] - c).abs() < 1e-9) {
        es[i - 1] = j - 1;
        if (c == 0) uyan++;
        i--;
        j--;
      } else if ((d[i][j] - d[i - 1][j] - 1).abs() < 1e-9) {
        i--;
      } else {
        j--;
      }
    }
    final sonuc = {
      for (final k in kelimeler)
        if (k >= 0) k: <SesFarki>[],
    };
    // Sesler genel olarak uymuyorsa bu nefes hakkında hüküm verilmez.
    if (uyan < n * .7) return const {};

    bool ayni(int i) => i >= 0 && es[i] >= 0 && b[es[i]].ses == a[i].ses;
    for (var i = 0; i < n; i++) {
      final g = a[i], k = kelimeler[g.sira];
      if (k < 0) continue;
      final h = es[i] < 0 ? null : b[es[i]];
      void ekle(KelimeSonucu tur, String aciklama,
              [String beklenen = '', String algilanan = '']) =>
          sonuc[k]!.add(SesFarki(beklenen, algilanan, aciklama, tur));

      if (_hareke.contains(g.ses)) {
        if (h != null &&
            _hareke.contains(h.ses) &&
            h.ses != g.ses &&
            h.olasilik >= .7 &&
            !'عغ'.contains(a[i - 1].ses) &&
            ayni(i - 1)) {
          final harf = a[i - 1].ses;
          ekle(
              KelimeSonucu.hareke,
              '$harf harfi ${harekeAdi(g.ses)} okunur, '
              '${harekeAdi(h.ses)} duyuldu',
              '$harf${g.ses}',
              '$harf${h.ses}');
        }
      } else if (g.ses == 'ڇ') {
        if (i < 2 || !ayni(i - 2)) continue;
        final e = es[i - 2];
        var var_ = false;
        for (var q = e + 1; q < math.min(m, e + 4); q++) {
          if (b[q].ses == 'ڇ') var_ = true;
        }
        if (!var_ && (e + 1 >= m || ayni(i - 1) || g.durulan)) {
          ekle(KelimeSonucu.tecvid, '${a[i - 1].ses} harfinde kalkale duyulmadı');
        }
      } else if (g.ses == 'ں') {
        if (h != null && h.ses == 'ن' && h.olasilik >= .5) {
          ekle(KelimeSonucu.tecvid, 'İhfâ: nûn gizlenmeden açık okundu');
        }
      } else if ('نم'.contains(g.ses) && g.adet >= 4) {
        if (h != null && h.ses == g.ses && h.adet <= 2 && h.olasilik >= .5) {
          ekle(KelimeSonucu.tecvid, 'Gunne kısa kaldı');
        }
      } else if (_uzatma.contains(g.ses) && g.adet >= 4 && !g.durulan) {
        // Kelime sonundaki (munfasıl) med kısa da okunabilir.
        if (h != null &&
            h.ses == g.ses &&
            h.adet <= 2 &&
            h.olasilik >= .7 &&
            i + 1 < n &&
            a[i + 1].sira == g.sira) {
          ekle(KelimeSonucu.tecvid, 'Uzatma (med) kısa kaldı');
        }
      }
    }
    return sonuc;
  }

  static double _bedel(String a, String b) {
    if (a == b) return 0;
    final x = _hareke.contains(a), y = _hareke.contains(b);
    if (x && y || a == 'ن' && b == 'ں' || a == 'ں' && b == 'ن') return .7;
    return x != y ? 1.4 : 1;
  }
}

String harekeAdi(String s) => switch (s) {
      '\u064e' => 'üstün',
      '\u0650' => 'esre',
      _ => 'ötre',
    };

class _Grup {
  _Grup(this.ses, this.sira, this.olasilik, this.durulan);
  final String ses;
  final int sira;
  final bool durulan;
  double olasilik;
  int adet = 1;
}
