import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hafizlik_app/ders/fonem_ders_ekrani.dart';
import 'package:hafizlik_app/ders/takip/hareke_dinleyici.dart';
import 'package:hafizlik_app/ders/takip/hareke_yargici.dart';
import 'package:hafizlik_app/ders/takip/tilavet_motoru.dart';
import 'package:hafizlik_app/hafizlik/quran_veri.dart';
import 'package:hafizlik_app/kuran/sesli_ayet_bul_ekrani.dart';
import 'package:hafizlik_app/main.dart';
import 'package:hafizlik_app/ortak/tema.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Mikrofonsuz ders: gerçek bir okuyuşun model çıktısını verir.
class _SahteMotor extends TilavetMotoru {
  _SahteMotor(this.tum);
  final DuyulanSesler tum;

  @override
  Future<void> basla() async {}
  @override
  Future<DuyulanSesler> bitir() async => tum;
  @override
  Future<void> kapat() async {}

  void duyur(int n) => sesGeldi!(DuyulanSesler(tum.harfler.sublist(0, n)));
}

Future<void> _font(String aile, List<String> yollar) async {
  final y = FontLoader(aile);
  for (final p in yollar) {
    final f = File(p);
    if (!f.existsSync()) continue;
    final b = f.readAsBytesSync();
    y.addFont(Future.value(ByteData.sublistView(b)));
  }
  await y.load();
}

const ilkAyet = 'تَبَاارَكَللَذِۦۦبِيَدِهِلمُلكِوَهُوَعَلَااكُللِشَيءِںںںقَدِۦۦۦۦر';

void main() {
  final kok = GlobalKey();

  setUpAll(() async {
    final f =
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    await _font('Roboto', [
      '$f/Roboto-Regular.ttf',
      '$f/Roboto-Medium.ttf',
      '$f/Roboto-Bold.ttf',
      '$f/Roboto-Black.ttf',
    ]);
    await _font('MaterialIcons', ['$f/MaterialIcons-Regular.otf']);
    await _font('Amiri',
        ['assets/fonts/Amiri-Regular.ttf', 'assets/fonts/Amiri-Bold.ttf']);
  });

  Future<void> cek(WidgetTester t, String ad) async {
    await t.runAsync(() async {
      final r =
          kok.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final g = await r.toImage(pixelRatio: 2);
      final b = await g.toByteData(format: ui.ImageByteFormat.png);
      File('build/ekranlar/$ad.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(b!.buffer.asUint8List());
    });
  }

  Future<void> ac(WidgetTester t, Widget w, {bool koyu = false}) async {
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final once = DateTime.now().subtract(const Duration(days: 1));
    SharedPreferences.setMockInitialValues({
      'tamamlanan_gunler': jsonEncode([
        '${once.year}-${once.month.toString().padLeft(2, '0')}-${once.day.toString().padLeft(2, '0')}',
      ]),
    });
    await t.runAsync(() async {
      await QuranVeri.sayfa(1);
      await OkunusTablosu.yukle();
    });
    await t.pumpWidget(RepaintBoundary(
      key: kok,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: koyu ? kTemaKoyu() : kTemaAcik(),
        home: w,
      ),
    ));
    for (var i = 0; i < 6; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  /// Yüklenmiş verinin gerçek zamanlı geri dönüşlerini bekler.
  Future<void> bekle(WidgetTester t) async {
    for (var i = 0; i < 5; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 60));
    }
  }

  testWidgets('Ana ekran ve sekmeler', (t) async {
    for (final koyu in [false, true]) {
      final ek = koyu ? '_koyu' : '';
      await ac(t, AnaIskelet(key: ValueKey(koyu)), koyu: koyu);
      expect(find.text('Ders dinlet'), findsOneWidget);
      await cek(t, 'ana$ek');
      await t.tap(find.text('Hafızlık'));
      await t.pump(const Duration(seconds: 1));
      await cek(t, 'hafizlik$ek');
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Sesli ayet bul', (t) async {
    await ac(t, const SesliAyetBulEkrani());
    expect(find.text('Okuyarak ara'), findsOneWidget);
    await cek(t, 'ayet_bul');
    await t.pumpWidget(const SizedBox());
  });

  for (final koyu in [false, true]) {
    final ek = koyu ? '_koyu' : '';
    testWidgets('Ders baştan sona dinlenir$ek', (t) async {
      final v = jsonDecode(File('test/veri/ders_562.json').readAsStringSync())
          as Map<String, dynamic>;
      final b = '${v['harfler']}'.split('');
      // Sonucu renkli görmek için birkaç harf bilerek bozulur.
      b[150] = 'ق';
      b[151] = 'ق';
      b[260] = b[260] == 'ل' ? 'ن' : 'ل';
      b.removeAt(300);
      b.removeRange(330, 352);
      final motor = _SahteMotor(DuyulanSesler(b, [
        // İlk ayet: bir hareke ve bir kalkale farkıyla.
        OkunusParcasi(19, 53, true, true, DuyulanOkunus(ilkAyet,
            List.filled(ilkAyet.length, .99))),
      ]));
      await ac(t, FonemDersEkrani(ilkSayfa: 562, motorKur: () => motor),
          koyu: koyu);
      expect(find.text('Okumaya başla'), findsOneWidget);
      await cek(t, 'ders_1_hazirlik$ek');

      await t.tap(find.text('Okumaya başla'));
      await bekle(t);
      expect(find.text('Dersi bitir'), findsOneWidget);
      motor.duyur(200);
      for (var i = 0; i < 25; i++) {
        motor.duzeyDegisti!((i % 5) / 5 + .1);
      }
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text('0 / 112 kelime'), findsNothing);
      await t.tap(find.text('İpucu'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await cek(t, 'ders_2_dinleme$ek');

      await t.tap(find.text('Dersi bitir'));
      await bekle(t);
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Tekrar oku'), findsOneWidget);
      expect(find.textContaining('Hareke farkı'), findsOneWidget);
      await cek(t, 'ders_3_sonuc$ek');
      await t.drag(find.byType(ListView).first, const Offset(0, -1500));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      await cek(t, 'ders_4_hatalar$ek');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 6));
    });
  }
}
