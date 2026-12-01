import 'package:flutter/material.dart';
import '../bulmaca/sureler.dart';
import '../hafizlik/quran_veri.dart';
import 'okuyucu.dart';

/// Repeat each verse before moving to the next, including page-boundary surahs.
class HocaDinletiSecimi {
  final List<Ayet> ayetler;
  final int tekrar;
  final int okuyucu;
  final int? sure;
  const HocaDinletiSecimi(this.ayetler, this.tekrar, this.okuyucu, {this.sure});

  List<Ayet> get calmaListesi => [
    for (final ayet in ayetler)
      for (var i = 0; i < tekrar; i++) ayet,
  ];

  HocaDinletiSecimi okuyucuyla(int yeni) =>
      HocaDinletiSecimi(ayetler, tekrar, yeni, sure: sure);
}

class HocaDinletiPaneli extends StatefulWidget {
  final List<Ayet> sayfaAyetleri;
  final int okuyucu;
  final HocaDinletiSecimi? onceki;
  const HocaDinletiPaneli({super.key, required this.sayfaAyetleri,
    required this.okuyucu, this.onceki});

  @override
  State<HocaDinletiPaneli> createState() => _HocaDinletiPaneliState();
}

class _HocaDinletiPaneliState extends State<HocaDinletiPaneli> {
  late List<Ayet> _ayetler;
  late int _okuyucu, _tekrar, _ilk, _son;
  int? _sure;
  bool _yukleniyor = false;
  String? _hata;
  int _istek = 0;

  @override
  void initState() {
    super.initState();
    _ayetler = widget.sayfaAyetleri;
    _okuyucu = widget.okuyucu.clamp(0, okuyucular.length - 1).toInt();
    _tekrar = widget.onceki?.tekrar ?? 3;
    _ilk = 0;
    _son = _ayetler.length - 1;
  }

  Future<void> _kapsamSec(int no) async {
    final kimlik = ++_istek;
    if (no == 0) {
      setState(() {
        _sure = null; _ayetler = widget.sayfaAyetleri;
        _ilk = 0; _son = _ayetler.length - 1; _yukleniyor = false; _hata = null;
      });
      return;
    }
    setState(() { _sure = no; _yukleniyor = true; _hata = null; });
    try {
      final tum = await QuranVeri.tumAyetler();
      if (!mounted || kimlik != _istek) return;
      final liste = tum.where((a) => a.sure == no).toList()
        ..sort((a, b) => a.numara.compareTo(b.numara));
      setState(() {
        _ayetler = liste; _ilk = 0; _son = liste.length - 1; _yukleniyor = false;
        if (liste.isEmpty) _hata = 'Sûrenin ayetleri bulunamadı.';
      });
    } catch (_) {
      if (mounted && kimlik == _istek) setState(() {
        _ayetler = []; _ilk = 0; _son = -1; _yukleniyor = false;
        _hata = 'Ayetler yüklenemedi.';
      });
    }
  }

  String _ayetAdi(Ayet a) => '${sureler[a.sure - 1].trAd} · ${a.numara}. ayet';

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .75),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text('Hoca Dinletisi', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            const Text('Her ayet seçtiğiniz sayıda okunur, ardından sıradaki ayete geçilir.'),
            const SizedBox(height: 14),
            DropdownButtonFormField<int>(
              value: _sure ?? 0, isExpanded: true,
              decoration: const InputDecoration(labelText: 'Çalışma alanı'),
              items: [
                const DropdownMenuItem(value: 0, child: Text('Bugünkü sayfa')),
                for (final s in sureler) DropdownMenuItem(value: s.no,
                  child: Text('${s.no}. ${s.trAd}', overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) { if (v != null) _kapsamSec(v); },
            ),
            const SizedBox(height: 10),
            if (_yukleniyor) const LinearProgressIndicator(),
            if (!_yukleniyor && _ayetler.isNotEmpty) ...[
              DropdownButtonFormField<int>(
                key: ValueKey('ilk-${_sure ?? 0}'),
                value: _ilk, isExpanded: true,
                decoration: const InputDecoration(labelText: 'Başlangıç ayeti'),
                items: [for (var i = 0; i < _ayetler.length; i++)
                  DropdownMenuItem(value: i, child: Text(_ayetAdi(_ayetler[i]), overflow: TextOverflow.ellipsis))],
                onChanged: (v) { if (v != null) setState(() { _ilk = v; if (_son < v) _son = v; }); },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                key: ValueKey('son-${_sure ?? 0}-$_ilk'),
                value: _son, isExpanded: true,
                decoration: const InputDecoration(labelText: 'Bitiş ayeti'),
                items: [for (var i = _ilk; i < _ayetler.length; i++)
                  DropdownMenuItem(value: i, child: Text(_ayetAdi(_ayetler[i]), overflow: TextOverflow.ellipsis))],
                onChanged: (v) { if (v != null) setState(() => _son = v); },
              ),
              const SizedBox(height: 10),
            ],
            DropdownButtonFormField<int>(
              value: _tekrar,
              decoration: const InputDecoration(labelText: 'Her ayetin tekrar sayısı'),
              items: [for (final n in [1, 2, 3, 5, 10])
                DropdownMenuItem(value: n, child: Text('$n kez'))],
              onChanged: (v) { if (v != null) setState(() => _tekrar = v); },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              value: _okuyucu, isExpanded: true,
              decoration: const InputDecoration(labelText: 'Okuyucu'),
              items: [for (var i = 0; i < okuyucular.length; i++)
                DropdownMenuItem(value: i, child: Text(okuyucular[i].tamEtiket, overflow: TextOverflow.ellipsis))],
              onChanged: (v) { if (v != null) setState(() => _okuyucu = v); },
            ),
            if (_hata != null) Padding(padding: const EdgeInsets.all(8), child: Text(_hata!)),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _yukleniyor || _ayetler.isEmpty ? null : () =>
                Navigator.pop(context, HocaDinletiSecimi(
                  _ayetler.sublist(_ilk, _son + 1), _tekrar, _okuyucu, sure: _sure)),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Dinletiyi başlat'),
            ),
            const SizedBox(height: 8),
            const Text('İndirilmiş ayetler çevrimdışı, diğer ayetler internet üzerinden oynatılır.', style: TextStyle(fontSize: 12)),
          ]),
        ),
      ),
    ),
  );
}
