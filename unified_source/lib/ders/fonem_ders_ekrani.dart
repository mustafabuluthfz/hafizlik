import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../bulmaca/sureler.dart';
import '../hafizlik/bugunku_sayfa.dart';
import '../hafizlik/hafizlik_sira.dart';
import '../hafizlik/quran_veri.dart';
import '../ortak/bilesenler.dart';
import '../ortak/ekran_acik.dart';
import '../ortak/ilerleme_depo.dart';
import '../ortak/mushaf.dart';
import '../ortak/tema.dart';
import 'ders_ekrani.dart';
import 'takip/ders_kaydi.dart';
import 'takip/ders_metni.dart';
import 'takip/hareke_yargici.dart';
import 'takip/tilavet_hizalayici.dart';
import 'takip/tilavet_motoru.dart';

enum _Asama { yukleniyor, hazir, aciliyor, dinliyor, degerlendiriyor, sonuc }

/// Ders Dinlet: seçilen sayfayı ezberden dinler, okunan yeri takip eder ve
/// farkları kelime kelime gösterir. Bütün işlem telefonda yapılır.
class FonemDersEkrani extends StatefulWidget {
  final int? ilkSayfa;

  /// Testlerde gerçek mikrofon yerine sahte motor vermek için.
  final TilavetMotoru Function()? motorKur;
  const FonemDersEkrani({super.key, this.ilkSayfa, this.motorKur});

  @override
  State<FonemDersEkrani> createState() => _FonemDersEkraniState();
}

