import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../hafizlik/hafizlik_sira.dart';
import '../hafizlik/quran_veri.dart';
import '../ortak/bilesenler.dart';
import '../ortak/mushaf.dart';
import '../ses/ses_cubugu.dart';

/// Sayfa bazlı ezber, gizleme, sayfa başı/sonu kontrolü ve kişisel ezber listesi.
class EzberAtolyesiEkrani extends StatefulWidget {
  final int? ilkSayfa;
  const EzberAtolyesiEkrani({super.key, this.ilkSayfa});

  @override
  State<EzberAtolyesiEkrani> createState() => _EzberAtolyesiEkraniState();
}

class _EzberAtolyesiEkraniState extends State<EzberAtolyesiEkrani> {
  static const _listeAnahtari = 'ezber_atolyesi_sayfa_listesi_v1';
  late int _sayfa;
  int _gizleme = 0; // 0 metin, 1-4 artan gizleme
  bool _soluk = false;
  List<int> _ezberListesi = [];
  late Future<List<Ayet>> _ayetFuture;

  @override
  void initState() {
    super.initState();
    _sayfa = (widget.ilkSayfa ?? 1).clamp(1, HafizlikSira.toplamSayfa).toInt();
    _ayetFuture = QuranVeri.sayfa(_sayfa);
    _listeyiYukle();
  }

