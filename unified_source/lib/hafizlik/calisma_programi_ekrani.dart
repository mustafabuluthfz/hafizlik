import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ortak/bilesenler.dart';

/// Günlük/haftalık hedefleri ve cihaz üzerinde tutulan öğrenci kayıtlarını yönetir.
/// Kayıtlar yereldir; herhangi bir sunucuya gönderilmez.
class CalismaProgramiEkrani extends StatefulWidget {
  const CalismaProgramiEkrani({super.key});

  @override
  State<CalismaProgramiEkrani> createState() => _CalismaProgramiEkraniState();
}

class _CalismaProgramiEkraniState extends State<CalismaProgramiEkrani> {
  static const _gunlukAnahtar = 'calisma_gunluk_hedef';
  static const _haftalikAnahtar = 'calisma_haftalik_hedef';
  static const _aylikAnahtar = 'calisma_aylik_hedef';
  static const _kayitAnahtar = 'calisma_gunluk_kayitlar';
  static const _ogrenciAnahtar = 'hafizlik_ogrenci_kayitlari';

  bool _yukleniyor = true;
  int _gunluk = 1;
  int _haftalik = 7;
  int _aylik = 30;
  Map<String, dynamic> _gunlukKayitlar = {};
  List<Map<String, dynamic>> _ogrenciler = [];
  Timer? _sayac;
  DateTime? _sayacBaslangici;
  int _gecenSaniye = 0;
  int _sayacTabani = 0;

  String get _bugun => _tarihAnahtari(DateTime.now());
  String _tarihAnahtari(DateTime t) =>
      '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> get _bugunKaydi =>
      Map<String, dynamic>.from(_gunlukKayitlar[_bugun] as Map? ?? {});

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  @override
  void dispose() {
    _sayac?.cancel();
    // Ekrandan çıkınca son saniyeler kaybolmasın.
    if (_sayacBaslangici != null) _gunlukKaydiSaniyeYaz();
    super.dispose();
  }

  Future<void> _yukle() async {
    final p = await SharedPreferences.getInstance();
    final kayit = p.getString(_kayitAnahtar);
    final ogrenci = p.getString(_ogrenciAnahtar);
    if (!mounted) return;
    setState(() {
      _gunluk = p.getInt(_gunlukAnahtar) ?? 1;
      _haftalik = p.getInt(_haftalikAnahtar) ?? 7;
      _aylik = p.getInt(_aylikAnahtar) ?? 30;
      if (kayit != null) {
        try { _gunlukKayitlar = Map<String, dynamic>.from(jsonDecode(kayit) as Map); } catch (_) {}
      }
      if (ogrenci != null) {
        try {
          _ogrenciler = (jsonDecode(ogrenci) as List)
              .map((e) => Map<String, dynamic>.from(e as Map)).toList();
        } catch (_) {}
      }
      _gecenSaniye = (_bugunKaydi['saniye'] as num?)?.toInt() ?? 0;
      _yukleniyor = false;
    });
  }

  Future<void> _kaydetHedef(String alan, int deger) async {
    final p = await SharedPreferences.getInstance();
    if (alan == 'gunluk') { _gunluk = deger; await p.setInt(_gunlukAnahtar, deger); }
    if (alan == 'haftalik') { _haftalik = deger; await p.setInt(_haftalikAnahtar, deger); }
    if (alan == 'aylik') { _aylik = deger; await p.setInt(_aylikAnahtar, deger); }
    if (mounted) setState(() {});
  }

  Future<void> _gunlukGorev(String gorev, bool tamam) async {
    final kayit = _bugunKaydi;
    final gorevler = Map<String, dynamic>.from(kayit['gorevler'] as Map? ?? {});
    gorevler[gorev] = tamam;
    kayit['gorevler'] = gorevler;
    _gunlukKayitlar[_bugun] = kayit;
    await _kayitlariYaz();
    if (mounted) setState(() {});
  }

