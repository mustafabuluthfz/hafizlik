import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hafizlik_app/ders/takip/ders_metni.dart';
import 'package:hafizlik_app/ders/takip/tilavet_hizalayici.dart';
import 'package:hafizlik_app/ders/takip/tilavet_motoru.dart';
import 'package:hafizlik_app/hafizlik/quran_veri.dart';
import 'package:integration_test/integration_test.dart';

/// Gerçek tilavet kaydını, uygulamanın kendi ses motorundan geçirir.
/// SES: 16 kHz, tek kanal, 16 bit ham ses (besmele + Mülk 1-12).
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
