import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hafizlik_app/hafizlik/hafizlik_sayfa_ekrani.dart';
import 'package:hafizlik_app/main.dart';
import 'package:hafizlik_app/namaz/namaz_ekrani.dart';
import 'package:hafizlik_app/ortak/ana_ekran_widget.dart';
import 'package:hafizlik_app/ortak/ilerleme_depo.dart';
import 'package:hafizlik_app/ortak/tema.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('widget bilgileri önümüzdeki günler için yazılır', () async {
    final simdi = DateTime.now();
    SharedPreferences.setMockInitialValues({
      'konum_enlem': 41.01,
      'konum_boylam': 28.97,
      'baslangic_tarihi': simdi.toIso8601String(),
      'son_sayfa': 562,
    });
    await AnaEkranWidget.yenile();
    final p = await SharedPreferences.getInstance();
    final v = p.getString('widget_zaman_cizelgesi')!.split('|');
    expect(v, hasLength(32 * 6));
    final z = [for (final s in v) int.parse(s.split(',').first)];
    expect([...z]..sort(), z);
    expect(v.first, endsWith(',İmsak'));
    final d = p.getString('widget_dersler')!.split('|');
    expect(d, hasLength(32));
    expect(d.first, '${IlerlemeDepo.gunAnahtari(simdi)},21,1,Bakara');
    expect(p.getString('widget_kuran'), '562,Mülk');
  });

  test('konum ve başlangıç yoksa eski bilgi bırakılmaz', () async {
    SharedPreferences.setMockInitialValues({'widget_zaman_cizelgesi': 'x'});
    await AnaEkranWidget.yenile();
    final p = await SharedPreferences.getInstance();
    expect(p.getString('widget_zaman_cizelgesi'), isNull);
    expect(p.getString('widget_dersler'), isNull);
  });

  testWidgets('widget dokunuşu doğru ekranı bir kez açar', (t) async {
    SharedPreferences.setMockInitialValues({});
    final m = t.binding.defaultBinaryMessenger;
    m.setMockMethodCallHandler(AnaEkranWidget.kanal,
        (c) async => c.method == 'acilis' ? 'calis' : null);
    m.setMockMethodCallHandler(
        const MethodChannel('flutter.baseflow.com/geolocator'),
        (_) async => false);
    await t.pumpWidget(
        MaterialApp(theme: kTemaAcik(), home: const AnaIskelet()));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(HafizlikSayfaEkrani), findsOneWidget);

    Future<void> dokun(String hedef) async {
      await m.handlePlatformMessage(
          AnaEkranWidget.kanal.name,
          AnaEkranWidget.kanal.codec
              .encodeMethodCall(MethodCall('ac', hedef)),
          (_) {});
      await t.pump();
      await t.pump(const Duration(seconds: 1));
    }

    await dokun('namaz');
    await dokun('namaz');
    expect(find.byType(NamazEkrani, skipOffstage: false), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });
}
