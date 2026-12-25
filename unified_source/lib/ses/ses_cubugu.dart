import 'dart:async';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../hafizlik/quran_veri.dart';
import '../ortak/bilesenler.dart';
import '../ortak/ikonlar.dart';
import '../ortak/tema.dart';
import 'okuyucu.dart';
import 'hoca_dinleti_paneli.dart';
import 'sayfa_oynatici.dart';

/// Bir sayfanın ayetlerini sesli okutan çubuk.
/// Sayfa değiştiğinde yeni bir örnek oluşturulmalıdır (ValueKey ile).
class SesCubugu extends StatefulWidget {
  final int sayfaNo;
  final Ayet? seciliAyet;
  final int secimKimligi;
  final bool hocaDinletisi;
  final ValueChanged<Ayet?>? onAktifAyet;

  const SesCubugu({super.key, required this.sayfaNo, this.seciliAyet, this.secimKimligi = 0, this.hocaDinletisi = false, this.onAktifAyet});

  @override
  State<SesCubugu> createState() => _SesCubuguState();
}

class _SesCubuguState extends State<SesCubugu> {
  final SayfaOynatici _oynatici = SayfaOynatici();
  Okuyucu _okuyucu = okuyucular.first;
  List<Ayet> _ayetler = [];
  Ayet? _tekAyetModu;
  bool _yuklendi = false;
  String? _hata;
  bool _tekrarAcik = false;
  double _hiz = 1.0;
  bool _hazirMi = false;
  bool _hazirlaniyor = false;
  int _istekKimligi = 0;
  Future<void> _islem = Future<void>.value();
  HocaDinletiSecimi? _hocaSecimi;
  List<Ayet> _calmaListesi = [];
  StreamSubscription<int?>? _ayetAboneligi;

  @override
  void initState() {
    super.initState();
    _hazirla();
    if (widget.hocaDinletisi) {
      _ayetAboneligi = _oynatici.siraIndeksi.listen((i) {
        if (!mounted || !_yuklendi || i == null || i < 0 || i >= _calmaListesi.length) return;
        widget.onAktifAyet?.call(_calmaListesi[i]);
      });
    }
  }

