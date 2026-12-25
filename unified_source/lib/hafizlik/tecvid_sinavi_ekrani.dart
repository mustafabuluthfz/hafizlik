import 'dart:math';
import 'package:flutter/material.dart';
import '../ortak/bilesenler.dart';
import 'tecvid_ekrani.dart';

class TecvidSinaviEkrani extends StatefulWidget {
  const TecvidSinaviEkrani({super.key});
  @override
  State<TecvidSinaviEkrani> createState() => _TecvidSinaviEkraniState();
}

class _TecvidSinaviEkraniState extends State<TecvidSinaviEkrani> {
  final _random = Random();
  late List<TecvidKural> _sorular;
  int _index = 0, _dogru = 0, _yanlis = 0;
  int? _secim;
  bool _bitti = false;
  late List<TecvidKural> _secenekler;

  @override
  void initState() {
    super.initState();
    _soruSec();
    _secenekleriHazirla();
  }

  void _soruSec() => _sorular =
      ([...TecvidEkrani.kurallar]..shuffle(_random)).take(10).toList();

  void _secenekleriHazirla() {
    final dogru = _sorular[_index];
    final digerleri = TecvidEkrani.kurallar.where((k) => k.ad != dogru.ad).toList()..shuffle(_random);
    _secenekler = [dogru, ...digerleri.take(3)]..shuffle(_random);
    _secim = null;
  }

  void _cevapla(int i) {
    if (_secim != null || _bitti) return;
    setState(() {
      _secim = i;
      if (_secenekler[i].ad == _sorular[_index].ad) _dogru++; else _yanlis++;
    });
  }

  void _sonraki() {
    if (_index == _sorular.length - 1) {
      setState(() => _bitti = true);
    } else {
      setState(() { _index++; _secenekleriHazirla(); });
    }
  }

  void _yeniden() => setState(() { _soruSec(); _index = 0; _dogru = 0; _yanlis = 0; _bitti = false; _secenekleriHazirla(); });

  @override
  Widget build(BuildContext context) {
    if (_bitti) {
      return Scaffold(
        appBar: AppBar(title: const Text('Tecvid sınavı')),
        body: SinavSonucu(
            dogru: _dogru, toplam: _sorular.length, onTekrar: _yeniden),
      );
    }
    final soru = _sorular[_index];
    return Scaffold(
      appBar: AppBar(title: const Text('Tecvid sınavı')),
      body: SinavDuzeni(
        key: ValueKey(_index),
        soruNo: _index + 1,
        toplam: _sorular.length,
        dogru: _dogru,
        yanlis: _yanlis,
        soru: 'Bu hangi kural?',
        govde: Column(children: [
          AyetKutusu(soru.ornek, boyut: 32),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: Text(soru.tanim,
                style: Theme.of(context).textTheme.bodyLarge),
          ),
        ]),
        secenekler: [
          for (var i = 0; i < _secenekler.length; i++)
            SecenekKarti(
              metin: _secenekler[i].ad,
              durum: _secim == null
                  ? SecenekDurumu.acik
                  : _secenekler[i].ad == soru.ad
                      ? SecenekDurumu.dogru
                      : _secim == i
                          ? SecenekDurumu.yanlis
                          : SecenekDurumu.diger,
              onTap: () => _cevapla(i),
            ),
        ],
        sonuc: _secim == null ? null : soru.ipucu,
        devamYazisi:
            _index == _sorular.length - 1 ? 'Sonucu gör' : 'Sonraki soru',
        onDevam: _secim == null ? null : _sonraki,
      ),
    );
  }
}
