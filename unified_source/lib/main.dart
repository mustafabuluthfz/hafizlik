import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/foundation.dart';
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bildirim/bildirim_plani.dart';
import 'bildirim/bildirim_servisi.dart';
import 'karsilama/karsilama_ekrani.dart';
import 'karsilama/kullanim_onayi.dart';
import 'kible/kible_ekrani.dart';
import 'namaz/namaz_ekrani.dart';

import 'acilis/acilis_ekrani.dart';
import 'dualar/dualar_ekrani.dart';
import 'notlar/notlar_ekrani.dart';
import 'ses/ses_kutuphanesi_ekrani.dart';
import 'ses/turkce_sesli_meal_ekrani.dart';
import 'sureler/sure_listesi_ekrani.dart';
import 'ayarlar/ayarlar_ekrani.dart';
import 'esma/esmaul_husna_ekrani.dart';
import 'hatim/hatim_ekrani.dart';
import 'zikir/zikirmatik_ekrani.dart';
import 'bulmaca/bulmaca_ekrani.dart';
import 'bulmaca/sureler.dart';
import 'ders/fonem_ders_ekrani.dart';
import 'hafizlik/bugunku_sayfa.dart';
import 'hafizlik/calisma_programi_ekrani.dart';
import 'hafizlik/egitim_araclari_ekrani.dart';
import 'hafizlik/ezber_atolyesi_ekrani.dart';
import 'hafizlik/hafizlik_sayfa_ekrani.dart';
import 'hafizlik/hafizlik_sira.dart';
import 'hafizlik/quran_veri.dart';
import 'ilerleme/ilerleme_ekrani.dart';
import 'kuran/kuran_okuma_ekrani.dart';
import 'kuran/sesli_ayet_bul_ekrani.dart';
import 'hafizlik/kisa_sureler_ekrani.dart';
import 'hafizlik/tecvid_ekrani.dart';
import 'hafizlik/hifzimi_test_et_ekrani.dart';
import 'ortak/ana_ekran_widget.dart';
import 'ortak/ilerleme_depo.dart';
import 'ortak/islimi_desen.dart';
import 'ortak/mushaf.dart';
import 'namaz/vakit_hesap.dart';
import 'namaz/vakit_ayarlari.dart';
import 'ortak/bilesenler.dart';
import 'ortak/hadisler.dart';
import 'ortak/tema.dart';
import 'ortak/ikonlar.dart';
import 'ortak/uygulama.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final kayitliTema = prefs.getInt('tema') ?? 0;
  kMushafKagitRengi.value = Color(prefs.getInt('mushaf_kagit') ?? 0xFFFBF6E9);
  kMushafYaziBoyutu.value = prefs.getDouble('mushaf_yazi_boyutu') ?? 26;
  kTemaModu.value = ThemeMode.values[(kayitliTema < 0 || kayitliTema > 2) ? 0 : kayitliTema];
  // Yerel modelin telif ve açık kaynak lisansları, uygulama içinden görülebilir.
  LicenseRegistry.addLicense(() async* {
    final modelLisans = await rootBundle.loadString('assets/asr/LICENSE.txt');
    yield LicenseEntryWithLineBreaks(['Abdou/quran-asr-small'], modelLisans);
    final motorLisans = await rootBundle.loadString('assets/asr/sherpa-onnx-APACHE.txt');
    yield LicenseEntryWithLineBreaks(['sherpa-onnx'], motorLisans);
    yield LicenseEntryWithLineBreaks(['Hisnlabs/tajweed-v2'],
        await rootBundle.loadString('assets/hareke/LICENSE-tajweed-v2-APACHE.txt'));
    yield LicenseEntryWithLineBreaks(['quran-transcript'],
        await rootBundle.loadString('assets/hareke/LICENSE-quran-transcript-MIT.txt'));
    yield const LicenseEntryWithLineBreaks(["Kur'an metni (Tanzil)"],
        'Tanzil Quran Text\nCopyright (C) 2007-2026 Tanzil Project\n'
        'License: Creative Commons Attribution 3.0\n\n'
        "Kur'an metninin kaynağı Tanzil Projesi'dir; metin değiştirilmemiştir. "
        'Güncellemeler: https://tanzil.net');
    final yaziLisans = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['Amiri'], yaziLisans);
  });
  try {
    await BildirimServisi.baslat();
  } catch (_) {/* Bildirim açılamasa da uygulama açılır. */}
  final karsilamaTamam = await KarsilamaEkrani.tamamlandiMi();
  final kullanimOnayiVar = await KullanimOnayiEkrani.onaylandiMi();
  runApp(HafizlikApp(ilkAcilis: !karsilamaTamam, kullanimOnayiVar: kullanimOnayiVar));
  unawaited(bildirimleriYenile().catchError((Object _) {}));
  unawaited(AnaEkranWidget.yenile().catchError((Object _) {}));
}

