import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hafizlik_app/ders/fonem_motoru/core/services/tasmee_reference_store.dart';
import 'package:hafizlik_app/ders/takip/tilavet_hizalayici.dart';
import 'package:hafizlik_app/ders/takip/tilavet_motoru.dart';
import 'package:integration_test/integration_test.dart';

/// Gerçek tilavet kaydını, uygulamanın kendi ses motorundan geçirir.
/// SES: 16 kHz, tek kanal, 16 bit ham ses (besmele + Mülk 1-12).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Gerçek ses kaydı baştan sona tanınır', (t) async {
    await t.runAsync(() async {
      final ses = File(Platform.environment['SES']!).readAsBytesSync();
      final depo = TasmeeReferenceStore.instance;
      await depo.load();
      final range = depo.buildRange(
          [for (var a = 1; a <= 12; a++) (suraIdx: 67, ayaIdx: a)])!;

      // Tek sayılı paket boyu, bölünen örneklerin birleştirildiğini de sınar.
      Stream<Uint8List> kaynak() async* {
        for (var i = 0; i < ses.length; i += 3201) {
          yield Uint8List.sublistView(
              ses, i, i + 3201 > ses.length ? ses.length : i + 3201);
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
        final son = await motor.bitir();
        final h = TilavetHizalayici(range: range, lexicon: depo.lexicon!);
        for (final b in son.birimler) {
          h.ekle(depo.lexicon!.bySymbol[b]!);
        }
        final d = h.degerlendir(zamanlar: son.zamanlar);
        // ignore: avoid_print
        print('TUR $tur: ${d.okunan}/${d.toplam} okundu, puan ${d.puan}, '
            '${ses.length ~/ 32000} sn ses ${s.elapsed.inSeconds} sn');
        expect(d.okunan, d.toplam);
        expect(d.gecti, isTrue);
      }
      expect(ara, greaterThan(50));
      expect(hatalar, isEmpty);
      await motor.kapat();
    });
  }, timeout: const Timeout(Duration(minutes: 8)));
}
