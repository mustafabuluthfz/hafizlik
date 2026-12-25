import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hafizlik_app/hafizlik/quran_veri.dart';
import 'package:hafizlik_app/kuran/ayet_arama.dart';
import 'package:hafizlik_app/ortak/uygulama.dart';

void main() {
  test('Ayarlarda gösterilen sürüm pubspec ile aynıdır', () {
    expect(File('pubspec.yaml').readAsStringSync(),
        contains('version: $kSurum+'));
  });

  test('Zamanlanmış bildirim alıcıları tanımlıdır', () {
    final m =
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(m, contains('.ScheduledNotificationReceiver"'));
    expect(m, contains('.ScheduledNotificationBootReceiver"'));
    expect(m, contains('android.permission.RECEIVE_BOOT_COMPLETED'));
  });

  test('Arama Türkçe harf farkını yok sayar', () {
    expect(aramaMetni('İlerlemem'), contains(aramaMetni('ilerleme')));
    expect(aramaMetni('Şûrâ'), 'sura');
    expect(aramaMetni('Kıble'), aramaMetni('KIBLE'));
  });

  test('Bugünkü imlayla yazılan Arapça, mushaf imlasında bulunur', () {
    const a = Ayet(
        sure: 1, numara: 2, metin: 'ٱلۡحَمۡدُ لِلَّهِ رَبِّ ٱلۡعَٰلَمِينَ', sayfa: 1);
    expect(metinleAra([a], 'رب العالمين', .9), hasLength(1));
  });
}