class HafizlikApp extends StatelessWidget {
  final bool ilkAcilis;
  final bool kullanimOnayiVar;

  const HafizlikApp({super.key, this.ilkAcilis = false, this.kullanimOnayiVar = false});

  bool get _ilkAcilis => ilkAcilis;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: kTemaModu,
      builder: (context, mod, _) => MaterialApp(
        title: 'Mushaf Yoldaşım',
        locale: const Locale('tr', 'TR'),
        supportedLocales: const [Locale('tr', 'TR')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        debugShowCheckedModeBanner: false,
        theme: kTemaAcik(),
        darkTheme: kTemaKoyu(),
        themeMode: mod,
        home: AcilisEkrani(sonraki: kullanimOnayiVar
          ? (_ilkAcilis ? const KarsilamaEkrani(sonraki: AnaIskelet()) : const AnaIskelet())
          : KullanimOnayiEkrani(sonraki: _ilkAcilis
              ? const KarsilamaEkrani(sonraki: AnaIskelet())
              : const AnaIskelet())),
      ),
    );
  }
}

/// Bölümler mantıksal sekmelere ayrılmıştır.
final List<_Bolum> _hizliErisim = [
  _Bolum('Hafızlık Yap', 'Günün sayfası ve hoca dinletisi', AppIkonlari.sayfa,
      const Color(0xFF2E7D32), (c) => const HafizlikSayfaEkrani()),
  _Bolum("Kur'an Oku", 'Cüz, sure, sayfa', AppIkonlari.kuran,
      const Color(0xFF00695C), (c) => const KuranOkumaEkrani()),
  _Bolum('Namaz Vakitleri', 'Konumunuza göre', AppIkonlari.namaz,
      const Color(0xFFAD1457), (c) => const NamazEkrani()),
  _Bolum('Zikirmatik', 'Tesbih sayacı', AppIkonlari.zikir,
      const Color(0xFF6A1B9A), (c) => const ZikirmatikEkrani()),
];

final List<_Bolum> _kuranSekmesi = [
  _Bolum("Kur'an Oku", 'Cüz, sure, sayfa', AppIkonlari.kuran,
      const Color(0xFF00695C), (c) => const KuranOkumaEkrani()),
  _Bolum('Sesli Ayet Bul', 'Okuyarak ayeti bul', Icons.manage_search_rounded,
      const Color(0xFF00838F), (c) => const SesliAyetBulEkrani()),
  _Bolum('Sureler', '114 sure', AppIkonlari.sureler,
      const Color(0xFF5D4037), (c) => const SureListesiEkrani()),
  _Bolum('Dualar', 'Kur\'an\'dan dualar', AppIkonlari.dualar,
      const Color(0xFF1565C0), (c) => const DualarEkrani()),
  _Bolum('Esmaül Hüsna', '99 isim ve anlamı', AppIkonlari.esma,
      const Color(0xFF00838F), (c) => const EsmaulHusnaEkrani()),
  _Bolum('Notlarım', 'Sayfa notları', AppIkonlari.notlar,
      const Color(0xFF827717), (c) => const NotlarEkrani()),
  _Bolum('Ses kütüphanesi', 'İndir, dinle, yönet', Icons.download_for_offline_rounded,
      const Color(0xFF00897B), (c) => const SesKutuphanesiEkrani()),
  _Bolum('Türkçe Sesli Meal', 'Anlamı dinleyin', Icons.spatial_audio_rounded,
      const Color(0xFF6B718C), (c) => const TurkceSesliMealEkrani()),
];