  Future<void> _kayitlariYaz() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kayitAnahtar, jsonEncode(_gunlukKayitlar));
  }

  Future<void> _bugunSayfaKaydet(int sayfa) async {
    final kayit = _bugunKaydi;
    kayit['sayfa'] = sayfa.clamp(0, 20);
    _gunlukKayitlar[_bugun] = kayit;
    await _kayitlariYaz();
    if (mounted) setState(() {});
  }

  void _sayaciDegistir() {
    if (_sayacBaslangici != null) {
      _sayac?.cancel();
      _sayac = null;
      _sayacBaslangici = null;
      _gunlukKaydiSaniyeYaz();
    } else {
      _sayacBaslangici = DateTime.now();
      _sayacTabani = _gecenSaniye;
      _sayac = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _gecenSaniye = _sayacTabani +
            DateTime.now().difference(_sayacBaslangici!).inSeconds);
        if (_gecenSaniye % 15 == 0) _gunlukKaydiSaniyeYaz();
      });
    }
    if (mounted) setState(() {});
  }

  Future<void> _gunlukKaydiSaniyeYaz() async {
    final kayit = _bugunKaydi;
    kayit['saniye'] = _gecenSaniye;
    _gunlukKayitlar[_bugun] = kayit;
    await _kayitlariYaz();
  }

  int _toplamSayfa(String aralik) {
    final now = DateTime.now();
    final baslangic = aralik == 'hafta'
        ? DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1))
        : DateTime(now.year, now.month, 1);
    var toplam = 0;
    for (var i = 0; i < (aralik == 'hafta' ? 7 : now.day); i++) {
      final d = baslangic.add(Duration(days: i));
      if (d.isAfter(DateTime(now.year, now.month, now.day))) continue;
      final g = Map<String, dynamic>.from(_gunlukKayitlar[_tarihAnahtari(d)] as Map? ?? {});
      toplam += (g['sayfa'] as num?)?.toInt() ?? 0;
    }
    return toplam;
  }

  Future<void> _ogrenciEkle({Map<String, dynamic>? mevcut, int? indeks}) async {
    final ad = TextEditingController(text: mevcut?['ad'] as String? ?? '');
    final hedef = TextEditingController(text: '${mevcut?['hedef'] ?? 1}');
    final sayfa = TextEditingController(text: '${mevcut?['sayfa'] ?? 1}');
    final not = TextEditingController(text: mevcut?['not'] as String? ?? '');
    final sonuc = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(mevcut == null ? 'Öğrenci ekle' : 'Öğrenciyi düzenle'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: ad, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Adı soyadı')),
          const SizedBox(height: 8),
          TextField(controller: sayfa, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Son ezberlediği sayfa')),
          const SizedBox(height: 8),
          TextField(controller: hedef, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Günlük hedef (sayfa)')),
          const SizedBox(height: 8),
          TextField(controller: not, maxLines: 2, decoration: const InputDecoration(labelText: 'Öğretmen notu (isteğe bağlı)')),
        ])),
        actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Kaydet'))],
      ),
    );
    if (sonuc != true) return;
    final adMetni = ad.text.trim();
    if (adMetni.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Öğrenci adı boş bırakılamaz.')));
      return;
    }
    final yeni = <String, dynamic>{
      'ad': adMetni,
      'sayfa': (int.tryParse(sayfa.text) ?? 1).clamp(1, 604),
      'hedef': (int.tryParse(hedef.text) ?? 1).clamp(1, 20),
      'not': not.text.trim(),
      'guncelleme': DateTime.now().toIso8601String(),
    };
    if (indeks == null) { _ogrenciler.add(yeni); } else { _ogrenciler[indeks] = yeni; }
    await _ogrencileriYaz();
    if (mounted) setState(() {});
  }

  Future<void> _ogrenciSil(int i) async {
    final onay = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('Öğrenci silinsin mi?'),
      content: Text('${_ogrenciler[i]['ad']} kaydı cihazdan silinecek.'),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sil'))],
    ));
    if (onay != true) return;
    _ogrenciler.removeAt(i);
    await _ogrencileriYaz();
    if (mounted) setState(() {});
  }

  Future<void> _ogrencileriYaz() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_ogrenciAnahtar, jsonEncode(_ogrenciler));
  }

  String _sure(int saniye) => '${(saniye ~/ 3600).toString().padLeft(2, '0')}:${((saniye % 3600) ~/ 60).toString().padLeft(2, '0')}:${(saniye % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    if (_yukleniyor) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final kayit = _bugunKaydi;
    final gorevler = Map<String, dynamic>.from(kayit['gorevler'] as Map? ?? {});
    final tamam = _gorevler.where((g) => gorevler[g.$1] == true).length;
    final bugunSayfa = (kayit['sayfa'] as num?)?.toInt() ?? 0;
    final calisiyor = _sayacBaslangici != null;
    Widget baslik(String s, {Widget? sag}) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 24, 0, 8),
          child: Row(children: [
            Expanded(child: Text(s, style: t.titleMedium)),
            if (sag != null) sag,
          ]),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Ezber Programı')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                Row(children: [
                  Expanded(
                    child: Text('Bugün ezberlenen', style: t.titleMedium),
                  ),
                  IconButton(
                    tooltip: 'Bir sayfa azalt',
                    onPressed: bugunSayfa > 0
                        ? () => _bugunSayfaKaydet(bugunSayfa - 1)
                        : null,
                    icon: const Icon(Icons.remove_rounded),
                  ),
                  SizedBox(
                    width: 40,
                    child: Text('$bugunSayfa',
                        textAlign: TextAlign.center, style: t.headlineSmall),
                  ),
                  IconButton.filled(
                    tooltip: 'Bir sayfa ekle',
                    style: IconButton.styleFrom(
                        backgroundColor: cs.primary,
                        foregroundColor: cs.onPrimary),
                    onPressed: () => _bugunSayfaKaydet(bugunSayfa + 1),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ]),
                const SizedBox(height: 16),
                _hedefIlerleme('Bugün', bugunSayfa, _gunluk),
                const SizedBox(height: 14),
                _hedefIlerleme('Bu hafta', _toplamSayfa('hafta'), _haftalik),
                const SizedBox(height: 14),
                _hedefIlerleme('Bu ay', _toplamSayfa('ay'), _aylik),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                      onPressed: _hedefleriDuzenle,
                      child: const Text('Hedefleri değiştir')),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Bugünkü çalışma süresi',
                          style: t.bodyMedium
                              ?.copyWith(color: cs.onSurfaceVariant)),
                      Text(_sure(_gecenSaniye),
                          style: t.headlineSmall?.copyWith(fontFeatures: const [
                            FontFeature.tabularFigures()
                          ])),
                    ],
                  ),
                ),
                calisiyor
                    ? OutlinedButton(
                        onPressed: _sayaciDegistir,
                        child: const Text('Duraklat'))
                    : FilledButton(
                        onPressed: _sayaciDegistir,
                        child: const Text('Başlat')),
              ]),
            ),
          ),
          baslik('Bugünün görevleri',
              sag: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Text('$tamam / ${_gorevler.length}',
                    style: TextStyle(color: cs.onSurfaceVariant)),
              )),
          ListeKarti(children: [
            for (final (anahtar, ad) in _gorevler)
              CheckboxListTile(
                value: gorevler[anahtar] == true,
                onChanged: (v) => _gunlukGorev(anahtar, v ?? false),
                title: Text(ad),
                controlAffinity: ListTileControlAffinity.leading,
              ),
          ]),
          baslik('Öğrenciler',
              sag: _ogrenciler.isEmpty
                  ? null
                  : TextButton(
                      onPressed: () => _ogrenciEkle(),
                      child: const Text('Ekle'))),
          if (_ogrenciler.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Hocaysanız öğrencilerinizin son sayfasını, '
                        'hedefini ve notlarını burada tutabilirsiniz.'),
                    const SizedBox(height: 16),
                    OutlinedButton(
                        onPressed: () => _ogrenciEkle(),
                        child: const Text('Öğrenci ekle')),
                  ],
                ),
              ),
            )
          else
            ListeKarti(children: [
              for (var i = 0; i < _ogrenciler.length; i++) _ogrenciSatiri(i),
            ]),
          const DipNot('Kayıtlar yalnızca bu telefonda saklanır.'),
        ],
      ),
    );
  }

  static const _gorevler = [
    ('ezber', 'Yeni ezberi çalış'),
    ('tekrar', 'Eski ezberi tekrar et'),
    ('dinlet', 'Dersi dinlet'),
    ('sinav', 'Bulmacayla kendini sına'),
  ];

  Future<void> _hedefleriDuzenle() => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (_) => StatefulBuilder(
          builder: (c, yenile) {
            Widget satir(String ad, int deger, int enCok, String alan) =>
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(ad),
                  subtitle: Text('$deger sayfa'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                      tooltip: 'Azalt',
                      onPressed: deger > 1
                          ? () async {
                              await _kaydetHedef(alan, deger - 1);
                              yenile(() {});
                            }
                          : null,
                      icon: const Icon(Icons.remove_rounded),
                    ),
                    IconButton(
                      tooltip: 'Artır',
                      onPressed: deger < enCok
                          ? () async {
                              await _kaydetHedef(alan, deger + 1);
                              yenile(() {});
                            }
                          : null,
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ]),
                );
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 12, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Ezber hedefleri',
                        style: Theme.of(c).textTheme.titleLarge),
                    satir('Günlük', _gunluk, 10, 'gunluk'),
                    satir('Haftalık', _haftalik, 70, 'haftalik'),
                    satir('Aylık', _aylik, 300, 'aylik'),
                  ],
                ),
              ),
            );
          },
        ),
      );

  Widget _hedefIlerleme(String ad, int deger, int hedef) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(ad)),
          Text('$deger / $hedef sayfa',
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ]),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: hedef == 0 ? 0 : (deger / hedef).clamp(0.0, 1.0).toDouble(),
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
        ),
      ]);

  Widget _ogrenciSatiri(int i) {
    final o = _ogrenciler[i];
    final sayfa = (o['sayfa'] as num?)?.toInt() ?? 1;
    final hedef = (o['hedef'] as num?)?.toInt() ?? 1;
    final not = o['not'] as String? ?? '';
    return ListTile(
      leading: NumaraRozeti('$sayfa'),
      title: Text(o['ad'] as String? ?? 'Öğrenci',
          style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(
          'Günde $hedef sayfa${not.isEmpty ? '' : '\n$not'}'),
      onTap: () => _ogrenciEkle(mevcut: o, indeks: i),
      trailing: IconButton(
        tooltip: 'Öğrenciyi sil',
        icon: const Icon(Icons.delete_outline_rounded),
        onPressed: () => _ogrenciSil(i),
      ),
    );
  }
}
