import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hafizlik_app/ayarlar/ayarlar_ekrani.dart';
import 'package:hafizlik_app/ayarlar/widget_ekrani.dart';
import 'package:hafizlik_app/bulmaca/bulmaca_ekrani.dart';
import 'package:hafizlik_app/ders/ders_ekrani.dart';
import 'package:hafizlik_app/dualar/dualar_ekrani.dart';
import 'package:hafizlik_app/esma/esmaul_husna_ekrani.dart';
import 'package:hafizlik_app/hafizlik/calisma_programi_ekrani.dart';
import 'package:hafizlik_app/hafizlik/cezeri_ekrani.dart';
import 'package:hafizlik_app/hafizlik/egitim_araclari_ekrani.dart';
import 'package:hafizlik_app/hafizlik/ezber_atolyesi_ekrani.dart';
import 'package:hafizlik_app/hafizlik/gelismis_hifz_sinavi_ekrani.dart';
import 'package:hafizlik_app/hafizlik/hafizlik_sayfa_ekrani.dart';
import 'package:hafizlik_app/hafizlik/hifzimi_test_et_ekrani.dart';
import 'package:hafizlik_app/hafizlik/kisa_sureler_ekrani.dart';
import 'package:hafizlik_app/hafizlik/quran_veri.dart';
import 'package:hafizlik_app/hafizlik/tecvid_ekrani.dart';
import 'package:hafizlik_app/hafizlik/tecvid_ilkeleri_ekrani.dart';
import 'package:hafizlik_app/hafizlik/tecvid_sinavi_ekrani.dart';
import 'package:hafizlik_app/hatim/hatim_ekrani.dart';
import 'package:hafizlik_app/ilerleme/ilerleme_ekrani.dart';
import 'package:hafizlik_app/karsilama/karsilama_ekrani.dart';
import 'package:hafizlik_app/karsilama/kullanim_onayi.dart';
import 'package:hafizlik_app/kible/kible_ekrani.dart';
import 'package:hafizlik_app/kuran/kuran_okuma_ekrani.dart';
import 'package:hafizlik_app/namaz/namaz_ekrani.dart';
import 'package:hafizlik_app/notlar/notlar_ekrani.dart';
import 'package:hafizlik_app/ortak/bilesenler.dart';
import 'package:hafizlik_app/ortak/tema.dart';
import 'package:hafizlik_app/ses/ses_kutuphanesi_ekrani.dart';
import 'package:hafizlik_app/ses/turkce_sesli_meal_ekrani.dart';
import 'package:hafizlik_app/sureler/sure_listesi_ekrani.dart';
import 'package:hafizlik_app/zikir/zikirmatik_ekrani.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Her ekran açık/koyu temada açılır; ayrıca küçük telefon ve büyük yazıda
/// taşma olup olmadığına bakılır (taşma testi kendiliğinden düşürür).
final Map<String, Widget Function()> _ekranlar = {
  'kuran': () => const KuranOkumaEkrani(baslangicSayfa: 562),
  'hafizlik_yap': () => const HafizlikSayfaEkrani(),
  'atolye': () => const EzberAtolyesiEkrani(ilkSayfa: 582),
  'sureler': () => const SureListesiEkrani(),
  'kisa_sureler': () => const KisaSurelerEkrani(),
  'ses_kutuphanesi': () => const SesKutuphanesiEkrani(),
  'meal': () => const TurkceSesliMealEkrani(),
  'dualar': () => const DualarEkrani(),
  'esma': () => const EsmaulHusnaEkrani(),
  'notlar': () => const NotlarEkrani(),
  'namaz': () => const NamazEkrani(),
  'kible': () => const KibleEkrani(),
  'zikir': () => const ZikirmatikEkrani(),
  'ayarlar': () => const AyarlarEkrani(),
  'hatim': () => const HatimEkrani(),
  'ilerleme': () => const IlerlemeEkrani(),
  'program': () => const CalismaProgramiEkrani(),
  'raporlar': () => const EgitimAraclariEkrani(),
  'tecvid': () => const TecvidEkrani(),
  'ilkeler': () => const TecvidIlkeleriEkrani(),
  'cezeri': () => const CezeriEkrani(),
  'tecvid_sinavi': () => const TecvidSinaviEkrani(),
  'hifz_testi': () => const HifzimiTestEtEkrani(),
  'hifz_sinavlari': () => const GelismisHifzSinaviEkrani(),
  'bulmaca': () => const BulmacaEkrani(),
  'kelime_kontrolu': () => const DersEkrani(),
  'widgetlar': () => const WidgetEkrani(),
  'karsilama': () => const KarsilamaEkrani(sonraki: SizedBox()),
  'onay': () => const KullanimOnayiEkrani(sonraki: SizedBox()),
};