final List<_Bolum> _hafizSekmesi = [
  _Bolum('Hafızlık Yap', 'Günün sayfası ve hoca dinletisi', AppIkonlari.sayfa,
      const Color(0xFF2E7D32), (c) => const HafizlikSayfaEkrani()),
  _Bolum('Ders Dinlet', 'Ezberden oku, hataları gör', AppIkonlari.ders,
      const Color(0xFFB8860B), (c) => const FonemDersEkrani()),
  _Bolum('Bulmaca', 'Ayet soruları', AppIkonlari.bulmaca,
      const Color(0xFF3949AB), (c) => const BulmacaEkrani()),
  _Bolum('Kısa Sureler', 'Namaz surelerini öğren', Icons.menu_book_rounded,
      const Color(0xFF5D4037), (c) => const KisaSurelerEkrani()),
  _Bolum('Tecvid Öğren', 'Kuralları örnekleriyle öğren', Icons.school_rounded,
      const Color(0xFF00695C), (c) => const TecvidEkrani()),
  _Bolum('Hıfzımı Test Et', 'Ayet devamı ve ezber sınavı', Icons.quiz_rounded,
      const Color(0xFF3949AB), (c) => const HifzimiTestEtEkrani()),
  _Bolum('Ezber Atölyesi', 'Gizle, tekrar et, kendini sına', Icons.auto_stories_rounded,
      const Color(0xFF7B1FA2), (c) => const EzberAtolyesiEkrani()),
  _Bolum('Hatim Planı', 'Günlük sayfa planı', AppIkonlari.hatim,
      const Color(0xFFEF6C00), (c) => const HatimEkrani()),
  _Bolum('İlerlemem', 'Seri, rozet, harita', AppIkonlari.ilerleme,
      const Color(0xFF00897B), (c) => const IlerlemeEkrani()),
  _Bolum('Ezber Programı', 'Hedefler ve öğrenci takibi', Icons.school_rounded,
      const Color(0xFF455A64), (c) => const CalismaProgramiEkrani()),
  _Bolum('Sınav ve Raporlar', 'Başarı ölçümü ve yedekleme', Icons.assessment_rounded,
      const Color(0xFF00695C), (c) => const EgitimAraclariEkrani()),
];

final List<_Bolum> _araclarSekmesi = [
  _Bolum('Namaz Vakitleri', 'Konumunuza göre', AppIkonlari.namaz,
      const Color(0xFFAD1457), (c) => const NamazEkrani()),
  _Bolum('Kıble', 'Kıble yönünü bulun', AppIkonlari.kible,
      const Color(0xFF37474F), (c) => const KibleEkrani()),
  _Bolum('Zikirmatik', 'Tesbih sayacı', AppIkonlari.zikir,
      const Color(0xFF6A1B9A), (c) => const ZikirmatikEkrani()),
  _Bolum('Ayarlar', 'Görünüm ve veriler', AppIkonlari.ayarlar,
      const Color(0xFF546E7A), (c) => const AyarlarEkrani()),
];

/// Alt gezinme çubuğu ile dört ana sekme.
class AnaIskelet extends StatefulWidget {
  const AnaIskelet({super.key});

  @override
  State<AnaIskelet> createState() => _AnaIskeletState();
}

