import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../hafizlik/hafizlik_sira.dart';
import '../ortak/bilesenler.dart';
import '../ortak/ikonlar.dart';

/// Sayfa notları: her sayfaya kısa bir not (hatırlatma, tekrar notu vb.).
class NotlarEkrani extends StatefulWidget {
  const NotlarEkrani({super.key});

  @override
  State<NotlarEkrani> createState() => _NotlarEkraniState();
}

class _NotlarEkraniState extends State<NotlarEkrani> {
  static const String _anahtar = 'sayfa_notlari';
  Map<int, String> _notlar = {};

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    final prefs = await SharedPreferences.getInstance();
    final kayit = prefs.getString(_anahtar);
    if (!mounted) return;
    setState(() {
      _notlar = kayit == null
          ? {}
          : (jsonDecode(kayit) as Map<String, dynamic>)
              .map((k, v) => MapEntry(int.parse(k), v as String));
    });
  }

  Future<void> _kaydet() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _anahtar, jsonEncode(_notlar.map((k, v) => MapEntry('$k', v))));
  }

  Future<void> _duzenle({int? sayfa, String? metin}) async {
    final sayfaKontrol = TextEditingController(text: sayfa?.toString() ?? '');
    final metinKontrol = TextEditingController(text: metin ?? '');
    final sonuc = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(sayfa == null ? 'Yeni not' : 'Notu düzenle'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: sayfaKontrol,
              keyboardType: TextInputType.number,
              enabled: sayfa == null,
              decoration: const InputDecoration(labelText: 'Sayfa (1-604)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: metinKontrol,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Notunuz'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Kaydet')),
        ],
      ),
    );
    if (sonuc != true) return;
    final hedefSayfa = sayfa ?? int.tryParse(sayfaKontrol.text.trim());
    final not = metinKontrol.text.trim();
    if (hedefSayfa == null || hedefSayfa < 1 || hedefSayfa > HafizlikSira.toplamSayfa) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('1 ile 604 arasında bir sayfa yazın.')));
      }
      return;
    }
    setState(() {
      if (not.isEmpty) {
        _notlar.remove(hedefSayfa);
      } else {
        // Aynı sayfaya eklenen yeni not, eskisini silmesin.
        final eski = sayfa == null ? _notlar[hedefSayfa] : null;
        _notlar[hedefSayfa] = eski == null ? not : '$eski\n$not';
      }
    });
    await _kaydet();
  }

  @override
  Widget build(BuildContext context) {
    final sirali = _notlar.keys.toList()..sort();
    return Scaffold(
      appBar: AppBar(title: const Text('Notlarım')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _duzenle(),
        icon: const Icon(Icons.edit_note_rounded),
        label: const Text('Not ekle'),
      ),
      body: sirali.isEmpty
          ? const BosDurum(
              ikon: AppIkonlari.notlar,
              baslik: 'Henüz not yok',
              aciklama:
                  'Takıldığınız yerleri veya hocanızın uyarılarını sayfa sayfa yazın.',
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              itemCount: sirali.length,
              itemBuilder: (context, i) {
                final s = sirali[i];
                return ListeKartiSatiri(
                  sira: i,
                  toplam: sirali.length,
                  child: ListTile(
                    onTap: () => _duzenle(sayfa: s, metin: _notlar[s]),
                    leading: NumaraRozeti('$s'),
                    title: Text(_notlar[s]!,
                        maxLines: 3, overflow: TextOverflow.ellipsis),
                    subtitle: Text('Sayfa $s · ${HafizlikSira.cuzOf(s)}. cüz'),
                    trailing: IconButton(
                      tooltip: 'Notu sil',
                      icon: const Icon(AppIkonlari.sil),
                      onPressed: () async {
                        final eski = _notlar[s]!;
                        setState(() => _notlar.remove(s));
                        await _kaydet();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: const Text('Not silindi'),
                          action: SnackBarAction(
                            label: 'Geri al',
                            onPressed: () async {
                              if (mounted) {
                                setState(() => _notlar[s] = eski);
                                await _kaydet();
                              }
                            },
                          ),
                        ));
                      },
                    ),
                  ),
                );
              },
            ),
    );
  }
}
