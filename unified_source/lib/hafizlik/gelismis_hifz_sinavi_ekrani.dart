import 'dart:math';
import 'package:flutter/material.dart';
import '../ortak/bilesenler.dart';
import '../bulmaca/sureler.dart';
import 'quran_veri.dart';

enum HifzSoruTuru { sayfaBasi, sayfaOrtasi, sayfaSonu, rastgele }

class GelismisHifzSinaviEkrani extends StatefulWidget {
  const GelismisHifzSinaviEkrani({super.key});
  @override
  State<GelismisHifzSinaviEkrani> createState() => _GelismisHifzSinaviEkraniState();
}

class _GelismisHifzSinaviEkraniState extends State<GelismisHifzSinaviEkrani> {
  final _r = Random();
  List<Ayet> _tum = [];
  List<_HifzSoru> _sorular = [];
  int _index = 0, _dogru = 0, _yanlis = 0;
  int? _secim;
  bool _yukleniyor = true, _bitti = false;
  HifzSoruTuru _tur = HifzSoruTuru.rastgele;
  static const _soruSayisi = 10;

  @override
  void initState() { super.initState(); _hazirla(); }

  Future<void> _hazirla() async {
    _tum = await QuranVeri.tumAyetler();
    _tum.sort((a, b) => a.sure != b.sure ? a.sure.compareTo(b.sure) : a.numara.compareTo(b.numara));
    if (mounted) setState(() => _yukleniyor = false);
  }

  String get _turAdi => switch (_tur) {
    HifzSoruTuru.sayfaBasi => 'Sayfa başı',
    HifzSoruTuru.sayfaOrtasi => 'Sayfa ortası',
    HifzSoruTuru.sayfaSonu => 'Sayfa sonu',
    HifzSoruTuru.rastgele => 'Rastgele ayet',
  };

  void _sinavBaslat(HifzSoruTuru tur) {
    _tur = tur;
    final adaylar = <int>[];
    for (var i = 0; i < _tum.length - 1; i++) {
      if ((_tum[i].sure == _tum[i + 1].sure && _tum[i + 1].numara == _tum[i].numara + 1) || _tum[i + 1].sure == _tum[i].sure + 1 && _tum[i + 1].numara == 1) adaylar.add(i);
    }
    final sayfalar = <int, List<Ayet>>{};
    for (final a in _tum) {
      (sayfalar[a.sayfa] ??= []).add(a);
    }
    final filtre = adaylar.where((i) {
      final sayfaAyetleri = sayfalar[_tum[i].sayfa]!;
      return switch (tur) {
        HifzSoruTuru.sayfaBasi => _tum[i].numara == sayfaAyetleri.first.numara && _tum[i].sure == sayfaAyetleri.first.sure,
        HifzSoruTuru.sayfaOrtasi => _tum[i].sure == sayfaAyetleri[sayfaAyetleri.length ~/ 2].sure && _tum[i].numara == sayfaAyetleri[sayfaAyetleri.length ~/ 2].numara,
        HifzSoruTuru.sayfaSonu => _tum[i].sure == sayfaAyetleri.last.sure && _tum[i].numara == sayfaAyetleri.last.numara,
        HifzSoruTuru.rastgele => true,
      };
    }).toList();
    final havuz = filtre.isNotEmpty ? filtre : adaylar;
    havuz.shuffle(_r);
    final secilen = havuz.take(_soruSayisi).toList();
    // Az sayıda uygun sayfa bulunan modlarda tekrar etmeden mümkün olan soru sayısı kullanılır.
    _sorular = secilen.map((i) {
      final dogru = _tum[i + 1];
      final yanlis = <Ayet>{};
      while (yanlis.length < 3) {
        final a = _tum[_r.nextInt(_tum.length)];
        if (a.sure != dogru.sure || a.numara != dogru.numara) yanlis.add(a);
      }
      final secenek = [dogru, ...yanlis]..shuffle(_r);
      return _HifzSoru(_tum[i], dogru, secenek);
    }).toList();
    setState(() { _index = 0; _dogru = 0; _yanlis = 0; _secim = null; _bitti = false; });
  }

