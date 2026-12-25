import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../ai/ai_hoca_ekrani.dart';

import '../hafizlik/bugunku_sayfa.dart';
import '../hafizlik/quran_veri.dart';
import '../ortak/bilesenler.dart';
import '../ortak/ekran_acik.dart';
import '../ortak/mushaf.dart';
import '../ortak/tema.dart';
import 'karsilastirma.dart';
import 'yerel_kuran_tanima.dart';

/// Ders dinletme: Mikrofon sesini uygulamaya gömülü Kur'an ASR modeliyle
/// çevrimdışı tanır ve Mushaf kelimeleriyle karşılaştırır.
/// Harf sonuçları öğretim amaçlıdır, mahreç/tecvid değerlendirmesi değildir.
class DersEkrani extends StatefulWidget {
  const DersEkrani({super.key});

  @override
  State<DersEkrani> createState() => _DersEkraniState();
}

class _DersEkraniState extends State<DersEkrani> {
  late final YerelKuranTanima _tanima = YerelKuranTanima(
    onText: _sonucGeldi,
    onError: _tanimaHatasi,
  );
  bool _yukleniyor = true;
  bool _sesHazir = false;
  bool _analizSuruyor = false;
  String? _hata;
  int? _sayfa;
  List<String> _kelimeler = [];
  bool _dinliyor = false;
  String _kesin = ''; // tanınıp kesinleşmiş metin
  String _anlik = ''; // henüz kesinleşmemiş (anlık) metin
  List<KelimeDurumu>? _sonuc;
  int _harekeHatalari = 0;
  int _tecvidHatalari = 0;
  final Set<int> _harekeNotlu = <int>{};

