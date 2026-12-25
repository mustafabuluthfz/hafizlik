import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hafizlik_app/ders/takip/ders_metni.dart';
import 'package:hafizlik_app/ders/takip/hareke_yargici.dart';
import 'package:hafizlik_app/ders/takip/tilavet_hizalayici.dart';
import 'package:hafizlik_app/ders/takip/tilavet_motoru.dart';
import 'package:hafizlik_app/hafizlik/quran_veri.dart';
import 'package:integration_test/integration_test.dart';

/// Gerçek tilavet kaydını, uygulamanın kendi ses motorundan geçirir.
/// SES: 16 kHz, tek kanal, 16 bit ham ses (besmele + Mülk 1-12).
int d0(DersMetni m) => m.kelimeler.length;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Gerçek ses kaydı baştan sona tanınır', (t) async {
    await t.runAsync(() async {
      final ses = File(Platform.environment['SES']!).readAsBytesSync();
      final metin = DersMetni.kur(await QuranVeri.sayfa(562));

      // Tek sayılı paket boyu, bölünen örneklerin birleştirildiğini de sınar.
      Stream<Uint8List> kaynak() async* {
        for (var i = 0; i < ses.length; i += 3201) {
          yield Uint8List.sublistView(
              ses, i, i + 3201 > ses.length ? ses.length : i + 3201);
          // Gerçek zamandan hızlı, ama canlı takip de sınansın.
          await Future<void>.delayed(const Duration(milliseconds: 6));
        }
      }

      final motor = TilavetMotoru(sesKaynagi: kaynak);
      var ara = 0;
      motor.sesGeldi = (_) => ara++;
      final hatalar = <String>[];
      motor.hata = hatalar.add;
      for (var tur = 1; tur <= 2; tur++) {
        final s = Stopwatch()..start();
        await motor.basla();
        await Future<void>.delayed(const Duration(seconds: 25));
        final son = await motor.bitir();
        final h = TilavetHizalayici(metin)..guncelle(son.harfler);
        final okunuslar = (await OkunusTablosu.yukle()).metnin(metin)!;
        final farklar = <int, List<SesFarki>>{};
        for (final p in son.okunuslar) {
          farklar.addAll(HarekeYargici.degerlendir(
              kelimeler: h.okunanKelimeler(p.ilk, p.son),
              okunuslar: okunuslar,
              duyulan: p.okunus,
              nefesleBasladi: p.nefesleBasladi,
              nefesleBitti: p.nefesleBitti));
        }
        final uyari = farklar.values.where((f) => f.isNotEmpty).length;
        // ignore: avoid_print
        print('HAREKE $tur: ${son.okunuslar.length} bölüm, '
            '${farklar.length} kelime dinlendi, $uyari uyarı '
            '${farklar.values.expand((f) => f).map((f) => f.aciklama).toList()}');
        expect(farklar.length, greaterThan(d0(metin) * .85));
        expect(uyari, lessThanOrEqualTo(4));
        final d = h.degerlendir();
        // ignore: avoid_print
        print('TUR $tur: ${d.okunan}/${d.toplam} okundu, puan ${d.puan}, '
            '${ses.length ~/ 32000} sn ses ${s.elapsed.inSeconds} sn, $ara ara güncelleme');
        expect(d.okunan, d.toplam);
        expect(d.gecti, isTrue);
        expect(d.puan, greaterThanOrEqualTo(95));
      }
      expect(ara, greaterThan(40));
      expect(hatalar, isEmpty);
      await motor.kapat();
    });
  }, timeout: const Timeout(Duration(minutes: 8)));
}