class _AnaIskeletState extends State<AnaIskelet>
    with WidgetsBindingObserver {
  int _sekme = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AnaEkranWidget.kanal.setMethodCallHandler((c) async {
      if (c.method == 'ac') _widgettanAc(c.arguments as String?);
    });
    AnaEkranWidget.acilisHedefi().then(_widgettanAc);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AnaEkranWidget.kanal.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Okunan ders, kalınan sayfa ve ayarlar ana ekranda da güncel dursun.
    if (state == AppLifecycleState.paused) {
      AnaEkranWidget.yenile().catchError((Object _) {});
    }
  }

  /// Ana ekran widget'ına dokununca ilgili ekranı açar.
  void _widgettanAc(String? hedef) {
    if (!mounted || hedef == null) return;
    final Widget? ekran = switch (hedef) {
      'namaz' => const NamazEkrani(),
      'ders' => const FonemDersEkrani(),
      'calis' => const HafizlikSayfaEkrani(),
      'kuran' => const KuranOkumaEkrani(),
      _ => null,
    };
    if (ekran == null) return;
    final gezgin = Navigator.of(context);
    // Aynı ekran zaten açıksa ikincisi açılmaz.
    String? ustteki;
    gezgin.popUntil((r) {
      ustteki = r.settings.name;
      return true;
    });
    if (ustteki == 'widget:$hedef') return;
    gezgin.push(MaterialPageRoute(
        settings: RouteSettings(name: 'widget:$hedef'),
        builder: (_) => ekran));
  }

  Future<void> _cikisOnayi(BuildContext context) async {
    final cik = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Uygulamadan çıkılsın mı?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Çık')),
        ],
      ),
    );
    if (cik == true) SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (didPop) return;
        if (_sekme != 0) {
          setState(() => _sekme = 0);
          return;
        }
        _cikisOnayi(context);
      },
      child: _govde(context),
    );
  }

  Widget _govde(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _sekme,
        children: [
          const AnaEkran(),
          SekmeSayfasi(baslik: "Kur'an", bolumler: _kuranSekmesi),
          SekmeSayfasi(baslik: 'Hafızlık', bolumler: _hafizSekmesi),
          SekmeSayfasi(baslik: 'Araçlar', bolumler: _araclarSekmesi),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _sekme,
        onDestinationSelected: (i) => setState(() => _sekme = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(AppIkonlari.ana),
              label: 'Ana'),
          NavigationDestination(
              icon: Icon(AppIkonlari.kuranOutline),
              selectedIcon: Icon(AppIkonlari.kuran),
              label: "Kur'an"),
          NavigationDestination(
              icon: Icon(AppIkonlari.hafizlikOutline),
              selectedIcon: Icon(AppIkonlari.hafizlik),
              label: 'Hafızlık'),
          NavigationDestination(
              icon: Icon(AppIkonlari.araclarOutline),
              selectedIcon: Icon(AppIkonlari.araclar),
              label: 'Araçlar'),
        ],
      ),
    );
  }
}

/// Aranabilir, geniş ekrana uyumlu bölümler kataloğu.
class SekmeSayfasi extends StatefulWidget {
  final String baslik;
  final List<_Bolum> bolumler;
  const SekmeSayfasi({super.key, required this.baslik, required this.bolumler});
  @override
  State<SekmeSayfasi> createState() => _SekmeSayfasiState();
}

class _SekmeSayfasiState extends State<SekmeSayfasi> {
  final TextEditingController _arama = TextEditingController();
  @override
  void dispose() { _arama.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final q = aramaMetni(_arama.text);
    final liste = widget.bolumler.where((b) =>
      aramaMetni('${b.baslik} ${b.altyazi}').contains(q)).toList();
    return Scaffold(
      appBar: AppBar(title: Text(widget.baslik)),
      body: CustomScrollView(slivers: [
        SliverPadding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          sliver: SliverToBoxAdapter(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextField(controller: _arama, onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded),
                  hintText: 'Bölüm ara')),
              const SizedBox(height: 16),
            ]))),
        if (liste.isEmpty)
          const SliverFillRemaining(hasScrollBody: false,
            child: Center(child: Text('Aramanızla eşleşen bölüm bulunamadı.')))
        else
          SliverPadding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
            sliver: SliverLayoutBuilder(builder: (context, constraints) {
              final genislik = constraints.crossAxisExtent;
              // Telefonda dev kare kutular yerine dar, tek sütunlu satırlar.
              // Tabletlerde iki sütun; her durumda aynı küçük ikon sistemi.
              final sutun = genislik >= 650 ? 2 : 1;
              return SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: sutun, crossAxisSpacing: 10, mainAxisSpacing: 9,
                  mainAxisExtent: 75),
                delegate: SliverChildBuilderDelegate((context, i) =>
                  _KartTile(bolum: liste[i], onTap: () =>
                    Navigator.of(context).push(MaterialPageRoute(builder: liste[i].hedef))),
                  childCount: liste.length));
            })),
      ]),
    );
  }
}

