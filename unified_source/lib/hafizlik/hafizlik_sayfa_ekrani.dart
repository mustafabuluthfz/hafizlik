import 'package:flutter/material.dart';

import '../ortak/ilerleme_depo.dart';
import '../ses/ses_cubugu.dart';
import '../ortak/bilesenler.dart';
import '../ortak/mushaf.dart';
import '../ders/fonem_ders_ekrani.dart';
import '../bulmaca/sureler.dart';
import '../ortak/tema.dart';
import 'bugunku_sayfa.dart';
import 'hafizlik_sira.dart';
import 'quran_veri.dart';
import '../ortak/ikonlar.dart';

class HafizlikSayfaEkrani extends StatefulWidget {
  const HafizlikSayfaEkrani({super.key});

  @override
  State<HafizlikSayfaEkrani> createState() => _HafizlikSayfaEkraniState();
}

class _HafizlikSayfaEkraniState extends State<HafizlikSayfaEkrani> {
  bool _yukleniyor = true;
  String? _hata;
  int? _sayfa;
  List<Ayet> _ayetler = [];
  bool _okundu = false;
  bool _harekesizMod = false;
  int _gizliSeviye = 0;
  int _seri = 0;
  Ayet? _seciliAyet;
  int _secimKimligi = 0;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    setState(() {
      _yukleniyor = true;
      _hata = null;
    });

    try {
      final sayfa = await bugunkuSayfaNo();
      final ayetler = await QuranVeri.sayfa(sayfa);
      final gunler = await IlerlemeDepo.gunler();
      final bugun = DateTime.now();

      if (!mounted) return;
      setState(() {
        if (_sayfa != sayfa) _seciliAyet = null;
        _sayfa = sayfa;
        _ayetler = ayetler;
        _okundu = gunler.contains(IlerlemeDepo.gunAnahtari(bugun));
        _seri = IlerlemeDepo.seri(gunler, bugun);
        _yukleniyor = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _hata = 'Sayfa yüklenemedi. Uygulamayı yeniden başlatıp tekrar deneyin.';
        _yukleniyor = false;
      });
    }
  }

  Future<void> _okunduDegistir() async {
    final yeni = !_okundu;
    await IlerlemeDepo.gunuIsaretle(DateTime.now(), yeni);
    await _yukle();
    if (!mounted) return;
    if (yeni) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Maşallah! Seriniz: $_seri gün'),
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final hazir = !_yukleniyor && _hata == null;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: !hazir || _ayetler.isEmpty
            ? const Text('Hafızlık Yap')
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Bugün $_sayfa. sayfa', style: t.titleMedium),
                  Text(
                      '${sureler[_ayetler.first.sure - 1].trAd} · ${HafizlikSira.cuzOf(_sayfa!)}. cüz',
                      style:
                          t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                ],
              ),
        actions: [
          if (hazir)
            IconButton(
              tooltip: _okundu ? 'Okundu işaretini kaldır' : 'Okudum',
              icon: Icon(
                  _okundu ? AppIkonlari.tamam : Icons.check_circle_outline_rounded),
              onPressed: _okunduDegistir,
            ),
        ],
      ),
      body: _govde(),
      bottomNavigationBar: !hazir
          ? null
          : Column(mainAxisSize: MainAxisSize.min, children: [
              SesCubugu(
                  key: ValueKey('ses-$_sayfa'),
                  sayfaNo: _sayfa!,
                  seciliAyet: _seciliAyet,
                  secimKimligi: _secimKimligi,
                  hocaDinletisi: true,
                  onAktifAyet: (ayet) {
                    if (!mounted || _seciliAyet == ayet) return;
                    setState(() => _seciliAyet = ayet);
                  }),
              Material(
                color: cs.surface,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Row(children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _okunduDegistir,
                          child: DugmeYazisi(_okundu ? 'Okundu · $_seri gün' : 'Okudum'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () async {
                            await Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => const FonemDersEkrani()));
                            if (mounted) _yukle();
                          },
                          icon: const Icon(Icons.mic_rounded),
                          label: const DugmeYazisi('Ders dinlet'),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ]),
    );
  }

  Widget _govde() {
    if (_yukleniyor) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_hata != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_hata!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(onPressed: _yukle, child: const Text('Tekrar dene')),
            ],
          ),
        ),
      );
    }

    final sayfa = _sayfa!;
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(children: [
            FilterChip(
              label: const Text('Harekesiz'),
              selected: _harekesizMod,
              onSelected: (v) => setState(() => _harekesizMod = v),
            ),
            for (final (v, ad) in const [
              (1, 'Az gizle'),
              (2, 'Yarısını gizle'),
              (4, 'Tamamını gizle'),
            ])
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: FilterChip(
                  label: Text(ad),
                  selected: _gizliSeviye == v,
                  onSelected: (s) => setState(() => _gizliSeviye = s ? v : 0),
                ),
              ),
          ]),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, kisit) => InteractiveViewer(
              constrained: false,
              minScale: 1,
              maxScale: 4,
              child: SizedBox(
                width: kisit.maxWidth,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                  child: MushafSayfaGorunumu(
                  key: ValueKey('$_gizliSeviye-$_harekesizMod-$sayfa'),
                  ayetler: _ayetler,
                  harekesizMod: _harekesizMod,
                  gizliSeviye: _gizliSeviye,
                  vurgulananAyet: _seciliAyet,
                  onAyetSecildi: (ayet) => setState(() {
                    _seciliAyet = ayet;
                    _secimKimligi++;
                  }),
                ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
