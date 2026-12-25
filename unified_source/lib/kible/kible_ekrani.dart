import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';

import '../konum/konum_servisi.dart';
import '../namaz/vakit_hesap.dart';
import '../ortak/bilesenler.dart';

class KibleEkrani extends StatefulWidget {
  const KibleEkrani({super.key});

  @override
  State<KibleEkrani> createState() => _KibleEkraniState();
}

class _KibleEkraniState extends State<KibleEkrani> {
  bool _yukleniyor = true;
  double? _kible;
  String? _hata;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  bool _hizaliydi = false;

  Future<void> _yukle() async {
    if (!_yukleniyor) {
      setState(() {
        _yukleniyor = true;
        _hata = null;
      });
    }
    final konum = await KonumServisi.al();
    if (!mounted) return;
    setState(() {
      if (konum == null) {
        _hata = 'Kıble için konum gerekli. Konum iznini verin.';
      } else {
        _kible = VakitHesap.kibleAcisi(konum.enlem, konum.boylam);
      }
      _yukleniyor = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kıble')),
      body: _yukleniyor
          ? const Center(child: CircularProgressIndicator())
          : _hata != null
              ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  BosDurum(
                      ikon: Icons.location_off_outlined,
                      baslik: 'Konum gerekiyor',
                      aciklama: _hata),
                  FilledButton(
                      onPressed: _yukle, child: const Text('Konumu kullan')),
                ])
              : _pusula(),
    );
  }

  Widget _pusula() {
    final akis = FlutterCompass.events;
    if (akis == null) {
      return BosDurum(
        ikon: Icons.explore_off_outlined,
        baslik: 'Bu telefonda pusula yok',
        aciklama: 'Kıble, kuzeyden saat yönünde ${_kible!.round()}° açıdadır.',
      );
    }

    return StreamBuilder<CompassEvent>(
      stream: akis,
      builder: (context, snap) {
        // Cihazın kuzeyden saat yönünde sapması (derece).
        final yon = snap.data?.heading;
        final kible = _kible!;
        final fark = yon == null ? null : ((kible - yon + 540) % 360) - 180;
        final hizali = fark != null && fark.abs() < 5;

        if (hizali && !_hizaliydi) HapticFeedback.mediumImpact();
        _hizaliydi = hizali;

        final cs = Theme.of(context).colorScheme;
        final t = Theme.of(context).textTheme;
        // Kadran, cihaz yönünün tersine döner: K her zaman kuzeyi gösterir.
        final kadranAcisi = yon == null ? 0.0 : -yon * math.pi / 180;
        final kibleAcisi = kible * math.pi / 180;

        return LayoutBuilder(builder: (context, k) {
          final cap = math.min(k.maxWidth - 64, math.max(k.maxHeight - 260, 200.0)).clamp(200.0, 340.0);
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: k.maxHeight),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      fark == null
                          ? 'Pusula bekleniyor'
                          : hizali
                              ? 'Kıbleye yöneldiniz'
                              : '${fark.abs().round()}° ${fark > 0 ? 'sağa' : 'sola'} dönün',
                      style: t.headlineSmall
                          ?.copyWith(color: hizali ? cs.primary : null),
                    ),
                    const SizedBox(height: 16),
                    Icon(Icons.arrow_drop_down_rounded,
                        size: 48,
                        color: hizali ? cs.primary : cs.onSurfaceVariant),
                    Semantics(
                      label: 'Kıble pusulası',
                      child: SizedBox.square(
                        dimension: cap.toDouble(),
                        child: Transform.rotate(
                          angle: kadranAcisi,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: hizali
                                      ? cs.primaryContainer
                                      : cs.surface,
                                  border: Border.all(
                                      color: hizali
                                          ? cs.primary
                                          : cs.outlineVariant,
                                      width: 3),
                                ),
                                child: const SizedBox.expand(),
                              ),
                              for (final (yer, ad) in const [
                                (Alignment(0, -.9), 'K'),
                                (Alignment(0, .9), 'G'),
                                (Alignment(-.9, 0), 'B'),
                                (Alignment(.9, 0), 'D'),
                              ])
                                Align(
                                  alignment: yer,
                                  child: Text(ad,
                                      style: t.titleMedium?.copyWith(
                                          color: ad == 'K'
                                              ? cs.error
                                              : cs.onSurfaceVariant)),
                                ),
                              Transform.rotate(
                                angle: kibleAcisi,
                                child: Column(children: [
                                  SizedBox(height: cap * .17),
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                        color: cs.primary,
                                        shape: BoxShape.circle),
                                    child: Icon(Icons.mosque_rounded,
                                        color: cs.onPrimary, size: 24),
                                  ),
                                  Container(
                                      width: 4,
                                      height: cap * .5 - cap * .17 - 44,
                                      color: cs.primary),
                                ]),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text('Kıble açısı ${kible.round()}°', style: t.titleMedium),
                    const SizedBox(height: 8),
                    Text(
                      'Telefonu yere paralel tutun, metal eşyalardan uzak durun. '
                      'Pusula şaşarsa telefonu havada 8 çizerek ayarlayın.',
                      textAlign: TextAlign.center,
                      style: t.bodyMedium
                          ?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
          );
        });
      },
    );
  }
}
