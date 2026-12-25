import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ders/fonem_ders_ekrani.dart';
import '../ders/takip/ders_kaydi.dart';
import '../hafizlik/bugunku_sayfa.dart';
import '../hafizlik/hafizlik_sira.dart';
import '../ortak/bilesenler.dart';
import '../ortak/ilerleme_depo.dart';
import '../hafizlik/quran_veri.dart';
import '../kuran/kuran_okuma_ekrani.dart';
import '../ortak/tema.dart';

/// İlerlemem: seri, okunan gün sayısı, tur, halka grafik ve rozetler.
class IlerlemeEkrani extends StatefulWidget {
  const IlerlemeEkrani({super.key});

  @override
  State<IlerlemeEkrani> createState() => _IlerlemeEkraniState();
}

class _IlerlemeEkraniState extends State<IlerlemeEkrani> {
  bool _yukleniyor = true;
  int _gun = 0; // başlangıçtan bugüne kaç gün (bugün dahil)
  int _sayfa = 0;
  int _okunanGun = 0;
  int _seri = 0;
  List<Rozet> _rozetler = [];
  List<MapEntry<DateTime, int>> _tekrar = [];
  Set<int> _okunanSayfalar = {};
  int _okunanAyet = 0;
  Set<String> _calisilanGunler = {};
  List<DersKaydi> _dersler = [];

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    final sayfa = await bugunkuSayfaNo();
    final prefs = await SharedPreferences.getInstance();
    final kayit = prefs.getString('baslangic_tarihi');
    final bugun = DateTime.now();
    final b = (kayit == null ? null : DateTime.tryParse(kayit)) ??
        DateTime(bugun.year, bugun.month, bugun.day);
    final fark = DateTime.utc(bugun.year, bugun.month, bugun.day)
        .difference(DateTime.utc(b.year, b.month, b.day))
        .inDays;
    final gunler = await IlerlemeDepo.gunler();
    final seri = IlerlemeDepo.seri(gunler, bugun);
    final rozetler = await IlerlemeDepo.rozetler(bugun: bugun);

    // Okunan günlerin sayfaları → sayfa ve ayet sayıları
    final okunan = <int>{};
    for (final k in gunler) {
      final t = DateTime.tryParse(k);
      if (t != null) okunan.add(IlerlemeDepo.sayfaGununde(b, t));
    }
    final tumAyetler = await QuranVeri.tumAyetler();
    final ayetSayisi = tumAyetler.where((a) => okunan.contains(a.sayfa)).length;

    // Son okunan 10 günün sayfaları (tekrar için)
    final tekrar = <MapEntry<DateTime, int>>[];
    for (final k in (gunler.toList()..sort()).reversed.take(10)) {
      final t = DateTime.tryParse(k);
      if (t == null) continue;
      tekrar.add(MapEntry(t, IlerlemeDepo.sayfaGununde(b, t)));
    }

    final dersler = await DersKaydi.gecmis();
    if (!mounted) return;
    setState(() {
      _dersler = dersler;
      _gun = fark + 1;
      _sayfa = sayfa;
      _okunanGun = gunler.length;
      _seri = seri;
      _rozetler = rozetler;
      _tekrar = tekrar;
      _okunanSayfalar = okunan;
      _okunanAyet = ayetSayisi;
      _calisilanGunler = gunler;
      _yukleniyor = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final dongu = HafizlikSira.dongu;
    final gunIci = _gun <= 0 ? 0 : ((_gun - 1) % dongu) + 1;
    final kazanilan = _rozetler.where((r) => r.kazanildi).length;
    Widget baslik(String s) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 8),
        child: Text(s, style: t.titleMedium));