class _FonemDersEkraniState extends State<FonemDersEkrani>
    with WidgetsBindingObserver {
  TilavetMotoru? _motor;
  _Asama _asama = _Asama.yukleniyor;
  String? _hata;

  int _bugunkuSayfa = 0;
  int _sayfa = 0;
  List<Ayet> _ayetler = [];
  int _ilk = 0, _son = 0;
  bool _ezberModu = true;
  bool _tamamlandi = false;
  List<DersKaydi> _gecmis = [];

  DersMetni? _metin;
  TilavetHizalayici? _hizalayici;
  TakipDurumu? _durum;
  Timer? _sayac;
  int _saniye = 0;
  final ValueNotifier<double> _duzey = ValueNotifier(0);
  DateTime _sonSes = DateTime.now();
  DateTime _sonBirim = DateTime.now();
  int _ipucu = 0;
  int _ipucuSonu = -1;
  Timer? _ipucuZamani;

  bool get _mesgul =>
      _asama == _Asama.aciliyor ||
      _asama == _Asama.dinliyor ||
      _asama == _Asama.degerlendiriyor;
  bool get _tumSayfa => _ilk == 0 && _son == _ayetler.length - 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _yukle();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sayac?.cancel();
    _ipucuZamani?.cancel();
    _motor?.kapat();
    _duzey.dispose();
    ekraniAcikTut(false);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Arka planda mikrofon sessizlik verir; o ana kadarki okumayı koru.
    if (state == AppLifecycleState.paused && _asama == _Asama.dinliyor) {
      _bitir(neden: 'Uygulamadan çıkıldığı için ders burada bitirildi.');
    }
  }

  Future<void> _yukle() async {
    try {
      final p = await SharedPreferences.getInstance();
      _ezberModu = p.getBool('ders_ezber_modu') ?? true;
      _gecmis = await DersKaydi.gecmis();
      _bugunkuSayfa = await bugunkuSayfaNo();
      final gunler = await IlerlemeDepo.gunler();
      _tamamlandi = gunler.contains(IlerlemeDepo.gunAnahtari(DateTime.now()));
      await _sayfayiAc(widget.ilkSayfa ?? _bugunkuSayfa);
    } catch (_) {
      if (mounted) {
        setState(() {
          _hata = 'Ders sayfası yüklenemedi.';
          _asama = _Asama.hazir;
        });
      }
    }
  }

  Future<void> _sayfayiAc(int sayfa) async {
    final ayetler = await QuranVeri.sayfa(sayfa);
    if (!mounted) return;
    setState(() {
      _sayfa = sayfa;
      _ayetler = ayetler;
      _ilk = 0;
      _son = ayetler.length - 1;
      _hazirDuruma();
    });
  }

  void _hazirDuruma() {
    _asama = _Asama.hazir;
    _durum = null;
    _metin = null;
    _hizalayici = null;
    _hata = null;
  }

  TilavetMotoru _motoruKur() {
    final m = _motor ??= widget.motorKur?.call() ?? TilavetMotoru();
    m.sesGeldi = _sesGeldi;
    m.duzeyDegisti = (d) {
      if (d > .3) _sonSes = DateTime.now();
      _duzey.value = d;
    };
    m.hata = (h) {
      if (mounted) setState(() => _hata = h);
    };
    return m;
  }

  Future<void> _basla() async {
    if (_mesgul || _ayetler.isEmpty) return;
    setState(() {
      _hazirDuruma();
      _asama = _Asama.aciliyor;
    });
    try {
      final metin = DersMetni.kur(_ayetler.sublist(_ilk, _son + 1));
      _metin = metin;
      _hizalayici = TilavetHizalayici(metin);
      _durum = _hizalayici!.degerlendir();
      final motor = _motoruKur();
      await motor.basla();
      if (!mounted) return;
      await ekraniAcikTut(true);
      _saniye = 0;
      _ipucu = 0;
      _ipucuSonu = -1;
      _sonSes = _sonBirim = DateTime.now();
      _sayac?.cancel();
      _sayac = Timer.periodic(const Duration(seconds: 1), (_) => _tik());
      HapticFeedback.mediumImpact();
      setState(() => _asama = _Asama.dinliyor);
    } on MikrofonIzniYok {
      _baslamaHatasi('Dersi dinleyebilmem için mikrofon izni gerekiyor. '
          'Telefonun Ayarlar > Uygulamalar bölümünden izin verebilirsiniz.');
    } catch (e) {
      _baslamaHatasi('Ders başlatılamadı. Mikrofonu başka bir uygulama '
          'kullanıyor olabilir; kapatıp tekrar deneyin.\n($e)');
    }
  }

  void _baslamaHatasi(String mesaj) {
    if (!mounted) return;
    setState(() {
      _hazirDuruma();
      _hata = mesaj;
    });
  }

  void _tik() {
    if (!mounted || _asama != _Asama.dinliyor) return;
    setState(() => _saniye++);
    // Son kelime okunup susulduysa dersi kendiliğinden bitir.
    if ((_durum?.sonaUlasti ?? false) &&
        DateTime.now().difference(_sonBirim).inSeconds >= 4) {
      _bitir();
    }
  }

  /// Kelime → hareke ve tecvid farkları. Tekrar okunan kelimede son okuyuş
  /// esas alınır.
  Future<Map<int, List<SesFarki>>> _harekeler(
      List<OkunusParcasi> parcalar) async {
    final sonuc = <int, List<SesFarki>>{};
    if (parcalar.isEmpty) return sonuc;
    try {
      final okunuslar = (await OkunusTablosu.yukle()).metnin(_metin!);
      if (okunuslar == null) return sonuc;
      for (final p in parcalar) {
        sonuc.addAll(HarekeYargici.degerlendir(
          kelimeler: _hizalayici!.okunanKelimeler(p.ilk, p.son),
          okunuslar: okunuslar,
          duyulan: p.okunus,
          nefesleBasladi: p.nefesleBasladi,
          nefesleBitti: p.nefesleBitti,
        ));
      }
    } catch (_) {/* Hareke bakılamazsa kelime sonucu yine gösterilir. */}
    return sonuc;
  }

  void _sesGeldi(DuyulanSesler s) {
    if (!mounted || _asama != _Asama.dinliyor) return;
    _hizalayici!.guncelle(s.harfler);
    _sonBirim = DateTime.now();
    setState(() => _durum = _hizalayici!.degerlendir(canli: true));
  }

  Future<void> _bitir({String? neden}) async {
    if (_asama != _Asama.dinliyor) return;
    _sayac?.cancel();
    setState(() => _asama = _Asama.degerlendiriyor);
    try {
      final sesler = await _motor!.bitir();
      if (!mounted) return;
      _hizalayici!.guncelle(sesler.harfler);
      final d = _hizalayici!
          .degerlendir()
          .harekeyle(await _harekeler(sesler.okunuslar));
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      if (d.okunan == 0) {
        setState(() {
          _hazirDuruma();
          _hata = sesler.harfler.isEmpty
              ? 'Hiç okuma duyulmadı. Telefonu ağzınıza yaklaştırıp tekrar deneyin.'
              : 'Okuduğunuz yer seçilen ayetlerle eşleşmedi. '
                  'Sayfa $_sayfa seçili; doğru sayfada olduğunuzu kontrol edin.';
        });
        return;
      }
      setState(() {
        _durum = d;
        _asama = _Asama.sonuc;
        _hata = neden;
      });
      final gecmis = await DersKaydi.ekle(DersKaydi(
        tarih: DateTime.now(),
        sayfa: _sayfa,
        puan: d.puan,
        okunan: d.okunan,
        toplam: d.toplam,
        ipucu: _ipucu,
      ));
      if (mounted) setState(() => _gecmis = gecmis);
      if (d.gecti && _ezberModu && _tumSayfa && _sayfa == _bugunkuSayfa) {
        await _dersiTamamla();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _asama = _Asama.sonuc;
          _hata = 'Son sesler değerlendirilemedi; o ana kadarki sonuç gösteriliyor. ($e)';
        });
      }
    } finally {
      await ekraniAcikTut(false);
    }
  }

  Future<void> _dersiTamamla() async {
    await IlerlemeDepo.gunuIsaretle(DateTime.now(), true);
    if (mounted) setState(() => _tamamlandi = true);
  }

  Future<void> _hocaOnayi() async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Ders tamamlandı sayılsın mı?'),
        content: const Text(
            'Dersinizi hocanız dinlediyse veya otomatik sonucun yanıldığını '
            'düşünüyorsanız bugünkü dersi tamamlandı olarak işaretleyebilirsiniz.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Vazgeç')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Tamamlandı')),
        ],
      ),
    );
    if (onay == true) await _dersiTamamla();
  }

  /// Takılan talebeye sıradaki üç kelimeyi kısa süre gösterir.
  void _ipucuVer() {
    final d = _durum;
    if (d == null || _asama != _Asama.dinliyor) return;
    _ipucuZamani?.cancel();
    setState(() {
      _ipucu++;
      _ipucuSonu = (d.konum + 3).clamp(0, d.toplam - 1).toInt();
    });
    _ipucuZamani = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _ipucuSonu = -1);
    });
  }

  Future<bool> _birakmaOnayi() async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Ders bırakılsın mı?'),
          content: const Text('Okumanız değerlendirilmeden silinir.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Derse dön')),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Bırak')),
          ],
        ),
      ) ??
      false;

  Future<void> _sayfaDegistir() async {
    final s = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SayfaSecici(sayfa: _sayfa, bugunku: _bugunkuSayfa),
    );
    if (s != null) await _sayfayiAc(s);
  }

  /// Hatalı ilk ve son ayet arasını yeni ders olarak seçer.
  void _hatalariCalis() {
    final d = _durum, m = _metin;
    if (d == null || m == null) return;
    var ilk = -1, son = -1;
    for (var i = 0; i < d.kelimeler.length; i++) {
      if (d.kelimeler[i].durum == KelimeSonucu.dogru) continue;
      final v = m.kelimeler[i].ayet;
      if (ilk < 0) ilk = v;
      son = v;
    }
    if (ilk < 0) return;
    setState(() {
      final taban = _ilk;
      _hazirDuruma();
      _ilk = taban + ilk;
      _son = taban + son;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_mesgul,
      onPopInvoked: (cikti) async {
        if (cikti || _asama != _Asama.dinliyor) return;
        final gezgin = Navigator.of(context);
        if (await _birakmaOnayi() && mounted) gezgin.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Ders Dinlet'),
          actions: [
            if (!_mesgul)
              PopupMenuButton<int>(
                tooltip: 'Diğer seçenekler',
                onSelected: (_) async {
                  await _motor?.kapat();
                  _motor = null;
                  if (!context.mounted) return;
                  Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const DersEkrani()));
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 0, child: Text('Temel kelime kontrolü')),
                ],
              ),
          ],
        ),
        body: switch (_asama) {
          _Asama.yukleniyor => const Center(child: CircularProgressIndicator()),
          _Asama.hazir => _hazirlik(),
          _Asama.aciliyor => const _Bekleme(
              baslik: 'Ders hazırlanıyor',
              aciklama: 'İlk açılışta ses modeli telefona yerleştirilir; '
                  'bu birkaç saniye sürebilir.'),
          _Asama.dinliyor => _dinleme(),
          _Asama.degerlendiriyor => const _Bekleme(
              baslik: 'Okumanız değerlendiriliyor',
              aciklama: 'Son kelimeler de dinleniyor.'),
          _Asama.sonuc => _sonucGorunumu(),
        },
        bottomNavigationBar: _altCubuk(),
      ),
    );
  }

  Widget? _altCubuk() {
    if (_asama == _Asama.yukleniyor ||
        _asama == _Asama.aciliyor ||
        _asama == _Asama.degerlendiriyor ||
        _ayetler.isEmpty) {
      return null;
    }
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: switch (_asama) {
        _Asama.dinliyor => Row(children: [
            if (_ezberModu) ...[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _ipucuVer,
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(56)),
                  icon: const Icon(Icons.lightbulb_outline_rounded),
                  label: const DugmeYazisi('İpucu'),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                onPressed: _bitir,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  backgroundColor: cs.error,
                  foregroundColor: cs.onError,
                ),
                icon: const Icon(Icons.stop_rounded),
                label: const DugmeYazisi('Dersi bitir'),
              ),
            ),
          ]),
        _Asama.sonuc => Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => setState(_hazirDuruma),
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56)),
                child: const DugmeYazisi('Ders seçimi'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: _basla,
                style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(56)),
                icon: const Icon(Icons.mic_rounded),
                label: const DugmeYazisi('Tekrar oku'),
              ),
            ),
          ]),
        _ => FilledButton.icon(
            onPressed: _basla,
            style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56)),
            icon: const Icon(Icons.mic_rounded),
            label: const Text('Okumaya başla'),
          ),
      },
    );
  }

  // ── Hazırlık ────────────────────────────────────────────────

  Widget _hazirlik() {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    if (_ayetler.isEmpty) {
      return Center(child: Text(_hata ?? 'Ders sayfası yüklenemedi.'));
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (_hata != null) _Uyari(metin: _hata!),
        Card(
          child: Column(children: [
            ListTile(
              contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              leading: _SayfaRozeti(sayfa: _sayfa),
              title: Text(
                  _sayfa == _bugunkuSayfa ? 'Bugünkü ders' : 'Seçilen sayfa',
                  style: t.titleMedium),
              subtitle: Text(_sayfa == _bugunkuSayfa && _tamamlandi
                  ? '${HafizlikSira.cuzOf(_sayfa)}. cüz · bugün tamamlandı'
                  : '${HafizlikSira.cuzOf(_sayfa)}. cüz · '
                      '${sureler[_ayetler.first.sure - 1].trAd}'),
              trailing: TextButton(
                  onPressed: _sayfaDegistir, child: const Text('Değiştir')),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Row(children: [
                Expanded(child: _ayetSecimi('İlk ayet', _ilk, 0, (v) {
                  _ilk = v;
                  if (_son < v) _son = v;
                })),
                const SizedBox(width: 12),
                Expanded(child: _ayetSecimi('Son ayet', _son, _ilk, (v) {
                  _son = v;
                })),
              ]),
            ),
            SwitchListTile(
              title: const Text('Ezberden okuyacağım'),
              subtitle: Text(_ezberModu
                  ? 'Okurken sayfa gizlenir, sonunda açılır.'
                  : 'Okurken sayfa açık kalır, kelimeler renklenir.'),
              value: _ezberModu,
              onChanged: (v) async {
                setState(() => _ezberModu = v);
                final p = await SharedPreferences.getInstance();
                await p.setBool('ders_ezber_modu', v);
              },
            ),
          ]),
        ),
        const SizedBox(height: 16),
        MushafSayfaGorunumu(ayetler: _ayetler.sublist(_ilk, _son + 1)),
        if (_gecmis.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('Son dersler', style: t.titleMedium),
          const SizedBox(height: 8),
          Card(
            child: Column(children: [
              for (final k in _gecmis.take(5))
                ListTile(
                  title: Text('Sayfa ${k.sayfa}'),
                  subtitle: Text('${k.tarih.day}.${k.tarih.month}.${k.tarih.year}'
                      ' · ${k.okunan}/${k.toplam} kelime'
                      '${k.ipucu > 0 ? ' · ${k.ipucu} ipucu' : ''}'),
                  trailing: Text('${k.puan}',
                      style: t.titleLarge?.copyWith(color: cs.primary)),
                  onTap: () => _sayfayiAc(k.sayfa),
                ),
            ]),
          ),
        ],
        const SizedBox(height: 16),
        Text(
          'Eûzü-besmele ile başlayabilir, takılınca geri dönüp tekrar edebilirsiniz. '
          'Harf ve hareke farkları ile kalkale, gunne, ihfâ ve med dinlenir; '
          'emin olunmayan yerde uyarı verilmez. '
          'Ses telefonunuzdan çıkmaz. Sonuç yardımcı bir değerlendirmedir, '
          'hocanızın dinlemesinin yerini tutmaz.',
          style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _ayetSecimi(
      String ad, int deger, int enAz, void Function(int) degisti) {
    final tekSure = _ayetler.first.sure == _ayetler.last.sure;
    return DropdownButtonFormField<int>(
      key: ValueKey('$ad-$_sayfa-$enAz-$deger'),
      value: deger,
      isExpanded: true,
      decoration: InputDecoration(labelText: ad),
      items: [
        for (var i = enAz; i < _ayetler.length; i++)
          DropdownMenuItem(
            value: i,
            child: Text(
              tekSure
                  ? '${_ayetler[i].numara}. ayet'
                  : '${sureler[_ayetler[i].sure - 1].trAd} ${_ayetler[i].numara}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (v) {
        if (v != null) setState(() => degisti(v));
      },
    );
  }

  // ── Dinleme ─────────────────────────────────────────────────

  String get _dinlemeMesaji {
    final simdi = DateTime.now();
    final d = _durum;
    if (simdi.difference(_sonSes).inSeconds >= 6) {
      return 'Ses gelmiyor. Telefonu biraz yaklaştırın.';
    }
    if (d == null || d.okunan == 0) return 'Sizi dinliyorum…';
    if (d.sonaUlasti) return 'Sona geldiniz, ders birazdan bitecek.';
    if (simdi.difference(_sonBirim).inSeconds >= 8) {
      return _ezberModu
          ? 'Takıldıysanız “İpucu”na dokunun veya birkaç kelime geriden alın.'
          : 'Kaldığınız yerden devam edebilirsiniz.';
    }
    return 'Okumanızı takip ediyorum';
  }

  Widget _dinleme() {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final d = _durum!;
    final sure =
        '${_saniye ~/ 60}:${(_saniye % 60).toString().padLeft(2, '0')}';
    final ust = Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: Text('${d.okunan} / ${d.toplam} kelime',
                style: t.titleMedium),
          ),
          Text(sure,
              style: t.titleMedium?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()])),
        ]),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: d.toplam == 0 ? 0 : (d.konum + 1) / d.toplam,
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
        ),
        if (_hata != null)
          Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _Uyari(metin: _hata!)),
      ]),
    );
    if (!_ezberModu) {
      return Column(children: [
        ust,
        SizedBox(height: 36, child: _SesDalgasi(duzey: _duzey, kucuk: true)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Text(_dinlemeMesaji,
              textAlign: TextAlign.center,
              style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: _RenkliSayfa(metin: _metin!, durum: d, canli: true),
          ),
        ),
      ]);
    }
    return Column(children: [
      ust,
      Expanded(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(height: 120, child: _SesDalgasi(duzey: _duzey)),
              const SizedBox(height: 24),
              Text(_dinlemeMesaji,
                  textAlign: TextAlign.center, style: t.titleMedium),
              const SizedBox(height: 24),
              SizedBox(
                height: 84,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: _ipucuSonu < 0
                      ? const SizedBox.shrink()
                      : Text(
                          _kelimeler(d.konum + 1, _ipucuSonu),
                          key: ValueKey('$_ipucu'),
                          textDirection: TextDirection.rtl,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontFamily: kMushafFontu,
                              fontSize: 32,
                              height: 1.9,
                              color: cs.primary),
                        ),
                ),
              ),
            ]),
          ),
        ),
      ),
    ]);
  }

  String _kelimeler(int ilk, int son) {
    final k = _metin!.kelimeler;
    return [
      for (var i = ilk; i <= son && i < k.length; i++) k[i].metin,
    ].join(' ');
  }

  // ── Sonuç ───────────────────────────────────────────────────

  Widget _sonucGorunumu() {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final d = _durum!;
    final kalan = d.say(KelimeSonucu.bekliyor);
    final hatalar = [
      for (var i = 0; i < d.kelimeler.length; i++)
        if (d.kelimeler[i].durum != KelimeSonucu.dogru &&
            d.kelimeler[i].durum != KelimeSonucu.bekliyor)
          i,
    ];
    final baslik = d.gecti
        ? 'Maşallah, güzel okudunuz'
        : kalan > d.toplam * .3
            ? 'Bir bölüm okunmadı'
            : 'Biraz daha tekrar gerekiyor';
    final bugunkuDers = _sayfa == _bugunkuSayfa;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (_hata != null) _Uyari(metin: _hata!),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(children: [
              Row(children: [
                SizedBox(
                  width: 84,
                  height: 84,
                  child: Stack(alignment: Alignment.center, children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: d.puan / 100,
                        strokeWidth: 8,
                        strokeCap: StrokeCap.round,
                        backgroundColor: cs.primaryContainer,
                      ),
                    ),
                    Text('${d.puan}', style: t.headlineSmall),
                  ]),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(baslik, style: t.titleLarge),
                      const SizedBox(height: 4),
                      Text(
                        '${d.toplam} kelimenin ${d.okunan} tanesi okundu'
                        '${_ipucu > 0 ? ', $_ipucu ipucu' : ''}',
                        style: t.bodyMedium
                            ?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ]),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: Wrap(spacing: 16, runSpacing: 8, children: [
                  for (final s in KelimeSonucu.values)
                    if (d.say(s) > 0) _Gosterge(durum: s, sayi: d.say(s)),
                ]),
              ),
              if (bugunkuDers) ...[
                const Divider(height: 32),
                if (_tamamlandi)
                  Row(children: [
                    Icon(Icons.verified_rounded, color: cs.primary),
                    const SizedBox(width: 8),
                    const Expanded(child: Text('Bugünkü ders tamamlandı')),
                  ])
                else
                  Row(children: [
                    const Expanded(
                        child: Text('Bugünkü ders henüz tamamlanmadı')),
                    TextButton(
                        onPressed: _hocaOnayi,
                        child: const Text('Tamamlandı say')),
                  ]),
              ],
            ]),
          ),
        ),
        const SizedBox(height: 16),
        Text('Ayrıntı için renkli kelimeye dokunun.',
            style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        const SizedBox(height: 8),
        _RenkliSayfa(metin: _metin!, durum: d, dokunuldu: _kelimeAyrintisi),
        if (hatalar.isNotEmpty) ...[
          const SizedBox(height: 24),
          Row(children: [
            Expanded(child: Text('Çalışılacak yerler', style: t.titleMedium)),
            TextButton(
                onPressed: _hatalariCalis, child: const Text('Bu bölümü çalış')),
          ]),
          const SizedBox(height: 4),
          Card(
            child: Column(children: [
              for (final i in hatalar.take(30))
                ListTile(
                  leading: Icon(_simge(d.kelimeler[i].durum),
                      color: _renk(context, d.kelimeler[i].durum)),
                  title: Text(_kelimeler(i, i),
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                          fontFamily: kMushafFontu, fontSize: 24)),
                  subtitle: Text(_kisaAciklama(i)),
                  onTap: () => _kelimeAyrintisi(i),
                ),
            ]),
          ),
          if (hatalar.length > 30)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('ve ${hatalar.length - 30} kelime daha',
                  style: t.bodySmall),
            ),
        ],
      ],
    );
  }

  String _yer(int i) {
    final a = _metin!.ayetler[_metin!.kelimeler[i].ayet];
    return '${sureler[a.sure - 1].trAd}, ${a.numara}. ayet';
  }

  String _kisaAciklama(int i) {
    final k = _durum!.kelimeler[i];
    return '${_yer(i)} · '
        '${k.farklar.isEmpty ? _ad(k.durum) : k.farklar.first.aciklama}';
  }

  void _kelimeAyrintisi(int i) {
    final k = _durum!.kelimeler[i];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) {
        final t = Theme.of(c).textTheme;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(_kelimeler(i, i),
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontFamily: kMushafFontu, fontSize: 40, height: 1.8)),
                Text(_yer(i), textAlign: TextAlign.center),
                const SizedBox(height: 16),
                Text(_ad(k.durum),
                    style: t.titleMedium
                        ?.copyWith(color: _renk(c, k.durum))),
                const SizedBox(height: 8),
                if (k.durum == KelimeSonucu.dogru)
                  const Text('Bu kelimede belirgin bir fark duyulmadı.'),
                if (k.durum == KelimeSonucu.atlandi)
                  const Text('Önceki ve sonraki kelimeler duyuldu ama bu '
                      'kelime duyulmadı ya da anlaşılamadı.'),
                for (final f in k.farklar)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(_simge(f.tur), color: _renk(c, f.tur)),
                    title: Text(f.aciklama),
                    subtitle: Text([
                      if (f.beklenen.isNotEmpty) 'Beklenen: ${f.beklenen}',
                      if (f.algilanan.isNotEmpty) 'Duyulan: ${f.algilanan}',
                    ].join('   ')),
                  ),
                if (k.farklar.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                        'Otomatik değerlendirme yanılabilir. Emin olmak için '
                        'kelimeyi tekrar okuyun veya hocanıza sorun.',
                        style: t.bodySmall),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

