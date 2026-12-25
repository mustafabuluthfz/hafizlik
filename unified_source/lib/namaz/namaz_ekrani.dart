import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../bildirim/bildirim_servisi.dart';
import '../konum/konum_servisi.dart';
import '../ortak/bilesenler.dart';
import '../ortak/ikonlar.dart';
import '../ortak/tema.dart';
import 'vakit_ayarlari.dart';
import 'vakit_hesap.dart';
import 'vakit_widget_veri.dart';

class NamazEkrani extends StatefulWidget {
  const NamazEkrani({super.key});

  @override
  State<NamazEkrani> createState() => _NamazEkraniState();
}

class _NamazEkraniState extends State<NamazEkrani>
    with WidgetsBindingObserver {
  bool _yukleniyor = true;
  String? _hata;
  KonumBilgisi? _konum;
  Map<String, DateTime> _vakitler = {};
  Map<String, int> _duzeltmeler = {};
  DateTime? _hesaplananGun;

  bool _namazBildirim = false;
  bool _hatirlatmaAcik = false;
  TimeOfDay _hatirlatmaSaati = const TimeOfDay(hour: 20, minute: 0);
  Timer? _sayac;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _baslat();
    _sayac = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      final bugun = DateTime.now();
      final hesap = _hesaplananGun;
      if (hesap != null &&
          (hesap.day != bugun.day || hesap.month != bugun.month || hesap.year != bugun.year)) {
        _guncelle();
      } else {
        setState(() {}); // Sıradaki vakit için geri sayım.
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _konum != null) _guncelle();
  }

  @override
  void dispose() {
    _sayac?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _baslat() async {
    final prefs = await SharedPreferences.getInstance();
    final duzeltmeler = await VakitAyarlari.yukle();
    if (!mounted) return;
    setState(() {
      _duzeltmeler = duzeltmeler;
      _namazBildirim = prefs.getBool('bildirim_namaz') ?? false;
      _hatirlatmaAcik = prefs.getBool('bildirim_hatirlatma') ?? false;
      _hatirlatmaSaati = TimeOfDay(
        hour: (prefs.getInt('hatirlatma_saat') ?? 20).clamp(0, 23).toInt(),
        minute: (prefs.getInt('hatirlatma_dakika') ?? 0).clamp(0, 59).toInt(),
      );
    });
    await _konumAl();
  }

  double get _saatDilimi => DateTime.now().timeZoneOffset.inMinutes / 60.0;

  Map<String, DateTime> _hesapla(DateTime gun) {
    final konum = _konum;
    if (konum == null) return {};
    return VakitAyarlari.uygula(
      VakitHesap.gunVakitleri(gun, konum.enlem, konum.boylam, _saatDilimi),
      _duzeltmeler,
    );
  }

  Future<void> _konumAl() async {
    if (!mounted) return;
    setState(() { _yukleniyor = true; _hata = null; });
    final konum = await KonumServisi.al();
    if (!mounted) return;
    if (konum == null) {
      setState(() {
        _hata = 'Konum alınamadı. Konum iznini kontrol edip tekrar deneyin.';
        _yukleniyor = false;
      });
      return;
    }
    _konum = konum;
    await _guncelle();
  }

  Future<void> _guncelle() async {
    if (!mounted || _konum == null) return;
    final simdi = DateTime.now();
    final vakitler = _hesapla(simdi);
    _hesaplananGun = DateTime(simdi.year, simdi.month, simdi.day);
    if (mounted) {
      setState(() {
        _vakitler = vakitler;
        _hata = vakitler.isEmpty ? 'Bu konumda vakitler hesaplanamadı.' : null;
        _yukleniyor = false;
      });
    }
    if (vakitler.isEmpty) return;
    final konum = _konum!;
    await vakitWidgetVerisiYaz(vakitler,
      enlem: konum.enlem, boylam: konum.boylam,
      saatDilimi: _saatDilimi, duzeltmeler: _duzeltmeler);
    await _planla();
  }

  Future<void> _planla() async {
    final liste = <MapEntry<String, DateTime>>[];
    if (_konum != null && _namazBildirim) {
      final bugun = DateTime.now();
      for (var gun = 0; gun < BildirimServisi.planGunu; gun++) {
        final tarih = DateTime(bugun.year, bugun.month, bugun.day + gun);
        liste.addAll(_hesapla(tarih).entries);
      }
    }
    await BildirimServisi.planla(
      namazVakitleri: liste,
      hatirlatma: _hatirlatmaAcik ? _hatirlatmaSaati : null,
    );
  }

  Future<void> _namazBildirimDegistir(bool acik) async {
    if (acik) await BildirimServisi.izinIste();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('bildirim_namaz', acik);
    if (!mounted) return;
    setState(() => _namazBildirim = acik);
    await _planla();
  }

  Future<void> _hatirlatmaDegistir(bool acik) async {
    if (acik) await BildirimServisi.izinIste();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('bildirim_hatirlatma', acik);
    if (!mounted) return;
    setState(() => _hatirlatmaAcik = acik);
    await _planla();
  }

  Future<void> _saatSec() async {
    final secim = await showTimePicker(
        context: context, initialTime: _hatirlatmaSaati);
    if (secim == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('hatirlatma_saat', secim.hour);
    await prefs.setInt('hatirlatma_dakika', secim.minute);
    if (!mounted) return;
    setState(() => _hatirlatmaSaati = secim);
    await _planla();
  }

  Future<void> _dakikaDuzelt() async {
    final secimler = Map<String, int>.from(_duzeltmeler);
    final yeni = await showModalBottomSheet<Map<String, int>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, guncelle) => SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 4, 20,
                MediaQuery.of(sheetContext).viewInsets.bottom + 20),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight:
                  MediaQuery.of(sheetContext).size.height * 0.76),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('Vakitleri ayarla', style: Theme.of(sheetContext).textTheme.titleLarge),
                const SizedBox(height: 8),
                const Text('Düzeltmeler yalnızca bu cihazda saklanır. Resmî takvimle '
                    'karşılaştırarak her vakti ±30 dakika ayarlayabilirsiniz.'),
                const SizedBox(height: 12),
                Flexible(child: ListView(shrinkWrap: true, children: [
                  for (final ad in VakitAyarlari.vakitAdlari)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(ad),
                      subtitle: Text((secimler[ad] ?? 0) == 0 ? 'Düzeltme yok' :
                        '${(secimler[ad] ?? 0) > 0 ? '+' : ''}${secimler[ad]} dakika'),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          tooltip: '$ad vaktini 1 dakika erkene al',
                          onPressed: (secimler[ad] ?? 0) <= -30 ? null :
                              () => guncelle(() => secimler[ad] = (secimler[ad] ?? 0) - 1),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        SizedBox(width: 34, child: Text('${secimler[ad] ?? 0}',
                            textAlign: TextAlign.center)),
                        IconButton(
                          tooltip: '$ad vaktini 1 dakika ileri al',
                          onPressed: (secimler[ad] ?? 0) >= 30 ? null :
                              () => guncelle(() => secimler[ad] = (secimler[ad] ?? 0) + 1),
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ]),
                    ),
                ])),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: OutlinedButton(
                    onPressed: () => guncelle(() {
                      for (final ad in VakitAyarlari.vakitAdlari) secimler[ad] = 0;
                    }),
                    child: const Text('Sıfırla'),
                  )),
                  const SizedBox(width: 12),
                  Expanded(child: FilledButton(
                    onPressed: () => Navigator.pop(sheetContext, secimler),
                    child: const Text('Kaydet'),
                  )),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
    if (yeni == null) return;
    await VakitAyarlari.kaydet(yeni);
    if (!mounted) return;
    setState(() => _duzeltmeler = yeni);
    await _guncelle();
  }

  String _saat(DateTime tarih) =>
      '${tarih.hour.toString().padLeft(2, '0')}:${tarih.minute.toString().padLeft(2, '0')}';

  (String, DateTime)? _sonraki() {
    final simdi = DateTime.now();
    for (final e in _vakitler.entries) {
      if (e.value.isAfter(simdi)) return (e.key, e.value);
    }
    final yarin = _hesapla(DateTime(simdi.year, simdi.month, simdi.day + 1));
    if (yarin.isEmpty) return null;
    final ilk = yarin.entries.first;
    return (ilk.key, ilk.value);
  }

  String _kalanYazi(Duration fark) {
    final toplam = fark.inMinutes < 0 ? 0 : fark.inMinutes;
    final saat = toplam ~/ 60, dakika = toplam % 60;
    if (saat == 0) return '$dakika dakika';
    return dakika == 0 ? '$saat saat' : '$saat saat $dakika dk';
  }

  IconData _vakitIkonu(String ad) {
    switch (ad) {
      case 'İmsak': return Icons.dark_mode_outlined;
      case 'Güneş': return Icons.wb_twilight_rounded;
      case 'Öğle': return Icons.wb_sunny_outlined;
      case 'İkindi': return Icons.wb_cloudy_outlined;
      case 'Akşam': return Icons.nights_stay_outlined;
      default: return Icons.bedtime_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Namaz Vakitleri'), actions: [
        IconButton(
          tooltip: 'Konumu ve vakitleri yenile',
          icon: const Icon(AppIkonlari.konum), onPressed: _konumAl,
        ),
      ]),
      body: _yukleniyor
          ? const Center(child: CircularProgressIndicator())
          : _hata != null
              ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  BosDurum(
                      ikon: Icons.location_off_outlined,
                      baslik: 'Konum gerekiyor',
                      aciklama: _hata),
                  FilledButton(
                      onPressed: _konumAl, child: const Text('Konumu kullan')),
                ])
              : RefreshIndicator(onRefresh: _konumAl, child: _icerik()),
    );
  }

  Widget _icerik() {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final simdi = DateTime.now();
    final sonraki = _sonraki();
    final kalan = sonraki == null
        ? null
        : sonraki.$2.difference(simdi) + const Duration(seconds: 59);
    final duzeltilen = _duzeltmeler.values.any((d) => d != 0);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF075B50), Color(0xFF12806F)],
            ),
            borderRadius: BorderRadius.circular(kYaricap20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(sonraki == null ? '' : '${sonraki.$1} vaktine kalan',
                  style: const TextStyle(color: kAltinAcik, fontSize: 15)),
              const SizedBox(height: 4),
              Text(kalan == null ? '—' : _kalanYazi(kalan),
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(sonraki == null ? '' : 'Saat ${_saat(sonraki.$2)}',
                  style: const TextStyle(color: Colors.white, fontSize: 15)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            for (final e in _vakitler.entries)
              Builder(builder: (context) {
                final aktif =
                    sonraki?.$1 == e.key && sonraki!.$2.day == simdi.day;
                final gecti = e.value.isBefore(simdi);
                final renk = aktif
                    ? cs.onPrimaryContainer
                    : gecti
                        ? cs.onSurfaceVariant
                        : cs.onSurface;
                return Container(
                  color: aktif ? cs.primaryContainer : null,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20, vertical: 15),
                  child: Row(children: [
                    Icon(_vakitIkonu(e.key), color: renk, size: 22),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(e.key,
                          style: TextStyle(
                              fontSize: 17,
                              color: renk,
                              fontWeight:
                                  aktif ? FontWeight.w800 : FontWeight.w500)),
                    ),
                    Text(_saat(e.value),
                        style: TextStyle(
                            fontSize: 19,
                            color: renk,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            fontWeight:
                                aktif ? FontWeight.w800 : FontWeight.w600)),
                  ]),
                );
              }),
          ]),
        ),
        const SizedBox(height: 24),
        Text('Hatırlatmalar', style: t.titleMedium),
        const SizedBox(height: 8),
        ListeKarti(children: [
          SwitchListTile(
            title: const Text('Namaz vakitleri'),
            subtitle: const Text('Her vakit girince bildirim gelir'),
            value: _namazBildirim,
            onChanged: _namazBildirimDegistir,
          ),
          SwitchListTile(
            title: const Text('Günlük ezber'),
            subtitle: const Text('Bugünkü sayfayı hatırlatır'),
            value: _hatirlatmaAcik,
            onChanged: _hatirlatmaDegistir,
          ),
          if (_hatirlatmaAcik)
            ListTile(
              title: const Text('Ezber hatırlatma saati'),
              trailing: Text(_hatirlatmaSaati.format(context),
                  style: t.titleMedium?.copyWith(color: cs.primary)),
              onTap: _saatSec,
            ),
        ]),
        const SizedBox(height: 24),
        ListeKarti(children: [
          ListTile(
            leading: const SimgeRozeti(Icons.tune_rounded),
            title: const Text('Vakitleri ayarla'),
            subtitle: Text(duzeltilen
                ? 'Dakika düzeltmesi uygulanıyor'
                : 'Bulunduğunuz yerin takvimine göre düzeltin'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: _dakikaDuzelt,
          ),
          const ListTile(
            leading: SimgeRozeti(Icons.widgets_outlined),
            title: Text('Ana ekran bileşeni'),
            subtitle: Text('Telefonun ana ekranında boş yere uzun basıp '
                'Mushaf Yoldaşım’ı seçin'),
          ),
        ]),
        const DipNot('Vakitler konumunuza göre telefonda hesaplanır ve resmî '
            'Diyanet takviminden birkaç dakika farklı olabilir. Karşılaştırıp '
            'gerekirse düzeltin.'),
      ],
    );
  }
}