class AnaEkran extends StatefulWidget {
  const AnaEkran({super.key});

  @override
  State<AnaEkran> createState() => _AnaEkranState();
}

class _AnaEkranState extends State<AnaEkran> {
  int _seri = 0;
  int _bugunSayfa = 0;
  int _okunanGun = 0;
  bool _bugunOkundu = false;

  /// Pazartesiden pazara bu haftanın okunan günleri.
  List<bool> _hafta = List.filled(7, false);
  late Future<Ayet?> _gununAyeti;
  late Future<(String, DateTime)?> _sonrakiVakit;
  Timer? _anaSayac;
  String _sonTarih = '';

  @override
  void initState() {
    super.initState();
    _gununAyeti = _gunAyetiGetir();
    _sonrakiVakit = _sonrakiVakitGetir();
    _seriYukle();
    _sonTarih = IlerlemeDepo.gunAnahtari(DateTime.now());
    _anaSayac = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      final tarih = IlerlemeDepo.gunAnahtari(DateTime.now());
      if (_sonTarih != tarih) {
        _sonTarih = tarih;
        _seriYukle();
      }
      setState(() => _sonrakiVakit = _sonrakiVakitGetir());
    });
  }

  @override
  void dispose() {
    _anaSayac?.cancel();
    super.dispose();
  }

  Future<void> _seriYukle() async {
    final gunler = await IlerlemeDepo.gunler();
    final bugun = DateTime.now();
    final sayfa = await bugunkuSayfaNo();
    if (!mounted) return;
    setState(() {
      _seri = IlerlemeDepo.seri(gunler, bugun);
      _bugunSayfa = sayfa;
      _okunanGun = gunler.length;
      _bugunOkundu = gunler.contains(IlerlemeDepo.gunAnahtari(bugun));
      _hafta = [
        for (var i = 1; i <= 7; i++)
          gunler.contains(IlerlemeDepo.gunAnahtari(
              DateTime(bugun.year, bugun.month, bugun.day - bugun.weekday + i))),
      ];
    });
  }

  Future<Ayet?> _gunAyetiGetir() async {
    final sayfa = await bugunkuSayfaNo();
    final ayetler = await QuranVeri.sayfa(sayfa);
    return ayetler.isEmpty ? null : ayetler.first;
  }

  /// Kayıtlı konumdan bir sonraki namaz vaktini hesaplar (konum izni istemez).
  Future<(String, DateTime)?> _sonrakiVakitGetir() async {
    final prefs = await SharedPreferences.getInstance();
    final enlem = prefs.getDouble('konum_enlem');
    final boylam = prefs.getDouble('konum_boylam');
    if (enlem == null || boylam == null) return null;
    final simdi = DateTime.now();
    final saatDilimi = simdi.timeZoneOffset.inMinutes / 60.0;
    final duzeltmeler = await VakitAyarlari.yukle();
    final bugun = VakitAyarlari.uygula(
        VakitHesap.gunVakitleri(simdi, enlem, boylam, saatDilimi), duzeltmeler);
    for (final e in bugun.entries) {
      if (e.value.isAfter(simdi)) return (e.key, e.value);
    }
    final yarin = VakitAyarlari.uygula(VakitHesap.gunVakitleri(
        DateTime(simdi.year, simdi.month, simdi.day + 1),
        enlem, boylam, saatDilimi), duzeltmeler);
    if (yarin.isEmpty) return null;
    final ilk = yarin.entries.first;
    return (ilk.key, ilk.value);
  }

  /// Bölüme git, dönünce özeti tazele.
  Future<void> _ac(WidgetBuilder hedef) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: hedef));
    _seriYukle();
    if (mounted) setState(() => _sonrakiVakit = _sonrakiVakitGetir());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            _SelamBasligi(seri: _seri),
            const SizedBox(height: kBosluk16),
            _BugunKarti(
              sayfa: _bugunSayfa,
              okundu: _bugunOkundu,
              hafta: _hafta,
              onOkut: () => _ac((_) => const HafizlikSayfaEkrani()),
              onDinlet: () => _ac((_) => const FonemDersEkrani()),
            ),
            const SizedBox(height: kBosluk12),
            IntrinsicHeight(
              child: Row(
                children: [
                  Expanded(
                    child: FutureBuilder<(String, DateTime)?>(
                      future: _sonrakiVakit,
                      builder: (context, snap) => _NamazKarti(
                        vakit: snap.data,
                        onTap: () => _ac((_) => const NamazEkrani()),
                      ),
                    ),
                  ),
                  const SizedBox(width: kBosluk12),
                  Expanded(
                    child: _SeriKarti(seri: _seri, okunanGun: _okunanGun),
                  ),
                ],
              ),
            ),
            const SizedBox(height: kBosluk24),
            const BolumBasligi('Hızlı işlemler'),
            const SizedBox(height: kBosluk12),
            LayoutBuilder(builder: (context, constraints) {
              final sutun = constraints.maxWidth > 610 ? 3 : 2;
              final islemler = <Widget>[
                _HizliIslem(icon: Icons.menu_book_rounded, ad: 'Kur’an oku',
                  renk: kYesil, onTap: () => _ac((_) => const KuranOkumaEkrani())),
                _HizliIslem(icon: Icons.manage_search_rounded, ad: 'Sesle ayet bul',
                  renk: const Color(0xFFB8912F),
                  onTap: () => _ac((_) => const SesliAyetBulEkrani())),
                _HizliIslem(icon: Icons.school_rounded, ad: 'Tecvid öğren',
                  renk: const Color(0xFF386F88), onTap: () => _ac((_) => const TecvidEkrani())),
                _HizliIslem(icon: Icons.volunteer_activism_rounded, ad: 'Dualar',
                  renk: const Color(0xFF8C687A), onTap: () => _ac((_) => const DualarEkrani())),
                _HizliIslem(icon: Icons.quiz_rounded, ad: 'Hıfzımı test et',
                  renk: const Color(0xFF3949AB), onTap: () => _ac((_) => const HifzimiTestEtEkrani())),
                _HizliIslem(icon: Icons.headphones_rounded, ad: 'Ses kütüphanesi',
                  renk: const Color(0xFF486A95), onTap: () => _ac((_) => const SesKutuphanesiEkrani())),
              ];
              return GridView.builder(
                shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                itemCount: islemler.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: sutun, crossAxisSpacing: 12, mainAxisSpacing: 12,
                  mainAxisExtent: 64),
                itemBuilder: (context, index) => islemler[index]);
            }),
            const SizedBox(height: kBosluk24),
            const BolumBasligi('Günün ayeti'),
            FutureBuilder<Ayet?>(
              future: _gununAyeti,
              builder: (context, snap) => snap.hasData && snap.data != null
                  ? _GununAyetiKarti(ayet: snap.data!)
                  : const SizedBox(height: 90),
            ),
            const SizedBox(height: kBosluk16),
            const BolumBasligi('Günün hadisi'),
            _HadisKarti(hadis: _bugununHadisi()),
            const SizedBox(height: kBosluk24),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => _ac((_) => const IlerlemeEkrani()),
                    icon: const Icon(AppIkonlari.ilerleme),
                    label: const Text('İlerlemem'),
                  ),
                ),
                const SizedBox(width: kBosluk12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _ac((_) => const AyarlarEkrani()),
                    icon: const Icon(Icons.tune_rounded),
                    label: const Text('Ayarlar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Hadis _bugununHadisi() {
    final gun = DateTime.now().difference(DateTime(DateTime.now().year, 1, 1)).inDays;
    return hadisler[gun % hadisler.length];
  }
}