  /// Yazılı hareke işaretleri görüntülenir; otomatik telaffuz analizi değildir.
  void _kelimeAciklamaGoster(KelimeDurumu d, int kelimeIndeksi) {
    final isaretler = harekeIsaretleri(d.metin);
    final notlu = _harekeNotlu.contains(kelimeIndeksi);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Text(d.metin, textDirection: TextDirection.rtl,
                style: const TextStyle(fontFamily: kMushafFontu, fontSize: 37))),
              const SizedBox(height: 12),
              Text(kelimeAciklamasi(d), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 14),
              const Text('Mushaf’taki hareke işaretleri',
                style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 7),
              if (isaretler.isEmpty)
                const Text('Bu kelimede temel hareke işareti görünmüyor.')
              else
                Wrap(spacing: 7, runSpacing: 5,
                  children: [for (final ad in isaretler)
                    Chip(label: Text(ad, style: const TextStyle(fontSize: 12)))]),
              const SizedBox(height: 10),
              Text(tecvidNotu(d.metin),
                style: TextStyle(fontSize: 12, color: Theme.of(ctx).colorScheme.onSurfaceVariant)),
              const SizedBox(height: 16),
              SizedBox(width: double.infinity, child: FilledButton.tonalIcon(
                onPressed: () {
                  setState(() {
                    if (_harekeNotlu.contains(kelimeIndeksi)) {
                      _harekeNotlu.remove(kelimeIndeksi);
                      _harekeHatalari--;
                    } else {
                      _harekeNotlu.add(kelimeIndeksi);
                      _harekeHatalari++;
                    }
                  });
                  Navigator.pop(ctx);
                },
                icon: Icon(notlu ? Icons.check_circle_outline_rounded : Icons.edit_note_rounded,
                  size: 18),
                label: Text(notlu ? 'Bu kelimedeki hata notunu kaldır' :
                  'Bu kelimeye hareke hatası notu ekle'),
              )),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _baslat();
  }

  @override
  void dispose() {
    _tanima.kapat();
    ekraniAcikTut(false);
    super.dispose();
  }

  Future<void> _baslat() async {
    try {
      final sayfa = await bugunkuSayfaNo();
      final ayetler = await QuranVeri.sayfa(sayfa);
      _kelimeler = [
        for (final a in ayetler) ...a.metin.trim().split(RegExp(r'\s+')),
      ];
      _sayfa = sayfa;
    } catch (_) {
      _hata = 'Ders sayfası yüklenemedi.';
    }

    if (_sayfa != null) {
      try {
        await _tanima.hazirla();
        _sesHazir = true;
      } catch (e) {
        _hata = 'Yerel Kur’an ses modeli açılamadı: $e. '
            'Telefonun Android sürümünü ve kullanılabilir belleğini kontrol edin.';
      }
    }
    if (!mounted) return;
    setState(() => _yukleniyor = false);
  }

  void _tanimaHatasi(String mesaj) {
    if (!mounted) return;
    setState(() => _hata = mesaj);
  }

  Future<void> _dinlemeyiBaslat() async {
    if (!_sesHazir || _dinliyor || _analizSuruyor) return;
    setState(() {
      _hata = null;
      _dinliyor = true;
      _kesin = '';
      _anlik = '';
      _sonuc = null;
      _harekeHatalari = 0;
      _harekeNotlu.clear();
      _tecvidHatalari = 0;
    });
    try {
      await _tanima.baslat();
      await ekraniAcikTut(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _dinliyor = false;
        _hata = 'Dinleme başlatılamadı: $e';
      });
    }
  }

  // Yerel ASR birbirinden bağımsız ses parçaları döndürür. Kuran'da aynı
  // kelime/ayet birden fazla kez okunabileceği için bunları "mükerrer" sanıp
  // silmek doğru olmaz. Her bağımsız ses parçasını sırasıyla ekliyoruz.
  String _birlesikMetin(String onceki, String yeni) =>
      [onceki.trim(), yeni.trim()].where((text) => text.isNotEmpty).join(' ');

  void _sonucGeldi(String metin) {
    if (!mounted || (!_dinliyor && !_analizSuruyor) || metin.trim().isEmpty) return;
    setState(() {
      _kesin = _birlesikMetin(_kesin, metin);
      _sonuc = karsilastir(_kelimeler, _kesin);
    });
  }

  Future<void> _dinlemeyiDurdur() async {
    if (!_dinliyor || _analizSuruyor) return;
    setState(() {
      _dinliyor = false;
      _analizSuruyor = true;
    });
    try {
      // Bekleyen ses parçaları tamamlanana kadar sonuçları açık tut.
      await _tanima.durdur();
    } catch (e) {
      if (mounted) setState(() => _hata = 'Dinleme durdurulamadı: $e');
    }
    await ekraniAcikTut(false);
    if (!mounted) return;
    setState(() {
      _analizSuruyor = false;
      _anlik = '';
      _sonuc = karsilastir(_kelimeler, _kesin, tamamlandi: true);
    });
  }

  void _sifirla() {
    _tanima.sifirla();
    setState(() {
      _kesin = '';
      _anlik = '';
      _sonuc = null;
      _harekeHatalari = 0;
      _harekeNotlu.clear();
      _tecvidHatalari = 0;
      _hata = null;
    });
  }


  Future<void> _hataEkle(String tur) async {
    final aciklama = tur == 'hareke'
        ? 'Okuyuşta fark ettiğiniz hareke hatasını bu oturuma not etmek ister misiniz? Model bunu otomatik ölçmez.'
        : 'Kendinizin veya öğretmeninizin fark ettiği tecvid hatasını bu oturuma not etmek ister misiniz?';
    final onay = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tur == 'hareke' ? 'Hareke hatası' : 'Tecvid hatası'),
        content: Text(aciklama),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hata olarak say')),
        ],
      ),
    );
    if (onay != true || !mounted) return;
    setState(() {
      if (tur == 'hareke') { _harekeHatalari++; } else { _tecvidHatalari++; }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_sayfa == null ? 'Kelime kontrolü' : 'Kelime kontrolü · $_sayfa. sayfa'),
      ),
      body: _govde(),
    );
  }

  Widget _govde() {
    if (_yukleniyor) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_sayfa == null) {
      return Center(child: Text(_hata ?? 'Bir hata oluştu.'));
    }

    final durumlar = _sonuc ??
        [for (final k in _kelimeler) KelimeDurumu(k, KelimeDurumuTipi.bekliyor)];
    int say(KelimeDurumuTipi t) => durumlar.where((d) => d.durum == t).length;
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final bitti = !_dinliyor && !_analizSuruyor;
    final metinVar = _kesin.trim().isNotEmpty;

    return Column(children: [
      Expanded(
        child: _dinliyor || _analizSuruyor
            ? BosDurum(
                ikon: _dinliyor ? Icons.mic_rounded : Icons.hourglass_top_rounded,
                baslik: _dinliyor ? 'Sizi dinliyorum' : 'Değerlendiriliyor',
                aciklama: _dinliyor
                    ? 'Ezberden okuyun. Sayfa, dersi bitirince açılır.'
                    : 'Son kelimeler çözümleniyor.',
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                children: [
                  if (_hata != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(_hata!, style: TextStyle(color: cs.error)),
                    ),
                  if (_sonuc != null) ...[
                    OlcumKarti(children: [
                      Olcum('${say(KelimeDurumuTipi.dogru)}', 'eşleşti'),
                      Olcum('${say(KelimeDurumuTipi.yanlis)}', 'farklı'),
                      Olcum('${say(KelimeDurumuTipi.atlandi)}', 'duyulmadı'),
                      Olcum('${fazlaKelimeSayisi(_kelimeler, _kesin)}', 'fazla'),
                    ]),
                    const SizedBox(height: 12),
                  ],
                  Container(
                    decoration: BoxDecoration(
                      color: kKagitRengi,
                      border: Border.all(color: kAltin.withOpacity(.6)),
                      borderRadius: BorderRadius.circular(19),
                    ),
                    padding: const EdgeInsets.all(16),
                    child: Text.rich(
                      TextSpan(children: [
                        for (var i = 0; i < durumlar.length; i++)
                          TextSpan(
                            text: '${durumlar[i].metin} ',
                            recognizer: TapGestureRecognizer()
                              ..onTap = () =>
                                  _kelimeAciklamaGoster(durumlar[i], i),
                            style: TextStyle(
                              color: switch (durumlar[i].durum) {
                                KelimeDurumuTipi.dogru => Colors.green.shade800,
                                KelimeDurumuTipi.yanlis =>
                                  Colors.deepOrange.shade800,
                                KelimeDurumuTipi.atlandi =>
                                  Colors.blueGrey.shade600,
                                KelimeDurumuTipi.bekliyor => kKagitYazisi,
                              },
                              backgroundColor: _harekeNotlu.contains(i)
                                  ? Colors.amber.withOpacity(.35)
                                  : null,
                            ),
                          ),
                      ]),
                      textAlign: TextAlign.justify,
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(
                          fontFamily: kMushafFontu, fontSize: 25, height: 2.1),
                    ),
                  ),
                  if (_sonuc != null && metinVar) ...[
                    const SizedBox(height: 16),
                    ListeKarti(children: [
                      ListTile(
                        title: const Text('Algılanan metin'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _algilananiGoster,
                      ),
                      ListTile(
                        title: const Text('Tekrar önerileri'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => AiHocaEkrani(
                              sayfa: _sayfa,
                              beklenenMetin: _kelimeler.join(' '),
                              taninanMetin: _kesin,
                            ),
                          ),
                        ),
                      ),
                      ListTile(
                        title: const Text('Hareke hatası notu'),
                        subtitle: Text('$_harekeHatalari not'),
                        trailing: const Icon(Icons.add_rounded),
                        onTap: () => _hataEkle('hareke'),
                      ),
                      ListTile(
                        title: const Text('Tecvid hatası notu'),
                        subtitle: Text('$_tecvidHatalari not'),
                        trailing: const Icon(Icons.add_rounded),
                        onTap: () => _hataEkle('tecvid'),
                      ),
                    ]),
                  ],
                  const DipNot('Bu kontrol yalnızca harflere bakar; hareke ve '
                      'tecvidi değerlendirmez. Ayrıntılı sonuç için Ders '
                      'Dinlet’i kullanın.'),
                ],
              ),
      ),
      SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Row(children: [
          if (bitti && (_sonuc != null || metinVar)) ...[
            Expanded(
              child: OutlinedButton(
                onPressed: _sifirla,
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56)),
                child: const Text('Temizle'),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            flex: 2,
            child: FilledButton.icon(
              onPressed: !_sesHazir || _analizSuruyor
                  ? null
                  : (_dinliyor ? _dinlemeyiDurdur : _dinlemeyiBaslat),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
                backgroundColor: _dinliyor ? cs.error : null,
                foregroundColor: _dinliyor ? cs.onError : null,
              ),
              icon: Icon(_dinliyor ? Icons.stop_rounded : Icons.mic_rounded),
              label: Text(_dinliyor ? 'Dersi bitir' : 'Okumaya başla',
                  style: t.labelLarge?.copyWith(
                      color: _dinliyor ? cs.onError : cs.onPrimary)),
            ),
          ),
        ]),
      ),
    ]);
  }

  void _algilananiGoster() => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (c) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(c).height * .7),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Algılanan metin',
                      style: Theme.of(c).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  SelectableText(_kesin,
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(
                          fontFamily: kMushafFontu,
                          fontSize: 24,
                          height: 1.9)),
                ],
              ),
            ),
          ),
        ),
      );
}