String _ad(KelimeSonucu s) => switch (s) {
      KelimeSonucu.dogru => 'Doğru',
      KelimeSonucu.harf => 'Harf farkı',
      KelimeSonucu.supheli => 'Kontrol edin',
      KelimeSonucu.hareke => 'Hareke farkı',
      KelimeSonucu.tecvid => 'Tecvid farkı',
      KelimeSonucu.atlandi => 'Duyulmadı',
      KelimeSonucu.bekliyor => 'Okunmadı',
    };

IconData _simge(KelimeSonucu s) => switch (s) {
      KelimeSonucu.dogru => Icons.check_circle_rounded,
      KelimeSonucu.harf => Icons.cancel_rounded,
      KelimeSonucu.supheli => Icons.error_rounded,
      KelimeSonucu.hareke => Icons.change_circle_rounded,
      KelimeSonucu.tecvid => Icons.graphic_eq_rounded,
      KelimeSonucu.atlandi => Icons.help_rounded,
      KelimeSonucu.bekliyor => Icons.circle_outlined,
    };

Color _renk(BuildContext context, KelimeSonucu s) {
  final koyu = Theme.of(context).brightness == Brightness.dark;
  return switch (s) {
    KelimeSonucu.dogru =>
      koyu ? const Color(0xFF6FD39B) : const Color(0xFF1B7F4B),
    KelimeSonucu.harf =>
      koyu ? const Color(0xFFFF9A91) : const Color(0xFFC0352B),
    KelimeSonucu.supheli =>
      koyu ? const Color(0xFFE3CF7A) : const Color(0xFF7A6400),
    KelimeSonucu.hareke =>
      koyu ? const Color(0xFFFFB871) : const Color(0xFFB45309),
    KelimeSonucu.tecvid =>
      koyu ? const Color(0xFFCDB0FF) : const Color(0xFF7446B8),
    KelimeSonucu.atlandi =>
      koyu ? const Color(0xFF9FB4C7) : const Color(0xFF55697B),
    KelimeSonucu.bekliyor => Theme.of(context).colorScheme.onSurface,
  };
}

