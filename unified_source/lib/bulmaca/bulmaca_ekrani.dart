import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ortak/bilesenler.dart';
import '../ortak/ilerleme_depo.dart';
import 'soru_uretici.dart';

/// Ekranda gösterilen seçenekler. "Karışık" her soruda rastgele zorluk seçer.
enum ZorlukSecimi { karisik, kolay, orta, zor }

class BulmacaEkrani extends StatefulWidget {
  const BulmacaEkrani({super.key});

  @override
  State<BulmacaEkrani> createState() => _BulmacaEkraniState();
}

class _BulmacaEkraniState extends State<BulmacaEkrani> {
  final _rnd = Random();
  ZorlukSecimi _secim = ZorlukSecimi.karisik;
  Soru? _soru;
  int? _secilen;
  int _dogru = 0;
  int _seri = 0;
  int _toplam = 0;
  String? _hata;
  BulmacaDurum? _durum;

  @override
  void initState() {
    super.initState();
    _yeniSoru();
  }

  Zorluk? _zorlukNe(ZorlukSecimi s) {
    switch (s) {
      case ZorlukSecimi.karisik:
        return null;
      case ZorlukSecimi.kolay:
        return Zorluk.kolay;
      case ZorlukSecimi.orta:
        return Zorluk.orta;
      case ZorlukSecimi.zor:
        return Zorluk.zor;
    }
  }

  Future<void> _yeniSoru() async {
    setState(() {
      _soru = null;
      _secilen = null;
      _hata = null;
    });
    try {
      final durum = await SoruUretici.durum();
      final soru = await SoruUretici.rastgele(_rnd, zorluk: _zorlukNe(_secim));
      if (!mounted) return;
      setState(() {
        _durum = durum;
        _soru = soru;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _hata = 'Soru hazırlanamadı. Tekrar deneyin.');
    }
  }

  void _sec(int i) {
    if (_secilen != null || _soru == null) return;
    setState(() {
      _secilen = i;
      _toplam++;
      if (i == _soru!.dogru) {
        _dogru++;
        _seri++;
        HapticFeedback.lightImpact();
      } else {
        _seri = 0;
        HapticFeedback.mediumImpact();
      }
      IlerlemeDepo.bulmacaCevap(dogru: i == _soru!.dogru, seri: _seri);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bulmaca')),
      body: _govde(),
    );
  }

  Widget _govde() {
    if (_hata != null) {
      return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        BosDurum(ikon: Icons.error_outline_rounded, baslik: _hata!),
        FilledButton(onPressed: _yeniSoru, child: const Text('Tekrar dene')),
      ]);
    }
    final soru = _soru;
    final cevaplandi = _secilen != null;
    final ayet = soru == null
        ? null
        : (cevaplandi ? soru.cevapMetni : soru.ayetMetni) ?? soru.ayetMetni;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: SizedBox(
          width: double.infinity,
          child: SegmentedButton<ZorlukSecimi>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: ZorlukSecimi.karisik, label: Text('Karışık')),
              ButtonSegment(value: ZorlukSecimi.kolay, label: Text('Kolay')),
              ButtonSegment(value: ZorlukSecimi.orta, label: Text('Orta')),
              ButtonSegment(value: ZorlukSecimi.zor, label: Text('Zor')),
            ],
            selected: {_secim},
            onSelectionChanged: (s) {
              setState(() => _secim = s.first);
              _yeniSoru();
            },
          ),
        ),
      ),
      Expanded(
        child: soru == null
            ? const Center(child: CircularProgressIndicator())
            : SinavDuzeni(
                soruNo: _toplam + (cevaplandi ? 0 : 1),
                toplam: 0,
                dogru: _dogru,
                yanlis: _toplam - _dogru,
                soru: soru.soru,
                govde: ayet == null ? null : AyetKutusu(ayet),
                secenekler: [
                  for (var i = 0; i < soru.secenekler.length; i++)
                    SecenekKarti(
                      metin: soru.secenekler[i],
                      arapca: soru.secenekRtl,
                      durum: !cevaplandi
                          ? SecenekDurumu.acik
                          : i == soru.dogru
                              ? SecenekDurumu.dogru
                              : i == _secilen
                                  ? SecenekDurumu.yanlis
                                  : SecenekDurumu.diger,
                      onTap: () => _sec(i),
                    ),
                  if (!cevaplandi && _toplam == 0 && _durum != null)
                    DipNot(_ilerlemeNotu(_durum!)),
                ],
                sonuc: !cevaplandi
                    ? null
                    : '${soru.aciklama}${_seri >= 3 ? '\nArt arda $_seri doğru!' : ''}',
                onDevam: cevaplandi ? _yeniSoru : null,
              ),
      ),
    ]);
  }

  /// Okunan sayfalara göre açık soru türlerini anlatan kısa not.
  String _ilerlemeNotu(BulmacaDurum d) => d.sayfaCuzSureAcik
      ? 'Sorular okuduğunuz ${d.sayfaSayisi} sayfadan geliyor.'
      : d.ayetNoAcik
          ? 'Sorular okuduğunuz sayfalardan geliyor. Sayfa, cüz ve sure soruları 14. günde açılır.'
          : 'Sorular okuduğunuz sayfalardan geliyor. Ayet numarası soruları 7., sayfa, cüz ve sure soruları 14. günde açılır.';
}
