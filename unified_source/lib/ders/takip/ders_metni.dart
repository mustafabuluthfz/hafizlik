import '../../hafizlik/quran_veri.dart';

/// Mushaf yazısını, ses modelinin yazdığı 29 harfe indirger. Model Uthmânî
/// imlâyla yazdığı için küçük elif gibi işaretler harf sayılmaz.
String sadeHarfler(String metin) {
  final b = StringBuffer();
  for (final r in metin.runes) {
    final c = String.fromCharCode(r);
    final d = _esas[c] ?? c;
    if (_harfler.contains(d)) b.write(d);
  }
  return b.toString();
}

const _harfler = 'ءابتثجحخدذرزسشصضطظعغفقكلمنهوي';
const _esas = {
  'أ': 'ا', 'إ': 'ا', 'ٱ': 'ا', 'آ': 'ا', //
  'ؤ': 'و', 'ئ': 'ي', 'ى': 'ي', 'ة': 'ه',
};

class DersKelimesi {
  /// [DersMetni.ayetler] içindeki sıra.
  final int ayet;

  /// Mushaftaki yazılışı.
  final String metin;
  final String harfler;

  const DersKelimesi(this.ayet, this.metin, this.harfler);
}

/// Dinletilecek ayetlerin kelime kelime hâli.
class DersMetni {
  final List<Ayet> ayetler;
  final List<DersKelimesi> kelimeler;

  const DersMetni._(this.ayetler, this.kelimeler);

  factory DersMetni.kur(List<Ayet> ayetler) {
    final sonuc = <DersKelimesi>[];
    for (var a = 0; a < ayetler.length; a++) {
      var on = '';
      for (final k in ayetler[a].metin.trim().split(RegExp(r'\s+'))) {
        final h = sadeHarfler(k);
        if (h.isNotEmpty) {
          sonuc.add(DersKelimesi(a, on.isEmpty ? k : '$on $k', h));
          on = '';
        } else if (sonuc.isNotEmpty && sonuc.last.ayet == a) {
          // Durak ve secde işaretleri önceki kelimeyle birlikte gösterilir.
          final o = sonuc.removeLast();
          sonuc.add(DersKelimesi(a, '${o.metin} $k', o.harfler));
        } else {
          on = k;
        }
      }
    }
    return DersMetni._(ayetler, sonuc);
  }
}