/// Kelimeleri sonuç renkleriyle gösteren sayfa.
class _RenkliSayfa extends StatelessWidget {
  final DersMetni metin;
  final TakipDurumu durum;
  final bool canli;
  final void Function(int)? dokunuldu;

  const _RenkliSayfa(
      {required this.metin,
      required this.durum,
      this.canli = false,
      this.dokunuldu});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ayetler = <int, List<int>>{};
    for (var i = 0; i < metin.kelimeler.length; i++) {
      (ayetler[metin.kelimeler[i].ayet] ??= []).add(i);
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: ValueListenableBuilder<double>(
          valueListenable: kMushafYaziBoyutu,
          builder: (context, boyut, _) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final e in ayetler.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Wrap(
                    textDirection: TextDirection.rtl,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 2,
                    runSpacing: 2,
                    children: [
                      for (final i in e.value) _kelime(context, i, boyut),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          '﴿${arapcaRakam(metin.ayetler[e.key].numara)}﴾',
                          textDirection: TextDirection.rtl,
                          style: TextStyle(
                              fontFamily: kMushafFontu,
                              fontSize: boyut * .8,
                              color: cs.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _kelime(BuildContext context, int i, double boyut) {
    final s = durum.kelimeler[i].durum;
    final yazi = metin.kelimeler[i].metin;
    final renk = _renk(context, s);
    final belirgin = s != KelimeSonucu.bekliyor && s != KelimeSonucu.dogru;
    final siradaki = canli && i == durum.konum + 1;
    return Semantics(
      label: '$yazi, ${_ad(s)}',
      button: dokunuldu != null,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: dokunuldu == null || s == KelimeSonucu.bekliyor
            ? null
            : () => dokunuldu!(i),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          decoration: BoxDecoration(
            color: siradaki
                ? Theme.of(context).colorScheme.primaryContainer
                : belirgin
                    ? renk.withOpacity(.14)
                    : null,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(yazi,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                  fontFamily: kMushafFontu,
                  fontSize: boyut,
                  height: 1.9,
                  color: renk)),
        ),
      ),
    );
  }
}

/// Mikrofon düzeyini gösteren çubuklar: uygulamanın duyduğu anlaşılsın diye.
class _SesDalgasi extends StatefulWidget {
  final ValueNotifier<double> duzey;
  final bool kucuk;
  const _SesDalgasi({required this.duzey, this.kucuk = false});

  @override
  State<_SesDalgasi> createState() => _SesDalgasiState();
}

class _SesDalgasiState extends State<_SesDalgasi> {
  final List<double> _son = List.filled(25, 0, growable: true);

  @override
  void initState() {
    super.initState();
    widget.duzey.addListener(_yeni);
  }

  @override
  void dispose() {
    widget.duzey.removeListener(_yeni);
    super.dispose();
  }

  void _yeni() => setState(() {
        _son
          ..removeAt(0)
          ..add(widget.duzey.value);
      });

  @override
  Widget build(BuildContext context) {
    final renk = Theme.of(context).colorScheme.primary;
    final en = widget.kucuk ? 32.0 : 112.0;
    return ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final d in _son)
            Container(
              width: widget.kucuk ? 4 : 6,
              height: 6 + d * (en - 6),
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: renk.withOpacity(.35 + d * .65),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    );
  }
}

class _Gosterge extends StatelessWidget {
  final KelimeSonucu durum;
  final int sayi;
  const _Gosterge({required this.durum, required this.sayi});

  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(_simge(durum), size: 18, color: _renk(context, durum)),
        const SizedBox(width: 6),
        Text('${_ad(durum)}: $sayi'),
      ]);
}