class _HizliIslem extends StatelessWidget {
  final IconData icon;
  final String ad;
  final Color renk;
  final VoidCallback onTap;
  const _HizliIslem({required this.icon, required this.ad, required this.renk, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Row(children: [
            _KucukRenkliIkon(ikon: icon, renk: renk, cap: 30, ikonBoyutu: 16),
            const SizedBox(width: 9),
            Expanded(child: Text(ad, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
          ]),
        ),
      ),
    );
  }
}

const List<String> _aylar = [
  'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
  'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık',
];
const List<String> _gunler = [
  'Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar',
];

/// Selamlama ve tarih: sade, koyu yeşil başlık.
class _SelamBasligi extends StatelessWidget {
  final int seri;

  const _SelamBasligi({required this.seri});

  String get _selamlama {
    final saat = DateTime.now().hour;
    if (saat < 5) return 'Hayırlı geceler';
    if (saat < 12) return 'Hayırlı sabahlar';
    if (saat < 17) return 'Hayırlı öğleler';
    if (saat < 21) return 'Hayırlı akşamlar';
    return 'Hayırlı geceler';
  }

  String get _tarih {
    final n = DateTime.now();
    return '${n.day} ${_aylar[n.month - 1]} ${n.year}, ${_gunler[n.weekday - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 19),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kYaricap20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF075B50), Color(0xFF149E8C), Color(0xFF2F917C)],
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(painter: IslimiDesen(hucre: 56)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ',
                textDirection: TextDirection.rtl,
                style: TextStyle(fontFamily: kMushafFontu, fontSize: 22, color: kAltinAcik),
              ),
              const SizedBox(height: 14),
              Text(_selamlama,
                  style: const TextStyle(
                      color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
              const SizedBox(height: kBosluk4),
              Text(_tarih, style: const TextStyle(color: Colors.white70, fontSize: 13)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Bugünkü sayfa: ana eylemler ve haftanın durumu.
class _BugunKarti extends StatelessWidget {
  final int sayfa;
  final bool okundu;
  final List<bool> hafta;
  final VoidCallback onOkut;
  final VoidCallback onDinlet;

  const _BugunKarti({
    required this.sayfa,
    required this.okundu,
    required this.hafta,
    required this.onOkut,
    required this.onDinlet,
  });

  static const _harfler = ['P', 'S', 'Ç', 'P', 'C', 'C', 'P'];

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final bugun = DateTime.now().weekday - 1;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(sayfa == 0 ? 'Bugünkü sayfa' : 'Bugün $sayfa. sayfa',
                    style: t.titleLarge),
                const SizedBox(height: 2),
                Text(
                  okundu
                      ? 'Bugünkü ders tamamlandı, maşallah.'
                      : (sayfa == 0 ? 'Yükleniyor' : '${HafizlikSira.cuzOf(sayfa)}. cüz'),
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          if (okundu)
            Icon(AppIkonlari.tamam, color: cs.primary, size: 32),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Semantics(
                label: '${_gunler[i]}, ${hafta[i] ? 'okundu' : 'okunmadı'}',
                excludeSemantics: true,
                child: Column(children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: hafta[i] ? cs.primary : null,
                      border: Border.all(
                        width: i == bugun ? 2 : 1,
                        color: hafta[i] || i == bugun
                            ? cs.primary
                            : cs.outlineVariant,
                      ),
                    ),
                    child: hafta[i]
                        ? Icon(Icons.check_rounded, size: 18, color: cs.onPrimary)
                        : null,
                  ),
                  const SizedBox(height: 4),
                  Text(_harfler[i],
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              i == bugun ? FontWeight.w800 : FontWeight.w500,
                          color: cs.onSurfaceVariant)),
                ]),
              ),
            ),
        ]),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: onOkut,
              icon: const Icon(Icons.menu_book_rounded),
              label: const DugmeYazisi('Çalış'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
              onPressed: onDinlet,
              icon: const Icon(Icons.mic_rounded),
              label: const DugmeYazisi('Ders dinlet'),
            ),
          ),
        ]),
      ]),
    );
  }
}