  void _cevapla(int i) {
    if (_secim != null) return;
    setState(() { _secim = i; final a = _sorular[_index].secenekler[i]; if (a.sure == _sorular[_index].dogru.sure && a.numara == _sorular[_index].dogru.numara) _dogru++; else _yanlis++; });
  }

  void _sonraki() {
    if (_index == _sorular.length - 1) setState(() => _bitti = true);
    else setState(() { _index++; _secim = null; });
  }

  bool _ayni(Ayet a, Ayet b) => a.sure == b.sure && a.numara == b.numara;

  String _ad(Ayet a) => '${sureler[a.sure - 1].trAd}, ${a.numara}. ayet';

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            title: Text(_sorular.isEmpty ? 'Hıfz sınavları' : _turAdi)),
        body: _yukleniyor
            ? const Center(child: CircularProgressIndicator())
            : _sorular.isEmpty
                ? _secimEkrani()
                : _bitti
                    ? SinavSonucu(
                        dogru: _dogru,
                        toplam: _sorular.length,
                        onTekrar: () => _sinavBaslat(_tur),
                        digerYazisi: 'Başka sınav seç',
                        onDiger: () => setState(() {
                          _sorular = [];
                          _bitti = false;
                        }),
                      )
                    : _soruEkrani(),
      );

  Widget _soruEkrani() {
    final s = _sorular[_index];
    return SinavDuzeni(
      key: ValueKey(_index),
      soruNo: _index + 1,
      toplam: _sorular.length,
      dogru: _dogru,
      yanlis: _yanlis,
      soru: 'Bu ayetten sonra hangisi gelir?',
      govde: AyetKutusu(s.once.metin,
          alt: '${_ad(s.once)} · Sayfa ${s.once.sayfa}'),
      secenekler: [
        for (var i = 0; i < s.secenekler.length; i++)
          SecenekKarti(
            metin: s.secenekler[i].metin,
            arapca: true,
            alt: _secim == null ? null : _ad(s.secenekler[i]),
            durum: _secim == null
                ? SecenekDurumu.acik
                : _ayni(s.secenekler[i], s.dogru)
                    ? SecenekDurumu.dogru
                    : _secim == i
                        ? SecenekDurumu.yanlis
                        : SecenekDurumu.diger,
            onTap: () => _cevapla(i),
          ),
      ],
      devamYazisi:
          _index == _sorular.length - 1 ? 'Sonucu gör' : 'Sonraki soru',
      onDevam: _secim == null ? null : _sonraki,
    );
  }

  Widget _secimEkrani() => ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Text('Sorular nereden gelsin?',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          ListeKarti(children: [
            for (final (tur, ikon, ad, aciklama) in const [
              (HifzSoruTuru.sayfaBasi, Icons.vertical_align_top_rounded,
                  'Sayfa başları', 'Her sayfanın ilk ayetinden devam'),
              (HifzSoruTuru.sayfaOrtasi, Icons.vertical_align_center_rounded,
                  'Sayfa ortaları', 'Sayfanın ortasındaki ayetten devam'),
              (HifzSoruTuru.sayfaSonu, Icons.vertical_align_bottom_rounded,
                  'Sayfa sonları', 'Sonraki sayfaya geçiş'),
              (HifzSoruTuru.rastgele, Icons.shuffle_rounded, 'Karışık',
                  'Kur’an’ın her yerinden'),
            ])
              ListTile(
                leading: SimgeRozeti(ikon),
                title: Text(ad,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(aciklama),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _sinavBaslat(tur),
              ),
          ]),
          const DipNot('Her sınav 10 sorudur.'),
        ],
      );
}

class _HifzSoru {
  final Ayet once;
  final Ayet dogru;
  final List<Ayet> secenekler;
  const _HifzSoru(this.once, this.dogru, this.secenekler);
}
