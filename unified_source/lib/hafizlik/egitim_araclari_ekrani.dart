import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ortak/bilesenler.dart';
import '../bulmaca/sureler.dart';
import 'quran_veri.dart';

/// Çevrimdışı sınav, öğrenci raporu ve cihazlar arası aktarım araçları.
/// Aktarım metni öğretmen/öğrenci arasında güvenli bir kanaldan paylaşılabilir.
class EgitimAraclariEkrani extends StatefulWidget {
  const EgitimAraclariEkrani({super.key});

  @override
  State<EgitimAraclariEkrani> createState() => _EgitimAraclariEkraniState();
}

class _EgitimAraclariEkraniState extends State<EgitimAraclariEkrani> {
  static const _ogrenciAnahtar = 'hafizlik_ogrenci_kayitlari';
  static const _sinavAnahtar = 'hafizlik_sinav_gecmisi';
  bool _yukleniyor = true;
  List<Map<String, dynamic>> _ogrenciler = [];
  List<Map<String, dynamic>> _sinavlar = [];

  @override
  void initState() {
    super.initState();
    _yenile();
  }

  Future<void> _yenile() async {
    final p = await SharedPreferences.getInstance();
    List<Map<String, dynamic>> oku(String key) {
      try {
        return (jsonDecode(p.getString(key) ?? '[]') as List)
            .map((e) => Map<String, dynamic>.from(e as Map)).toList();
      } catch (_) { return []; }
    }
    if (!mounted) return;
    setState(() {
      _ogrenciler = oku(_ogrenciAnahtar);
      _sinavlar = oku(_sinavAnahtar);
      _yukleniyor = false;
    });
  }