  @override
  void didUpdateWidget(covariant SesCubugu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.seciliAyet != null && oldWidget.secimKimligi != widget.secimKimligi) {
      final kimlik = widget.secimKimligi;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _hazirMi && widget.secimKimligi == kimlik &&
            widget.seciliAyet != null) {
          _tekAyetCal(widget.seciliAyet!);
        }
      });
    }
  }

  @override
  void dispose() {
    _istekKimligi++;
    _ayetAboneligi?.cancel();
    _oynatici.kapat();
    super.dispose();
  }

  Future<void> _hazirla() async {
    final prefs = await SharedPreferences.getInstance();
    final dizin = prefs.getInt('okuyucu_dizin') ?? 0;
    final ayetler = await QuranVeri.sayfa(widget.sayfaNo);
    if (!mounted) return;
    setState(() {
      _okuyucu = okuyucular[dizin.clamp(0, okuyucular.length - 1).toInt()];
      _ayetler = ayetler;
      _hazirMi = true;
    });
    if (widget.seciliAyet != null) {
      await _tekAyetCal(widget.seciliAyet!);
    }
  }

  Future<void> _tekAyetCal(Ayet ayet) => _baslat(ayet);

  Future<void> _tamSayfaCal() => _baslat(null);

  bool _guncel(int kimlik) => mounted && kimlik == _istekKimligi;

  Future<void> _hocaPaneliniAc() async {
    final secim = await showModalBottomSheet<HocaDinletiSecimi>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => HocaDinletiPaneli(
        sayfaAyetleri: _ayetler,
        okuyucu: okuyucular.indexOf(_okuyucu),
        onceki: _hocaSecimi,
      ),
    );
    if (!mounted || secim == null) return;
    _okuyucu = okuyucular[secim.okuyucu];
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    unawaited(prefs.setInt('okuyucu_dizin', secim.okuyucu).then<void>((_) {}));
    await _baslat(null, hoca: secim);
  }

  Future<void> _hocaDurdur() {
    final kimlik = ++_istekKimligi;
    setState(() {
      _yuklendi = false;
      _hazirlaniyor = false;
      _hocaSecimi = null;
      _tekAyetModu = null;
      _calmaListesi = [];
      _hata = null;
    });
    widget.onAktifAyet?.call(null);
    _islem = _islem.then((_) async {
      if (!_guncel(kimlik)) return;
      try { await _oynatici.durdur(); } catch (_) {}
    });
    return _islem;
  }

  Future<void> _baslat(Ayet? ayet, {HocaDinletiSecimi? hoca}) {
    if (!mounted || !_hazirMi || _ayetler.isEmpty) return Future<void>.value();
    final kimlik = ++_istekKimligi;
    setState(() {
      _tekAyetModu = ayet;
      _hocaSecimi = hoca;
      _calmaListesi = hoca != null ? hoca.calmaListesi :
          (ayet == null ? _ayetler : [ayet]);
      _hazirlaniyor = true;
      _yuklendi = false;
      _hata = null;
    });
    _islem = _islem.then((_) async {
      if (!_guncel(kimlik)) return;
      try {
        await _oynatici.durdur();
        if (!_guncel(kimlik)) return;
        await _oynatici.hazirla(_calmaListesi, _okuyucu);
        if (!_guncel(kimlik)) return;
        await _oynatici.hizAyarlama(_hiz);
        if (!_guncel(kimlik)) return;
        await _oynatici.tekrarModu(_hocaSecimi == null && _tekrarAcik);
        if (!_guncel(kimlik)) return;
        setState(() { _yuklendi = true; _hazirlaniyor = false; });
        if (_calmaListesi.isNotEmpty) widget.onAktifAyet?.call(_calmaListesi.first);
        unawaited(_oynatici.oynat().catchError((Object hata) {
          if (_guncel(kimlik)) setState(() {
            _yuklendi = false;
            _hata = 'Ses çalınamadı. Bağlantıyı ve okuyucuyu kontrol edin.';
          });
        }));
      } catch (_) {
        if (_guncel(kimlik)) setState(() {
          _hazirlaniyor = false;
          _yuklendi = false;
          _hata = 'Ses çalınamadı. Bağlantıyı ve okuyucuyu kontrol edin.';
        });
      }
    });
    return _islem;
  }

  Future<void> _calVeyaDevamEt() async {
    if (!mounted || _hazirlaniyor) return;
    setState(() => _hata = null);
    if (!_yuklendi) {
      await _baslat(_tekAyetModu, hoca: _hocaSecimi);
      return;
    }
    final kimlik = _istekKimligi;
    try {
      await _oynatici.oynatDurdur();
    } catch (_) {
      if (_guncel(kimlik)) setState(() {
        _yuklendi = false;
        _hata = 'Ses çalınamadı. Bağlantıyı ve okuyucuyu kontrol edin.';
      });
    }
  }

  Future<void> _okuyucuSec() async {
    final secilen = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (c) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: kBosluk24),
        children: [
          for (var i = 0; i < okuyucular.length; i++)
            ListTile(
              title: Text(okuyucular[i].ad),
              trailing: okuyucular[i] == _okuyucu
                  ? const Icon(AppIkonlari.tamam)
                  : null,
              onTap: () => Navigator.pop(c, i),
            ),
        ],
      ),
    );
    if (secilen == null || !mounted || _hazirlaniyor) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('okuyucu_dizin', secilen);
    if (!mounted) return;
    final kimlik = ++_istekKimligi;
    await _oynatici.durdur();
    if (!_guncel(kimlik)) return;
    setState(() {
      _yuklendi = false;
      _okuyucu = okuyucular[secilen];
      if (_hocaSecimi != null) _hocaSecimi = _hocaSecimi!.okuyucuyla(secilen);
    });
  }

  @override
  Widget build(BuildContext context) {
    final renk = Theme.of(context).colorScheme;
    // Dar ekranda ya da büyük yazıda, kullanılamayan ileri/geri düğmeleri
    // yer kaplamasın; yazıya yer kalsın.
    final dar = MediaQuery.sizeOf(context).width /
            MediaQuery.textScalerOf(context).scale(1) <
        300;
    final atlama = !dar || (_yuklendi && _tekAyetModu == null);
    return Material(
      color: Theme.of(context).cardColor,
      shape: Border(top: BorderSide(color: renk.outlineVariant)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(kBosluk12, kBosluk8, kBosluk12, kBosluk4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_hata != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: kBosluk4),
                  child: Text(_hata!, style: TextStyle(color: renk.error, fontSize: 13)),
                ),
              if (widget.hocaDinletisi && _ayetler.isNotEmpty)
                Row(children: [
                  Expanded(child: TextButton.icon(
                    onPressed: _hazirlaniyor ? null : _tamSayfaCal,
                    icon: const Icon(Icons.playlist_play_rounded),
                    label: const DugmeYazisi('Tüm sayfa'),
                  )),
                  Expanded(child: TextButton.icon(
                    onPressed: _hocaSecimi != null ? _hocaDurdur : _hocaPaneliniAc,
                    icon: Icon(_hocaSecimi != null
                        ? Icons.stop_circle_outlined : Icons.repeat_rounded),
                    label: DugmeYazisi(_hocaSecimi != null ? 'Tekrarı durdur' : 'Hoca Dinletisi'),
                  )),
                ]),
              StreamBuilder<PlayerState>(
                stream: _oynatici.durum,
                builder: (context, durumSnap) {
                  final calisiyor = (durumSnap.data?.playing ?? false) &&
                      durumSnap.data?.processingState != ProcessingState.completed;
                  return StreamBuilder<int?>(
                    stream: _oynatici.siraIndeksi,
                    builder: (context, siraSnap) {
                      final sira = siraSnap.data;
                      final hoca = _hocaSecimi;
                      final konum = (sira ?? 0).clamp(0, _calmaListesi.isEmpty ? 0 : _calmaListesi.length - 1).toInt();
                      final hocaEtiketi = hoca != null && _calmaListesi.isNotEmpty
                          ? '${_calmaListesi[konum].sure}:${_calmaListesi[konum].numara} · Tekrar ${konum % hoca.tekrar + 1}/${hoca.tekrar}'
                          : '';
                      final etiket = _hazirlaniyor ? 'Ses hazırlanıyor…' :
                          hoca != null ? (durumSnap.data?.processingState == ProcessingState.completed
                              ? 'Tekrar tamamlandı' : hocaEtiketi) : _tekAyetModu != null
                          ? 'Yalnızca ${_tekAyetModu!.numara}. ayet'
                          : (sira == null || sira >= _ayetler.length)
                              ? (_yuklendi ? 'Hazır' : 'Sayfayı dinle')
                              : 'Ayet ${_ayetler[sira].numara} çalıyor';
                      return Row(
                        children: [
                          if (atlama) IconButton(
                            tooltip: 'Önceki ayet',
                            onPressed: _yuklendi && _tekAyetModu == null && !_hazirlaniyor ? _oynatici.onceki : null,
                            icon: const Icon(Icons.skip_previous_rounded),
                          ),
                          FilledButton(
                            onPressed: _ayetler.isEmpty || _hazirlaniyor ? null : _calVeyaDevamEt,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              shape: const CircleBorder(),
                              padding: EdgeInsets.zero,
                            ),
                            child: Icon(calisiyor ? Icons.pause_rounded : Icons.play_arrow_rounded),
                          ),
                          if (atlama) IconButton(
                            tooltip: 'Sonraki ayet',
                            onPressed: _yuklendi && _tekAyetModu == null && !_hazirlaniyor ? _oynatici.sonraki : null,
                            icon: const Icon(Icons.skip_next_rounded),
                          ),
                          const SizedBox(width: kBosluk8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(etiket, maxLines: 1, overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w600)),
                                Text(_okuyucu.tamEtiket,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 12, color: renk.onSurfaceVariant)),
                              ],
                            ),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Dinleme ayarları',
                            enabled: !_hazirlaniyor,
                            icon: Icon(Icons.tune_rounded, color: _tekrarAcik ? renk.primary : null),
                            onSelected: (secim) async {
                              if (secim == 'sayfa') {
                                await _tamSayfaCal();
                              } else if (secim == 'tekrar' && _hocaSecimi == null) {
                                final yeni = !_tekrarAcik;
                                await _oynatici.tekrarModu(yeni);
                                if (mounted) setState(() => _tekrarAcik = yeni);
                              } else if (secim.startsWith('hiz:')) {
                                final hiz = double.tryParse(secim.substring(4));
                                if (hiz != null) {
                                  await _oynatici.hizAyarlama(hiz);
                                  if (mounted) setState(() => _hiz = hiz);
                                }
                              }
                            },
                            itemBuilder: (context) => [
                              const PopupMenuItem(value: 'sayfa',
                                child: Text('Sayfanın tamamını dinle')),
                              if (_hocaSecimi == null) PopupMenuItem(value: 'tekrar', child: Text(_tekrarAcik ? '✓ Tekrarı kapat' : 'Dinletiyi tekrarla')),
                              PopupMenuItem(value: 'hiz:0.75', child: Text(_hiz == 0.75 ? '✓ 0,75× yavaş' : '0,75× yavaş')),
                              PopupMenuItem(value: 'hiz:1.0', child: Text(_hiz == 1.0 ? '✓ 1,00× normal' : '1,00× normal')),
                              PopupMenuItem(value: 'hiz:1.25', child: Text(_hiz == 1.25 ? '✓ 1,25×' : '1,25×')),
                              PopupMenuItem(value: 'hiz:1.5', child: Text(_hiz == 1.5 ? '✓ 1,50× hızlı' : '1,50× hızlı')),
                            ],
                          ),
                          IconButton(
                            tooltip: 'Okuyucu seç',
                            onPressed: _hazirlaniyor ? null : _okuyucuSec,
                            icon: const Icon(Icons.record_voice_over_rounded, size: 19),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
