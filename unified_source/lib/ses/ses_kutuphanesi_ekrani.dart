import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../bulmaca/sureler.dart';
import '../ortak/bilesenler.dart';
import '../ortak/ikonlar.dart';
import '../ortak/tema.dart';
import 'indirme_yoneticisi.dart';
import 'okuyucu.dart';
import 'turkce_sesli_meal_ekrani.dart';

/// Ses kütüphanesi: okuyucu seçimi, sure bazında indirme, silme ve kullanılan alan.
class SesKutuphanesiEkrani extends StatefulWidget {
  const SesKutuphanesiEkrani({super.key});

  @override
  State<SesKutuphanesiEkrani> createState() => _SesKutuphanesiEkraniState();
}

class _SesKutuphanesiEkraniState extends State<SesKutuphanesiEkrani> {
  bool _yukleniyor = true;
  int _dizin = 0;
  Map<int, bool> _indirildi = {};
  int _boyut = 0;
  final Map<int, double> _ilerleme = {};
  int? _aktifSure;
  bool _iptal = false;

  Okuyucu get _okuyucu => okuyucular[_dizin];

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    setState(() => _yukleniyor = true);
    final prefs = await SharedPreferences.getInstance();
    _dizin = (prefs.getInt('okuyucu_dizin') ?? 0).clamp(0, okuyucular.length - 1);
    final okuyucu = _okuyucu;
    var indirildi = <int, bool>{};
    var boyut = 0;
    try {
      // Sureler birlikte denetlenir; tek tek beklemek listeyi geciktiriyordu.
      final sonuc = await Future.wait([
        for (var s = 1; s <= 114; s++)
          IndirmeYoneticisi.sureIndirildiMi(okuyucu, s),
      ]);
      indirildi = {for (var i = 0; i < 114; i++) i + 1: sonuc[i]};
      boyut = await IndirmeYoneticisi.toplamBoyut();
    } catch (_) {
      // Klasör okunamazsa liste yine açılır, sureler inmemiş görünür.
    }
    if (!mounted) return;
    setState(() {
      _indirildi = indirildi;
      _boyut = boyut;
      _yukleniyor = false;
    });
  }

  Future<void> _okuyucuSec(int dizin) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('okuyucu_dizin', dizin);
    _dizin = dizin;
    await _yukle();
  }

  Future<void> _indir(int sure) async {
    if (_aktifSure != null) return;
    setState(() {
      _aktifSure = sure;
      _ilerleme[sure] = 0;
      _iptal = false;
    });
    try {
      await IndirmeYoneticisi.sureIndir(
        _okuyucu,
        sure,
        ilerleme: (oran) {
          if (mounted) setState(() => _ilerleme[sure] = oran);
        },
        iptalMi: () => _iptal,
      );
      _indirildi[sure] = true;
    } on IptalEdildi {
      // Kullanıcı iptal etti; kısmi dosyalar sonraki denemede atlanır.
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      _ilerleme.remove(sure);
      _aktifSure = null;
      if (mounted) {
        setState(() {});
        _boyut = await IndirmeYoneticisi.toplamBoyut();
        if (mounted) setState(() {});
      }
    }
  }

  Future<void> _tumunuIndir() async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Tüm sureler indirilsin mi?'),
        content: const Text(
            'Tüm Kur\'an sesi yaklaşık birkaç yüz MB yer kaplar ve uzun sürebilir. '
            'Wi-Fi bağlantısında indirmeniz önerilir.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('İndir')),
        ],
      ),
    );
    if (onay != true) return;
    for (var s = 1; s <= 114 && mounted; s++) {
      if (_indirildi[s] == true) continue;
      await _indir(s);
      if (_iptal) break;
    }
  }

  Future<void> _sil(int sure) async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('${sureler[sure - 1].trAd} silinsin mi?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sil')),
        ],
      ),
    );
    if (onay != true) return;
    await IndirmeYoneticisi.sureSil(_okuyucu, sure);
    _indirildi[sure] = false;
    _boyut = await IndirmeYoneticisi.toplamBoyut();
    if (mounted) setState(() {});
  }

  String _mb(int bayt) => '${(bayt / (1024 * 1024)).toStringAsFixed(1)} MB';

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final izinVar = _okuyucu.indirmeIzniVar;
    final indirilen = _indirildi.values.where((v) => v).length;

    return Scaffold(
      appBar: AppBar(title: const Text('Ses kütüphanesi')),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        itemCount: _yukleniyor ? 2 : 115,
        itemBuilder: (context, i) {
          if (i > 0) {
            return _yukleniyor
                ? const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: CircularProgressIndicator()))
                : _sureSatiri(i, izinVar);
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<int>(
                value: _dizin,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Okuyucu'),
                items: [
                  for (var i = 0; i < okuyucular.length; i++)
                    DropdownMenuItem(
                        value: i,
                        child: Text(okuyucular[i].tamEtiket,
                            overflow: TextOverflow.ellipsis)),
                ],
                onChanged: _aktifSure != null || _yukleniyor
                    ? null
                    : (v) => _okuyucuSec(v ?? 0),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('$indirilen / 114 sure telefonda',
                        style: t.titleMedium),
                    const SizedBox(height: 2),
                    Text('Toplam ${_mb(_boyut)} yer kaplıyor',
                        style: t.bodyMedium
                            ?.copyWith(color: cs.onSurfaceVariant)),
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                        value: indirilen / 114,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(3)),
                    const SizedBox(height: 16),
                    if (_aktifSure != null)
                      OutlinedButton(
                        onPressed: () => setState(() => _iptal = true),
                        child: const Text('İndirmeyi durdur'),
                      )
                    else if (indirilen < 114)
                      OutlinedButton.icon(
                        onPressed: !izinVar || _yukleniyor ? null : _tumunuIndir,
                        icon: const Icon(AppIkonlari.indir),
                        label: const Text('Tamamını indir'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ListeKarti(children: [
                ListTile(
                  leading: const SimgeRozeti(Icons.translate_rounded),
                  title: const Text('Türkçe sesli meal'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const TurkceSesliMealEkrani())),
                ),
              ]),
              const SizedBox(height: 16),
              const BolumBasligi('Sureler'),
            ],
          );
        },
      ),
    );
  }

  Widget _sureSatiri(int s, bool izinVar) {
    final sure = sureler[s - 1];
    final indirildi = _indirildi[s] == true;
    final oran = _ilerleme[s];
    return ListeKartiSatiri(
      sira: s - 1,
      toplam: 114,
      child: ListTile(
        leading: NumaraRozeti('$s', dolu: indirildi),
        title: Text(sure.trAd),
        subtitle: oran != null
            ? Padding(
                padding: const EdgeInsets.only(top: 6),
                child: LinearProgressIndicator(value: oran),
              )
            : Text(indirildi
                ? '${sure.ayetSayisi} ayet · indirildi'
                : '${sure.ayetSayisi} ayet'),
        trailing: oran != null
            ? IconButton(
                tooltip: 'İptal',
                onPressed: () => setState(() => _iptal = true),
                icon: const Icon(Icons.close_rounded))
            : indirildi
                ? IconButton(
                    tooltip: 'Telefondan sil',
                    onPressed: () => _sil(s),
                    icon: const Icon(AppIkonlari.sil))
                : IconButton(
                    tooltip: 'İndir',
                    onPressed: !izinVar || _aktifSure != null
                        ? null
                        : () => _indir(s),
                    icon: const Icon(AppIkonlari.indir)),
      ),
    );
  }
}
