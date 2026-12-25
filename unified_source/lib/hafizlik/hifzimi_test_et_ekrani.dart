import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../bulmaca/sureler.dart';
import '../hafizlik/quran_veri.dart';
import '../ortak/bilesenler.dart';
import 'gelismis_hifz_sinavi_ekrani.dart';

class HifzimiTestEtEkrani extends StatefulWidget {
  const HifzimiTestEtEkrani({super.key});
  @override
  State<HifzimiTestEtEkrani> createState() => _HifzimiTestEtEkraniState();
}

class _Soru { final Ayet once; final Ayet dogru; final List<Ayet> secenekler; const _Soru(this.once,this.dogru,this.secenekler); }

class _HifzimiTestEtEkraniState extends State<HifzimiTestEtEkrani> {
  final _r = Random();
  List<Ayet> _ayetler = [];
  _Soru? _soru;
  int _dogru = 0, _yanlis = 0, _soruNo = 0;
  bool _yukleniyor = true;
  int? _secim;
  bool _cevaplandi = false;
  bool _oturumBitti = false;

  /// Son sorunun cevabı da görülsün diye sonuç ayrıca açılır.
  bool _sonucGoster = false;
  static const int _oturumSoruSayisi = 6;

  @override
  void initState() { super.initState(); _hazirla(); }
  Future<void> _hazirla() async {
    try { _ayetler = await QuranVeri.tumAyetler(); _yeniSoru(); }
    finally { if (mounted) setState(() => _yukleniyor = false); }
  }
  void _yeniSoru() {
    if (_ayetler.isEmpty) return;
    final baslangiclar = <int>[];
    for (var i=0;i<_ayetler.length-1;i++) { if (_ayetler[i].sure == _ayetler[i+1].sure && _ayetler[i+1].numara == _ayetler[i].numara+1) baslangiclar.add(i); }
    if (baslangiclar.isEmpty) return;
    final i = baslangiclar[_r.nextInt(baslangiclar.length)];
    final dogru = _ayetler[i+1];
    final yanlislar = <Ayet>{};
    while (yanlislar.length < 3) { final a = _ayetler[_r.nextInt(_ayetler.length)]; if (a.sure != dogru.sure || a.numara != dogru.numara) yanlislar.add(a); }
    final secenekler = [dogru, ...yanlislar]..shuffle(_r);
    _soru = _Soru(_ayetler[i], dogru, secenekler);
    _secim = null; _cevaplandi = false; _soruNo++;
  }
  void _cevapla(int i) {
    if (_cevaplandi || _oturumBitti) return;
    setState(() {
      _secim=i; _cevaplandi=true;
      if (_soru!.secenekler[i].sure == _soru!.dogru.sure && _soru!.secenekler[i].numara == _soru!.dogru.numara) _dogru++; else _yanlis++;
      if (_soruNo >= _oturumSoruSayisi) _oturumBitti = true;
    });
    if (_oturumBitti) _gecmiseKaydet();
  }
  Future<void> _gecmiseKaydet() async {
    final p = await SharedPreferences.getInstance();
    final gecmis = p.getStringList('hifiz_test_gecmisi') ?? <String>[];
    gecmis.insert(0, '${DateTime.now().toIso8601String()}|$_dogru|$_yanlis');
    if (gecmis.length > 30) gecmis.removeRange(30, gecmis.length);
    await p.setStringList('hifiz_test_gecmisi', gecmis);
  }
  void _yeniDeneme() => setState(() { _dogru=0; _yanlis=0; _soruNo=0; _oturumBitti=false; _sonucGoster=false; _yeniSoru(); });
  bool _ayni(Ayet a, Ayet b) => a.sure == b.sure && a.numara == b.numara;

  String _ad(Ayet a) => '${sureler[a.sure - 1].trAd}, ${a.numara}. ayet';

  @override
  Widget build(BuildContext context) {
    final s = _soru;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hıfzımı Test Et'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const GelismisHifzSinaviEkrani())),
            child: const Text('Diğer sınavlar'),
          ),
        ],
      ),
      body: _yukleniyor
          ? const Center(child: CircularProgressIndicator())
          : s == null
              ? const BosDurum(
                  ikon: Icons.error_outline_rounded,
                  baslik: 'Sorular hazırlanamadı')
              : _oturumBitti && _sonucGoster
                  ? SinavSonucu(
                      dogru: _dogru,
                      toplam: _oturumSoruSayisi,
                      onTekrar: _yeniDeneme)
                  : SinavDuzeni(
                      soruNo: _soruNo,
                      toplam: _oturumSoruSayisi,
                      dogru: _dogru,
                      yanlis: _yanlis,
                      soru: 'Bu ayetten sonra hangisi gelir?',
                      govde: AyetKutusu(s.once.metin, alt: _ad(s.once)),
                      secenekler: [
                        for (var i = 0; i < s.secenekler.length; i++)
                          SecenekKarti(
                            metin: s.secenekler[i].metin,
                            arapca: true,
                            alt: _cevaplandi ? _ad(s.secenekler[i]) : null,
                            durum: !_cevaplandi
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
                          _oturumBitti ? 'Sonucu gör' : 'Sonraki soru',
                      onDevam: !_cevaplandi
                          ? null
                          : () => setState(() => _oturumBitti
                              ? _sonucGoster = true
                              : _yeniSoru()),
                    ),
    );
  }
}