    return Scaffold(
      appBar: AppBar(title: const Text('İlerlemem')),
      body: _yukleniyor
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(children: [
                      SizedBox.square(
                        dimension: 96,
                        child: Stack(alignment: Alignment.center, children: [
                          SizedBox.expand(
                            child: CircularProgressIndicator(
                              value: gunIci / dongu,
                              strokeWidth: 9,
                              strokeCap: StrokeCap.round,
                              backgroundColor: cs.primaryContainer,
                            ),
                          ),
                          Text('$gunIci/$dongu', style: t.titleLarge),
                        ]),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                _seri > 0
                                    ? '$_seri gündür aralıksız'
                                    : 'Bugün başlayın',
                                style: t.titleLarge),
                            const SizedBox(height: 4),
                            Text(
                              '${(_gun <= 0 ? 0 : (_gun - 1) ~/ dongu) + 1}. turun $gunIci. günü'
                              '${_sayfa == 0 ? '' : ', bugün $_sayfa. sayfa'}',
                              style: t.bodyMedium
                                  ?.copyWith(color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                OlcumKarti(children: [
                  Olcum('$_okunanGun', 'gün okundu'),
                  Olcum('${_okunanSayfalar.length}', 'farklı sayfa'),
                  Olcum('$_okunanAyet', 'ayet'),
                ]),
                baslik('Son dört hafta'),
                Card(
                  child: Padding(
                      padding: const EdgeInsets.all(16), child: _takvim(cs)),
                ),
                if (_dersler.isNotEmpty) ...[
                  baslik('Ders dinletme sonuçları'),
                  ListeKarti(children: [
                    for (final d in _dersler.take(5))
                      ListTile(
                        leading: NumaraRozeti('${d.sayfa}'),
                        title: Text('${d.okunan} / ${d.toplam} kelime okundu'),
                        subtitle: Text(
                            '${d.tarih.day}.${d.tarih.month}.${d.tarih.year}'),
                        trailing: Text('${d.puan}',
                            style:
                                t.titleLarge?.copyWith(color: cs.primary)),
                        onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) =>
                                    FonemDersEkrani(ilkSayfa: d.sayfa))),
                      ),
                  ]),
                ],
                baslik('Cüz haritası'),
                _CuzHaritasi(okunanSayfalar: _okunanSayfalar),
                if (_tekrar.isNotEmpty) ...[
                  baslik('Tekrar edilecek sayfalar'),
                  ListeKarti(children: [
                    for (final e in _tekrar.take(5))
                      ListTile(
                        leading: NumaraRozeti('${e.value}'),
                        title: Text('${HafizlikSira.cuzOf(e.value)}. cüz'),
                        subtitle: Text(
                            '${e.key.day}.${e.key.month}.${e.key.year} günü okundu'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => KuranOkumaEkrani(
                                    baslangicSayfa: e.value))),
                      ),
                  ]),
                ],
                baslik('Rozetler, $kazanilan / ${_rozetler.length}'),
                ListeKarti(children: [
                  for (final r in [
                    ..._rozetler.where((r) => r.kazanildi),
                    ..._rozetler.where((r) => !r.kazanildi),
                  ])
                    ListTile(
                      leading: Icon(r.kazanildi ? r.ikon : Icons.lock_outline_rounded,
                          size: 28,
                          color: r.kazanildi ? kAltin : cs.outline),
                      title: Text(r.ad,
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: r.kazanildi ? null : cs.onSurfaceVariant)),
                      subtitle: Text(r.aciklama),
                    ),
                ]),
                DipNot('Her gün bir sayfa okunur. $dongu günlük tur bitince '
                    'yeni tur başlar.'),
              ],
            ),
    );
  }

  /// Pazartesiden başlayan son dört hafta.
  Widget _takvim(ColorScheme cs) {
    final bugun = DateTime.now();
    final ilk = DateTime(
        bugun.year, bugun.month, bugun.day - (bugun.weekday - 1) - 21);
    const harfler = ['P', 'S', 'Ç', 'P', 'C', 'C', 'P'];
    return Column(children: [
      Row(children: [
        for (final h in harfler)
          Expanded(
            child: Text(h,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          ),
      ]),
      for (var hafta = 0; hafta < 4; hafta++)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: [
            for (var g = 0; g < 7; g++)
              Expanded(
                child: Center(
                  child: _gunKutusu(
                      DateTime(ilk.year, ilk.month, ilk.day + hafta * 7 + g),
                      bugun,
                      cs),
                ),
              ),
          ]),
        ),
    ]);
  }

  Widget _gunKutusu(DateTime gun, DateTime bugun, ColorScheme cs) {
    final okundu = _calisilanGunler.contains(IlerlemeDepo.gunAnahtari(gun));
    final bu = IlerlemeDepo.gunAnahtari(gun) == IlerlemeDepo.gunAnahtari(bugun);
    final ileri = gun.isAfter(bugun);
    return Semantics(
      label: '${gun.day}.${gun.month}, ${okundu ? 'okundu' : 'okunmadı'}',
      excludeSemantics: true,
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: okundu
              ? cs.primary
              : ileri
                  ? null
                  : cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(10),
          border: bu ? Border.all(color: cs.primary, width: 2) : null,
        ),
        child: Text('${gun.day}',
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: okundu
                    ? cs.onPrimary
                    : ileri
                        ? cs.outline
                        : cs.onSurfaceVariant)),
      ),
    );
  }
}

/// 30 cüzün her biri, okunan sayfa oranına göre dolar.
class _CuzHaritasi extends StatelessWidget {
  final Set<int> okunanSayfalar;
  const _CuzHaritasi({required this.okunanSayfalar});

  @override
  Widget build(BuildContext context) => GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 6,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        children: [for (var c = 1; c <= 30; c++) _cuzKutusu(context, c)],
      );

  Widget _cuzKutusu(BuildContext context, int c) {
    final cs = Theme.of(context).colorScheme;
    final bas = HafizlikSira.cuzBaslangici(c);
    final son = c == 30
        ? HafizlikSira.toplamSayfa
        : HafizlikSira.cuzBaslangici(c + 1) - 1;
    var okunan = 0;
    for (var p = bas; p <= son; p++) {
      if (okunanSayfalar.contains(p)) okunan++;
    }
    final oran = okunan / (son - bas + 1);
    return Semantics(
      label: '$c. cüz, $okunan sayfa okundu',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => KuranOkumaEkrani(baslangicSayfa: bas))),
        child: Ink(
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: okunan > 0 ? cs.primary : cs.outlineVariant),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('$c',
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: cs.onSurface)),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: LinearProgressIndicator(
                    value: oran,
                    minHeight: 4,
                    borderRadius: BorderRadius.circular(2)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