  Future<void> _sinavBaslat() async {
    final tum = await QuranVeri.tumAyetler();
    if (!mounted || tum.length < 4) return;
    final rastgele = Random();
    final secilen = List<Ayet>.from(tum)..shuffle(rastgele);
    final sorular = secilen.take(10).toList();
    final ogrenci = await showDialog<String?>(
      context: context,
      builder: (c) {
        String secim = '';
        return StatefulBuilder(builder: (c, yenile) => AlertDialog(
          title: const Text('Sınavı başlat'),
          content: DropdownButtonFormField<String>(
            value: secim,
            decoration: const InputDecoration(labelText: 'Öğrenci (isteğe bağlı)'),
            items: [const DropdownMenuItem(value: '', child: Text('Kişisel çalışma')),
              ..._ogrenciler.map((o) => o['ad'] as String? ?? '').toSet().map((ad) => DropdownMenuItem(value: ad, child: Text(ad)))],
            onChanged: (v) => yenile(() => secim = v ?? ''),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(c, null), child: const Text('Vazgeç')),
            FilledButton(onPressed: () => Navigator.pop(c, secim), child: const Text('Devam et'))],
        ));
      },
    );
    if (!mounted) return;
    if (ogrenci == null) return; // Vazgeçildi.
    final ogrenciAdi = ogrenci; // Boş değer kişisel çalışmadır.
    final sonuc = await Navigator.of(context).push<int>(MaterialPageRoute(
      builder: (_) => _SinavSayfasi(sorular: sorular, tumAyetler: tum),
    ));
    if (sonuc == null) return;
    final kayit = <String, dynamic>{
      'tarih': DateTime.now().toIso8601String(),
      'dogru': sonuc,
      'toplam': sorular.length,
      'ogrenci': ogrenciAdi,
      'yuzde': (sonuc * 100 / sorular.length).round(),
    };
    final p = await SharedPreferences.getInstance();
    _sinavlar.insert(0, kayit);
    await p.setString(_sinavAnahtar, jsonEncode(_sinavlar));
    if (ogrenciAdi.isNotEmpty) {
      final i = _ogrenciler.indexWhere((o) => o['ad'] == ogrenciAdi);
      if (i >= 0) {
        _ogrenciler[i]['sonSinav'] = kayit['yuzde'];
        _ogrenciler[i]['sonSinavTarihi'] = kayit['tarih'];
        await p.setString(_ogrenciAnahtar, jsonEncode(_ogrenciler));
      }
    }
    if (mounted) {
      await _yenile();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Sınav tamamlandı: $sonuc/${sorular.length} doğru.')));
    }
  }

  Future<void> _yedekOlustur() async {
    final p = await SharedPreferences.getInstance();
    final veri = <String, dynamic>{'uygulama': 'Hafızlık', 'surum': 1,
      'olusturma': DateTime.now().toIso8601String(), 'veriler': <String, dynamic>{}};
    final kayitlar = veri['veriler'] as Map<String, dynamic>;
    for (final key in p.getKeys()) {
      final value = p.get(key);
      if (value is String || value is bool || value is int || value is double || value is List<String>) {
        kayitlar[key] = value;
      }
    }
    final metin = const JsonEncoder.withIndent('  ').convert(veri);
    await showDialog<void>(context: context, builder: (c) {
      final controller = TextEditingController(text: metin);
      return AlertDialog(title: const Text('Yedeğiniz hazır'), content: SizedBox(width: 520,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Bu metni kopyalayıp güvenli bir yerde saklayın. Başka telefonda “Yedeği içe aktar” ile kullanabilirsiniz.'),
          const SizedBox(height: 10),
          SizedBox(height: 260, child: TextField(controller: controller, readOnly: true, maxLines: null, expands: true, decoration: const InputDecoration(border: OutlineInputBorder()))),
        ])), actions: [TextButton(onPressed: () async { await Clipboard.setData(ClipboardData(text: metin)); if (c.mounted) Navigator.pop(c); if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Yedek panoya kopyalandı.'))); }, child: const Text('Kopyala')), TextButton(onPressed: () => Navigator.pop(c), child: const Text('Kapat'))]);
    });
  }

  Future<void> _yedekIceAktar() async {
    final controller = TextEditingController();
    final onay = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('Yedeği içe aktar'),
      content: SizedBox(width: 520, child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Daha önce oluşturduğunuz yedek metnini buraya yapıştırın. Aynı anahtarlardaki mevcut veriler yedekteki verilerle değiştirilir.'),
        const SizedBox(height: 10),
        SizedBox(height: 240, child: TextField(controller: controller, maxLines: null, expands: true, decoration: const InputDecoration(hintText: 'Yedek JSON metni', border: OutlineInputBorder()))),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('İçe aktar'))],
    ));
    if (onay != true) return;
    try {
      final root = jsonDecode(controller.text) as Map<String, dynamic>;
      if (root['uygulama'] != 'Hafızlık' || root['veriler'] is! Map) throw const FormatException();
      final p = await SharedPreferences.getInstance();
      final veriler = Map<String, dynamic>.from(root['veriler'] as Map);
      for (final e in veriler.entries) {
        final v = e.value;
        if (v is String) { await p.setString(e.key, v); }
        else if (v is bool) { await p.setBool(e.key, v); }
        else if (v is int) { await p.setInt(e.key, v); }
        else if (v is double) { await p.setDouble(e.key, v); }
        else if (v is List) { await p.setStringList(e.key, v.cast<String>()); }
      }
      await _yenile();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Yedek başarıyla içe aktarıldı.')));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Yedek okunamadı. Metnin eksiksiz olduğundan emin olun.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_yukleniyor) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    Widget baslik(String s) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
        child: Text(s, style: t.titleMedium));
    return Scaffold(
      appBar: AppBar(title: const Text('Sınav ve Raporlar')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          AppCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Ayet numarası sınavı', style: t.titleLarge),
                const SizedBox(height: 4),
                const Text('Rastgele 10 ayetin numarasını bulun.'),
                const SizedBox(height: 16),
                FilledButton(
                    onPressed: _sinavBaslat, child: const Text('Sınavı başlat')),
              ],
            ),
          ),
          baslik('Sonuçlar'),
          if (_sinavlar.isEmpty)
            const AppCard(child: Text('Henüz sınav çözmediniz.'))
          else
            ListeKarti(children: [
              for (final s in _sinavlar.take(30))
                ListTile(
                  title: Text((s['ogrenci'] as String? ?? '').isEmpty
                      ? 'Kişisel çalışma'
                      : '${s['ogrenci']}'),
                  subtitle: Text('${_tarih(s['tarih'] as String?)} · '
                      '${s['dogru'] ?? 0} / ${s['toplam'] ?? 10} doğru'),
                  trailing: Text('%${s['yuzde'] ?? 0}',
                      style: t.titleLarge?.copyWith(color: cs.primary)),
                ),
            ]),
          if (_ogrenciler.isNotEmpty) ...[
            baslik('Öğrenciler'),
            ListeKarti(children: [
              for (final o in _ogrenciler)
                ListTile(
                  leading: NumaraRozeti('${o['sayfa'] ?? 1}'),
                  title: Text(o['ad'] as String? ?? 'Öğrenci',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                      '${_sinavlar.where((s) => s['ogrenci'] == o['ad']).length} sınav'
                      '${(o['not'] as String? ?? '').isEmpty ? '' : '\n${o['not']}'}'),
                  trailing: o['sonSinav'] == null
                      ? null
                      : Text('%${o['sonSinav']}',
                          style: t.titleLarge?.copyWith(color: cs.primary)),
                ),
            ]),
          ],
          baslik('Yedek'),
          ListeKarti(children: [
            ListTile(
              leading: const SimgeRozeti(Icons.save_alt_rounded),
              title: const Text('Yedek oluştur'),
              subtitle: const Text('Bütün kayıtlarınızı metin olarak kopyalar'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _yedekOlustur,
            ),
            ListTile(
              leading: const SimgeRozeti(Icons.settings_backup_restore_rounded),
              title: const Text('Yedeği geri yükle'),
              subtitle: const Text('Kopyaladığınız metni yapıştırın'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _yedekIceAktar,
            ),
          ]),
          const DipNot('Yeni telefona geçerken yedeği oluşturup kendinize '
              'gönderin, diğer telefonda geri yükleyin.'),
        ],
      ),
    );
  }

  String _tarih(String? s) { final d = DateTime.tryParse(s ?? ''); if (d == null) return 'Tarih yok'; return '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}'; }
}