/// Sonraki namaz vakti kartı.
class _NamazKarti extends StatelessWidget {
  final (String, DateTime)? vakit;
  final VoidCallback onTap;

  const _NamazKarti({required this.vakit, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final v = vakit;
    final saat = v == null
        ? null
        : '${v.$2.hour.toString().padLeft(2, '0')}:${v.$2.minute.toString().padLeft(2, '0')}';
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(AppIkonlari.namaz, color: Color(0xFFAD1457), size: 18),
            const SizedBox(width: kBosluk4),
            Flexible(child: Text('Sonraki vakit', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant))),
          ]),
          const SizedBox(height: kBosluk8),
          Text(v == null ? 'Konum ekleyin' : v.$1, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(saat ?? 'Vakitler için dokunun',
              maxLines: 2, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

/// Seri ve okunan gün kartı.
class _SeriKarti extends StatelessWidget {
  final int seri;
  final int okunanGun;

  const _SeriKarti({required this.seri, required this.okunanGun});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(AppIkonlari.seri, color: kAltin, size: 18),
            const SizedBox(width: kBosluk4),
            Flexible(child: Text('Seri',
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant))),
          ]),
          const SizedBox(height: kBosluk8),
          Text('$seri gün', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 2),
          Text('$okunanGun okunan gün', maxLines: 2, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

/// Günün hadisi kartı.
class _HadisKarti extends StatelessWidget {
  final Hadis hadis;

  const _HadisKarti({required this.hadis});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(kBosluk20),
      child: Column(
        children: [
          Text(
            '“${hadis.metin}”',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.5),
          ),
          const SizedBox(height: kBosluk12),
          Text(hadis.kaynak, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

/// Günün ayeti: bugünkü sayfanın ilk ayeti.
class _GununAyetiKarti extends StatelessWidget {
  final Ayet ayet;

  const _GununAyetiKarti({required this.ayet});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: kKagitRengi,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAltin.withOpacity(0.5)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(AppIkonlari.esma, size: 16, color: kAltin),
              const SizedBox(width: 6),
              Text(
                '${sureler[ayet.sure - 1].trAd} suresi, ${ayet.numara}. ayet',
                style: TextStyle(fontSize: 12, color: kKagitYazisi),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            ayet.metin,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: kMushafFontu,
              fontSize: 22,
              height: 1.8,
              color: kKagitYazisi,
            ),
          ),
        ],
      ),
    );
  }
}

