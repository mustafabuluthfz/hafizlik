import 'dart:async';
import 'dart:isolate';

import 'package:flutter/material.dart';

import '../bulmaca/sureler.dart';
import '../ders/fonem_motoru/core/services/tasmee_reference_store.dart';
import '../ders/takip/tilavet_motoru.dart';
import '../hafizlik/quran_veri.dart';
import '../ortak/mushaf.dart';
import 'ayet_arama.dart';
import 'kuran_okuma_ekrani.dart';

/// Okunan veya yazılan birkaç kelimeden ayeti bulur. Ses telefonda işlenir;
/// internet veya Arapça dil paketi gerekmez.
class SesliAyetBulEkrani extends StatefulWidget {
  const SesliAyetBulEkrani({super.key});
  @override
  State<SesliAyetBulEkrani> createState() => _SesliAyetBulEkraniState();
}

class _SesliAyetBulEkraniState extends State<SesliAyetBulEkrani>
    with WidgetsBindingObserver {
  static AyetDizini? _dizin;

  final _motor = TilavetMotoru();
  final _yazi = TextEditingController();
  bool _aciliyor = false, _dinliyor = false, _araniyor = false;
  String _mesaj = 'Bir ayetin herhangi bir yerinden birkaç kelime okuyun.';
  double _esik = .6;
  int _sinir = 30;
  List<(Ayet, double)> _sonuclar = [];
  String _duyulan = '';
  Timer? _sure;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _motor.sesGeldi = (s) => _sesleAra(s.birimler.join());
    _motor.hata = (h) {
      if (mounted) setState(() => _mesaj = h);
    };
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sure?.cancel();
    _motor.kapat();
    _yazi.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _dinliyor) _dur();
  }

  Future<void> _basla() async {
    setState(() {
      _aciliyor = true;
      _sonuclar = [];
      _duyulan = '';
      _mesaj = 'Hazırlanıyor…';
    });
    try {
      if (_dizin == null) {
        final depo = TasmeeReferenceStore.instance;
        await depo.load();
        final fonemler = depo.reference!.fonemler;
        _dizin = await _dizinKur(fonemler);
      }
      await _motor.basla();
      if (!mounted) return;
      setState(() {
        _dinliyor = true;
        _mesaj = 'Dinliyorum, okuyun…';
      });
      _sure = Timer(const Duration(seconds: 25), _dur);
    } on MikrofonIzniYok {
      if (mounted) setState(() => _mesaj = 'Mikrofon izni verilmedi.');
    } catch (e) {
      if (mounted) setState(() => _mesaj = 'Dinleme başlatılamadı. ($e)');
    } finally {
      if (mounted) setState(() => _aciliyor = false);
    }
  }

  static Future<AyetDizini> _dizinKur(Map<String, String> f) =>
      Isolate.run(() => AyetDizini.kur(f));

  Future<void> _sesleAra(String duyulan) async {
    final adaylar = _dizin?.bul(duyulan) ?? const [];
    _duyulan = duyulan;
    if (adaylar.isEmpty) return;
    final tum = await QuranVeri.tumAyetler();
    if (!mounted || _duyulan != duyulan) return;
    setState(() {
      _sonuclar = [
        for (final a in adaylar)
          for (final v in tum)
            if (v.sure == a.sure && v.numara == a.numara) (v, a.oran),
      ];
    });
  }

  Future<void> _dur() async {
    if (!_dinliyor) return;
    _sure?.cancel();
    setState(() {
      _dinliyor = false;
      _araniyor = true;
    });
    try {
      final s = await _motor.bitir();
      await _sesleAra(s.birimler.join());
      if (mounted) {
        setState(() => _mesaj = _sonuclar.isEmpty
            ? 'Ayet bulunamadı. Biraz daha uzun ve yakından okuyun.'
            : 'En yakın ayetler aşağıda.');
      }
    } catch (_) {
      if (mounted) setState(() => _mesaj = 'Ses değerlendirilemedi, tekrar deneyin.');
    } finally {
      if (mounted) setState(() => _araniyor = false);
    }
  }

  Future<void> _yaziylaAra() async {
    FocusScope.of(context).unfocus();
    if (arapcaKelimeler(_yazi.text).isEmpty) {
      setState(() => _mesaj = 'Arapça en az bir kelime yazın.');
      return;
    }
    setState(() => _araniyor = true);
    final tum = await QuranVeri.tumAyetler();
    final s = metinleAra(tum, _yazi.text, _esik);
    if (!mounted) return;
    setState(() {
      _araniyor = false;
      _sonuclar = s.take(_sinir).toList();
      _mesaj = s.isEmpty
          ? 'Eşleşen ayet yok. Daha az kelime yazın veya eşiği düşürün.'
          : '${s.length} ayet bulundu.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Sesli Ayet Bul')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                Text(_mesaj, textAlign: TextAlign.center, style: t.titleMedium),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _aciliyor || _araniyor
                      ? null
                      : (_dinliyor ? _dur : _basla),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    backgroundColor: _dinliyor ? cs.error : null,
                    foregroundColor: _dinliyor ? cs.onError : null,
                  ),
                  icon: Icon(
                      _dinliyor ? Icons.stop_rounded : Icons.mic_rounded),
                  label: Text(_dinliyor ? 'Durdur' : 'Okuyarak ara'),
                ),
                if (_aciliyor || _araniyor || _dinliyor) ...[
                  const SizedBox(height: 16),
                  const LinearProgressIndicator(),
                ],
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
              title: const Text('Yazarak ara'),
              shape: const Border(),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                TextField(
                  controller: _yazi,
                  textDirection: TextDirection.rtl,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _yaziylaAra(),
                  decoration: InputDecoration(
                    hintText: 'Arapça kelimeler',
                    suffixIcon: IconButton(
                      tooltip: 'Ara',
                      icon: const Icon(Icons.search_rounded),
                      onPressed: _yaziylaAra,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Text('Eşleşme en az %${(_esik * 100).round()}'),
                  Expanded(
                    child: Slider(
                      value: _esik,
                      min: .3,
                      max: 1,
                      divisions: 14,
                      onChanged: (v) => setState(() => _esik = v),
                    ),
                  ),
                ]),
                Wrap(spacing: 8, children: [
                  for (final n in const [10, 30, 60, 100])
                    ChoiceChip(
                      label: Text('$n sonuç'),
                      selected: _sinir == n,
                      onSelected: (_) => setState(() => _sinir = n),
                    ),
                ]),
              ],
            ),
          ),
          const SizedBox(height: 12),
          for (final (a, oran) in _sonuclar)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(19),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) =>
                            KuranOkumaEkrani(baslangicSayfa: a.sayfa)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(a.metin,
                            textDirection: TextDirection.rtl,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontFamily: kMushafFontu,
                                fontSize: 24,
                                height: 1.8)),
                        const SizedBox(height: 8),
                        Text(
                            '${sureler[a.sure - 1].trAd} ${a.numara} · '
                            'Sayfa ${a.sayfa} · %${(oran * 100).round()} eşleşme',
                            style: t.bodySmall
                                ?.copyWith(color: cs.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