class _SinavSayfasi extends StatefulWidget {
  final List<Ayet> sorular;
  final List<Ayet> tumAyetler;
  const _SinavSayfasi({required this.sorular, required this.tumAyetler});
  @override
  State<_SinavSayfasi> createState() => _SinavSayfasiState();
}

class _SinavSayfasiState extends State<_SinavSayfasi> {
  final Map<int, int> _cevaplar = {};
  int _soru = 0;
  late final List<List<int>> _secenekler;

  @override
  void initState() {
    super.initState();
    final r = Random();
    _secenekler = widget.sorular.map((a) {
      final set = <int>{a.numara};
      final ayniSure = widget.tumAyetler.where((x) => x.sure == a.sure).map((x) => x.numara).toSet().toList()..shuffle(r);
      for (final n in ayniSure) {
        if (set.length == 4) break;
        set.add(n);
      }
      while (set.length < 4) {
        set.add(1 + r.nextInt(9));
      }
      final l = set.toList()..shuffle(r);
      return l;
    }).toList();
  }

  bool _bitti = false;
  int get _dogru => _cevaplar.entries
      .where((e) => e.value == widget.sorular[e.key].numara)
      .length;

  @override
  Widget build(BuildContext context) {
    final toplam = widget.sorular.length;
    if (_bitti) {
      // Geri tuşuyla çıkılsa da sonuç kaydedilir.
      return PopScope(
        canPop: false,
        onPopInvoked: (c) {
          if (!c) Navigator.pop(context, _dogru);
        },
        child: Scaffold(
          appBar: AppBar(title: const Text('Sınav sonucu')),
          body: SinavSonucu(
            dogru: _dogru,
            toplam: toplam,
            tekrarYazisi: 'Kaydet ve kapat',
            onTekrar: () => Navigator.pop(context, _dogru),
          ),
        ),
      );
    }
    final a = widget.sorular[_soru];
    final secim = _cevaplar[_soru];
    return Scaffold(
      appBar: AppBar(title: const Text('Ayet numarası sınavı')),
      body: SinavDuzeni(
        key: ValueKey(_soru),
        soruNo: _soru + 1,
        toplam: toplam,
        dogru: _dogru,
        yanlis: _cevaplar.length - _dogru,
        soru: '${sureler[a.sure - 1].trAd} suresinin kaçıncı ayeti?',
        govde: AyetKutusu(a.metin),
        secenekler: [
          for (final n in _secenekler[_soru])
            SecenekKarti(
              metin: '$n. ayet',
              durum: secim == null
                  ? SecenekDurumu.acik
                  : n == a.numara
                      ? SecenekDurumu.dogru
                      : n == secim
                          ? SecenekDurumu.yanlis
                          : SecenekDurumu.diger,
              onTap: () => setState(() => _cevaplar[_soru] = n),
            ),
        ],
        devamYazisi: _soru == toplam - 1 ? 'Sonucu gör' : 'Sonraki soru',
        onDevam: secim == null
            ? null
            : () => setState(
                () => _soru == toplam - 1 ? _bitti = true : _soru++),
      ),
    );
  }
}