class _SayfaRozeti extends StatelessWidget {
  final int sayfa;
  const _SayfaRozeti({required this.sayfa});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          color: cs.primaryContainer, borderRadius: BorderRadius.circular(14)),
      child: Text('$sayfa',
          style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: cs.onPrimaryContainer)),
    );
  }
}

class _Uyari extends StatelessWidget {
  final String metin;
  const _Uyari({required this.metin});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: cs.errorContainer, borderRadius: BorderRadius.circular(12)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_outline_rounded, color: cs.onErrorContainer),
        const SizedBox(width: 10),
        Expanded(
            child: Text(metin, style: TextStyle(color: cs.onErrorContainer))),
      ]),
    );
  }
}

class _Bekleme extends StatelessWidget {
  final String baslik;
  final String aciklama;
  const _Bekleme({required this.baslik, required this.aciklama});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 24),
            Text(baslik, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(aciklama, textAlign: TextAlign.center),
          ]),
        ),
      );
}

class _SayfaSecici extends StatefulWidget {
  final int sayfa;
  final int bugunku;
  const _SayfaSecici({required this.sayfa, required this.bugunku});

  @override
  State<_SayfaSecici> createState() => _SayfaSeciciState();
}

class _SayfaSeciciState extends State<_SayfaSecici> {
  late final _kontrol = TextEditingController(text: '${widget.sayfa}');
  String? _hata;

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  void _sec() {
    final s = int.tryParse(_kontrol.text.trim());
    if (s == null || s < 1 || s > HafizlikSira.toplamSayfa) {
      setState(() => _hata = '1 ile 604 arasında bir sayfa yazın.');
      return;
    }
    Navigator.pop(context, s);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
              16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Hangi sayfayı okuyacaksınız?',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              TextField(
                controller: _kontrol,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                    labelText: 'Sayfa (1-604)', errorText: _hata),
                onSubmitted: (_) => _sec(),
              ),
              const SizedBox(height: 12),
              FilledButton(onPressed: _sec, child: const Text('Bu sayfayı aç')),
              const SizedBox(height: 20),
              DropdownButtonFormField<int>(
                isExpanded: true,
                decoration: const InputDecoration(
                    labelText: 'veya surenin ilk sayfasını aç'),
                items: [
                  for (final s in sureler)
                    DropdownMenuItem(
                        value: s.no, child: Text('${s.no}. ${s.trAd}')),
                ],
                onChanged: (v) async {
                  if (v == null) return;
                  final gezgin = Navigator.of(context);
                  final sayfa = await QuranVeri.sureninIlkSayfasi(v);
                  if (mounted) gezgin.pop(sayfa);
                },
              ),
              if (widget.sayfa != widget.bugunku) ...[
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => Navigator.pop(context, widget.bugunku),
                  child: Text('Bugünkü sayfaya dön (${widget.bugunku})'),
                ),
              ],
            ],
          ),
        ),
      );
}
