import 'package:flutter/material.dart';

import '../ortak/bilesenler.dart';
import '../ortak/uygulama.dart';
import '../bulmaca/sureler.dart';
import '../hafizlik/quran_veri.dart';
import '../kuran/kuran_okuma_ekrani.dart';
import '../ortak/mushaf.dart';
import '../ortak/tema.dart';
import '../ortak/ikonlar.dart';

/// 114 surenin listesi. Bir surenin üstüne dokununca Kur'an ekranında ilk sayfasından açılır.
class SureListesiEkrani extends StatefulWidget {
  const SureListesiEkrani({super.key});

  @override
  State<SureListesiEkrani> createState() => _SureListesiEkraniState();
}

class _SureListesiEkraniState extends State<SureListesiEkrani> {
  String _ara = '';

  Future<void> _ac(int no) async {
    final sayfa = await QuranVeri.sureninIlkSayfasi(no);
    if (!mounted) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => KuranOkumaEkrani(baslangicSayfa: sayfa),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final q = aramaMetni(_ara);
    final liste = sureler
        .where((s) =>
            q.isEmpty ||
            aramaMetni(s.trAd).contains(q) ||
            aramaMetni(s.okunus).contains(q) ||
            '${s.no}'.contains(q))
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Sureler')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: TextField(
            onChanged: (v) => setState(() => _ara = v.trim()),
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              hintText: 'Sure adı veya numarası',
              prefixIcon: Icon(AppIkonlari.arama),
            ),
          ),
        ),
        Expanded(
          child: liste.isEmpty
              ? const BosDurum(
                  ikon: AppIkonlari.arama, baslik: 'Bu isimde sure bulunamadı')
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: liste.length,
                  itemBuilder: (context, i) {
                    final s = liste[i];
                    return ListeKartiSatiri(
                      sira: i,
                      toplam: liste.length,
                      child: ListTile(
                        onTap: () => _ac(s.no),
                        leading: NumaraRozeti('${s.no}'),
                        title: Text(s.trAd,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('${s.trAnlam} · ${s.ayetSayisi} ayet'),
                        trailing: Text(
                          s.ad,
                          textDirection: TextDirection.rtl,
                          style: TextStyle(
                              fontFamily: kMushafFontu,
                              fontSize: 22,
                              color: Theme.of(context).colorScheme.primary),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}