class _Bolum {
  final String baslik;
  final String altyazi;
  final IconData ikon;
  final Color renk;
  final WidgetBuilder hedef;

  const _Bolum(this.baslik, this.altyazi, this.ikon, this.renk, this.hedef);
}

/// Her bölüm küçük, renkli bir simge ve yatay tek satır kart kullanır.
/// Büyük kare kartlar daha az özelliği gösterdiğinden kaldırıldı.
class _KartTile extends StatelessWidget {
  final _Bolum bolum;
  final VoidCallback onTap;
  const _KartTile({required this.bolum, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final renk = bolum.renk;
    return Material(
      color: cs.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Row(children: [
            _KucukRenkliIkon(ikon: bolum.ikon, renk: renk, cap: 40, ikonBoyutu: 20),
            const SizedBox(width: 11),
            Expanded(child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(bolum.baslik, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text(bolum.altyazi, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant)),
              ],
            )),
            Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant, size: 20),
          ]),
        ),
      ),
    );
  }
}

/// Büyük kare rozetler yerine dairesel, ince çerçeveli renkli ikonlar.
class _KucukRenkliIkon extends StatelessWidget {
  final IconData ikon;
  final Color renk;
  final double cap;
  final double ikonBoyutu;
  const _KucukRenkliIkon({
    required this.ikon, required this.renk, required this.cap,
    required this.ikonBoyutu,
  });

  @override
  Widget build(BuildContext context) {
    final koyu = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: cap, height: cap,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: renk.withOpacity(koyu ? .25 : .14),
        border: Border.all(color: renk.withOpacity(.23), width: .8),
      ),
      child: Icon(ikon, size: ikonBoyutu,
        color: koyu ? Color.lerp(renk, Colors.white, .35) : renk),
    );
  }
}