  Future<void> _listeyiYukle() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_listeAnahtari);
    List<int> liste = [];
    try {
      liste = (jsonDecode(raw ?? '[]') as List).map((e) => (e as num).toInt()).toSet().toList()..sort();
    } catch (_) {}
    if (!mounted) return;
    setState(() => _ezberListesi = liste);
  }

  Future<void> _listeyiKaydet() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_listeAnahtari, jsonEncode(_ezberListesi));
  }

  void _sayfayaGit(int sayfa) {
    final hedef = sayfa.clamp(1, HafizlikSira.toplamSayfa).toInt();
    setState(() {
      _sayfa = hedef;
      _ayetFuture = QuranVeri.sayfa(hedef);
      _gizleme = 0;
    });
  }

  Future<void> _sayfaSec() async {
    final c = TextEditingController(text: '$_sayfa');
    final secilen = await showDialog<int>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Ezber sayfası seç'),
      content: TextField(controller: c, autofocus: true, keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: 'Sayfa (1-${HafizlikSira.toplamSayfa})')),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
        FilledButton(onPressed: () { final n = int.tryParse(c.text); if (n != null) Navigator.pop(ctx, n); }, child: const Text('Aç'))],
    ));
    if (secilen != null) _sayfayaGit(secilen);
  }

  Future<void> _listeyeEkleCikar() async {
    setState(() {
      if (_ezberListesi.contains(_sayfa)) { _ezberListesi.remove(_sayfa); }
      else { _ezberListesi.add(_sayfa); _ezberListesi.sort(); }
    });
    await _listeyiKaydet();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
      _ezberListesi.contains(_sayfa) ? '$_sayfa. sayfa ezber listene eklendi.' : '$_sayfa. sayfa ezber listesinden çıkarıldı.')));
  }

  Future<void> _baslangicSonKontrolu() async {
    final ayetler = await _ayetFuture;
    if (!mounted || ayetler.isEmpty) return;
    await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('İlk ve son ayet'),
      content: SizedBox(width: 420, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Önce ezberden okuyun, sonra göstererek kontrol edin.'),
        const SizedBox(height: 14),
        _KontrolAyet(etiket: 'Sayfanın ilk ayeti', ayet: ayetler.first),
        const SizedBox(height: 10),
        _KontrolAyet(etiket: 'Sayfanın son ayeti', ayet: ayetler.last),
      ]))),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Kapat'))],
    ));
  }

  Future<void> _ezberListesiniAc() async {
    if (_ezberListesi.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Henüz ezber listesi oluşturmadınız.')));
      return;
    }
    final secim = await showModalBottomSheet<int>(context: context, showDragHandle: true,
      builder: (ctx) => ListView(shrinkWrap: true, children: [
        const ListTile(title: Text('Ezber listem', style: TextStyle(fontWeight: FontWeight.bold))),
        ..._ezberListesi.map((p) => ListTile(leading: const Icon(Icons.menu_book_rounded),
          title: Text('$p. sayfa'), subtitle: Text('${HafizlikSira.cuzOf(p)}. Cüz'),
          trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.pop(ctx, p))),
      ]));
    if (secim != null) _sayfayaGit(secim);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final listede = _ezberListesi.contains(_sayfa);
    final mod = _soluk ? 1 : (_gizleme > 0 ? 2 : 0);
    return Scaffold(
      appBar: AppBar(
        title: InkWell(
          onTap: _sayfaSec,
          borderRadius: BorderRadius.circular(8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$_sayfa. sayfa', style: t.titleMedium),
            Text('${HafizlikSira.cuzOf(_sayfa)}. cüz',
                style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
          ]),
        ),
        actions: [
          IconButton(
              tooltip: 'Sayfa seç',
              onPressed: _sayfaSec,
              icon: const Icon(Icons.search_rounded)),
          IconButton(
              tooltip: listede ? 'Ezber listemden çıkar' : 'Ezber listeme ekle',
              onPressed: _listeyeEkleCikar,
              icon: Icon(listede
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_border_rounded)),
          PopupMenuButton<int>(
            tooltip: 'Diğer seçenekler',
            onSelected: (v) =>
                v == 0 ? _baslangicSonKontrolu() : _ezberListesiniAc(),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 0, child: Text('İlk ve son ayeti sına')),
              PopupMenuItem(value: 1, child: Text('Ezber listem')),
            ],
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 0, label: Text('Metin')),
                ButtonSegment(value: 1, label: Text('Soluk')),
                ButtonSegment(value: 2, label: Text('Gizli')),
              ],
              selected: {mod},
              onSelectionChanged: (s) => setState(() {
                _soluk = s.first == 1;
                _gizleme = s.first == 2 ? 2 : 0;
              }),
            ),
          ),
        ),
        if (mod == 2)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Row(children: [
              Text('%${_gizleme * 25} gizli', style: t.bodyMedium),
              Expanded(
                child: Slider(
                  value: _gizleme.toDouble(),
                  min: 1,
                  max: 4,
                  divisions: 3,
                  onChanged: (v) => setState(() => _gizleme = v.round()),
                ),
              ),
            ]),
          ),
        Expanded(
          child: FutureBuilder<List<Ayet>>(
            future: _ayetFuture,
            builder: (context, snap) {
              if (snap.hasError) {
                return const BosDurum(
                    ikon: Icons.error_outline_rounded,
                    baslik: 'Sayfa yüklenemedi');
              }
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              return SingleChildScrollView(
                key: ValueKey(_sayfa),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: Column(children: [
                  MushafSayfaGorunumu(
                      key: ValueKey('$_sayfa-$_gizleme-$_soluk'),
                      ayetler: snap.data!,
                      gizliSeviye: _gizleme,
                      solukMod: _soluk),
                  if (mod == 2)
                    const DipNot('Gizli kelimeyi görmek için üzerine dokunun.'),
                ]),
              );
            },
          ),
        ),
        SesCubugu(key: ValueKey('ezber-ses-$_sayfa'), sayfaNo: _sayfa),
      ]),
      bottomNavigationBar: Material(
        color: cs.surface,
        child: SafeArea(
          top: false,
          child: Row(children: [
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: _sayfa < HafizlikSira.toplamSayfa
                  ? () => _sayfayaGit(_sayfa + 1)
                  : null,
              icon: const Icon(Icons.chevron_left_rounded),
              label: const Text('Sonraki'),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: _sayfa > 1 ? () => _sayfayaGit(_sayfa - 1) : null,
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.chevron_right_rounded),
              label: const Text('Önceki'),
            ),
            const SizedBox(width: 8),
          ]),
        ),
      ),
    );
  }
}

class _KontrolAyet extends StatefulWidget {
  final String etiket;
  final Ayet ayet;
  const _KontrolAyet({required this.etiket, required this.ayet});
  @override
  State<_KontrolAyet> createState() => _KontrolAyetState();
}
class _KontrolAyetState extends State<_KontrolAyet> {
  bool _goster = false;
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.etiket,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (_goster)
            AyetKutusu(widget.ayet.metin, boyut: 23)
          else
            OutlinedButton(
                onPressed: () => setState(() => _goster = true),
                child: const Text('Göster')),
        ],
      );
}