String _gun(int once) {
  final n = DateTime.now();
  final d = DateTime(n.year, n.month, n.day - once);
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

void main() {
  final kok = GlobalKey();

  setUpAll(() async {
    final f =
        '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    Future<void> font(String aile, List<String> yollar) async {
      final y = FontLoader(aile);
      for (final p in yollar.map(File.new).where((f) => f.existsSync())) {
        y.addFont(Future.value(ByteData.sublistView(p.readAsBytesSync())));
      }
      await y.load();
    }

    await font('Roboto', [
      '$f/Roboto-Regular.ttf',
      '$f/Roboto-Medium.ttf',
      '$f/Roboto-Bold.ttf',
      '$f/Roboto-Black.ttf',
    ]);
    await font('MaterialIcons', ['$f/MaterialIcons-Regular.otf']);
    await font('Amiri',
        ['assets/fonts/Amiri-Regular.ttf', 'assets/fonts/Amiri-Bold.ttf']);

    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final gecici = Directory.systemTemp.createTempSync('mushaf').path;
    m.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => gecici);
    m.setMockMethodCallHandler(
        const MethodChannel('com.ryanheise.just_audio.methods'), (c) async {
      // Her oynatıcı kendi kanalını açar.
      final id = (c.arguments as Map?)?['id'];
      if (id != null) {
        m.setMockMethodCallHandler(
            MethodChannel('com.ryanheise.just_audio.methods.$id'),
            (_) async => <String, dynamic>{});
        for (final k in ['events', 'data']) {
          m.setMockStreamHandler(
              EventChannel('com.ryanheise.just_audio.$k.$id'),
              MockStreamHandler.inline(onListen: (_, __) {}));
        }
      }
      return <String, dynamic>{};
    });
    m.setMockMethodCallHandler(
        const MethodChannel('com.llfbandit.record/messages'), (_) async => null);
    m.setMockMethodCallHandler(
        const MethodChannel('dexterous.com/flutter/local_notifications'),
        (_) async => null);
    m.setMockStreamHandler(
        const EventChannel('hemanthraj/flutter_compass'),
        MockStreamHandler.inline(
            onListen: (_, e) => e.success(<double>[120, 120, 1])));
  });

  Future<void> bekle(WidgetTester t, [int n = 6]) async {
    for (var i = 0; i < n; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> cek(WidgetTester t, String ad) => t.runAsync(() async {
        final r =
            kok.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final g = await r.toImage(pixelRatio: 2);
        final b = await g.toByteData(format: ui.ImageByteFormat.png);
        File('build/ekranlar/t_$ad.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(b!.buffer.asUint8List());
      });

  Future<void> ac(WidgetTester t, Widget w,
      {bool koyu = false, Size boyut = const Size(390, 844), double yazi = 1}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = boyut;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({
      'baslangic_tarihi': '${_gun(17)}T00:00:00.000',
      'tamamlanan_gunler': jsonEncode(
          [for (final g in [1, 2, 3, 5, 6, 8, 9, 10, 12, 13, 15]) _gun(g)]),
      'konum_enlem': 41.01,
      'konum_boylam': 28.97,
      'bildirim_hatirlatma': true,
      'hatim_bas': '${_gun(3)}T00:00:00.000',
      'hatim_gun': 30,
      'hatim_tamam': '[0,1]',
      'zikir_sayac': '{"Sübhanallah":47}',
      'sayfa_notlari':
          '{"562":"Tebâreke başında acele etme","21":"Hocam med yerlerini tekrar ettir dedi"}',
      'hafizlik_ogrenci_kayitlari':
          '[{"ad":"Ahmet Yılmaz","sayfa":42,"hedef":1,"not":"Tecvide dikkat"}]',
      'hafizlik_sinav_gecmisi':
          '[{"tarih":"${_gun(2)}","dogru":8,"toplam":10,"ogrenci":"","yuzde":80}]',
      'ders_gecmisi_v1':
          '[{"t":"${_gun(1)}T10:00:00","s":562,"p":94,"o":130,"n":131,"i":1}]',
    });
    await t.runAsync(() => QuranVeri.tumAyetler());
    await t.pumpWidget(RepaintBoundary(
      key: kok,
      child: MediaQuery(
        data: MediaQueryData(
            size: boyut, textScaler: TextScaler.linear(yazi)),
        child: MaterialApp(
          useInheritedMediaQuery: true,
          debugShowCheckedModeBanner: false,
          theme: koyu ? kTemaKoyu() : kTemaAcik(),
          home: w,
        ),
      ),
    ));
    await bekle(t);
  }

  Future<void> kapat(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  for (final e in _ekranlar.entries) {
    testWidgets('${e.key}: açık, koyu, küçük ekran', (t) async {
      await ac(t, e.value());
      if (const {'kelime_kontrolu', 'ses_kutuphanesi'}.contains(e.key)) {
        await bekle(t, 40);
      }
      await cek(t, e.key);
      final kaydir = find.byType(Scrollable).hitTestable();
      if (const {'ilerleme', 'ayarlar', 'program', 'tecvid', 'namaz', 'raporlar'}
          .contains(e.key)) {
        await t.drag(kaydir.first, const Offset(0, -650));
        await bekle(t, 3);
        await cek(t, '${e.key}_2');
      }
      final secenek = find.byType(SecenekKarti);
      if (secenek.evaluate().isNotEmpty) {
        await t.tap(secenek.first, warnIfMissed: false);
        await bekle(t, 3);
        await cek(t, '${e.key}_cevap');
      }
      await kapat(t);
      await ac(t, e.value(), koyu: true);
      await cek(t, '${e.key}_koyu');
      await kapat(t);
      await ac(t, e.value(), boyut: const Size(320, 640), yazi: 1.4);
      await cek(t, '${e.key}_kucuk');
      await kapat(t);
    });
  }

  testWidgets('Sınav sonucu', (t) async {
    await ac(t, Scaffold(body: SinavSonucu(dogru: 8, toplam: 10, onTekrar: () {})));
    await cek(t, 'sinav_sonucu');
    await kapat(t);
  });
}
