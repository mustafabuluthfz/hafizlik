import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hafizlik_app/hafizlik/quran_veri.dart';
import 'package:hafizlik_app/ses/hoca_dinleti_paneli.dart';

void main() {
  const ilk = Ayet(sure: 1, numara: 7, metin: '', sayfa: 1);
  const son = Ayet(sure: 2, numara: 1, metin: '', sayfa: 1);
  test('Her ayet ayrı ayrı tekrar edilir, sûre sınırı korunur', () {
    final secim = HocaDinletiSecimi([ilk, son], 3, 0);
    expect(secim.calmaListesi, [ilk, ilk, ilk, son, son, son]);
    expect(secim.okuyucuyla(2).okuyucu, 2);
  });
  test('Hoca dinletisi yalnızca hafızlık ekranına entegre edilir', () {
    final main = File('lib/main.dart').readAsStringSync();
    final hafizlik = File('lib/hafizlik/hafizlik_sayfa_ekrani.dart').readAsStringSync();
    expect(main, isNot(contains("  _Bolum('Hoca Dinletisi'")));
    expect(hafizlik, contains('hocaDinletisi: true'));
  });
  testWidgets('Panel bugünkü sayfayı varsayılan seçer', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(
      body: HocaDinletiPaneli(sayfaAyetleri: [ilk, son], okuyucu: 0),
    )));
    expect(find.text('Bugünkü sayfa'), findsOneWidget);
    expect(find.text('Dinletiyi başlat'), findsOneWidget);
  });
}
