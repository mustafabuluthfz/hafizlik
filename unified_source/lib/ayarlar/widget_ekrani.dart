import 'package:flutter/material.dart';

import '../ortak/ana_ekran_widget.dart';
import '../ortak/bilesenler.dart';
import '../ortak/ikonlar.dart';

/// Telefonun ana ekranına eklenebilecek widget'lar.
class WidgetEkrani extends StatelessWidget {
  const WidgetEkrani({super.key});

  static const _turler = [
    ('ders', Icons.mic_rounded, 'Bugünkü ders',
        'Günün sayfası, haftanız ve “Ders dinlet” düğmesi'),
    ('vakit', AppIkonlari.namaz, 'Namaz vakitleri',
        'Günün altı vakti ve sıradakine kalan süre'),
    ('genis', Icons.view_list_rounded, 'Namaz vakitleri, liste',
        'Tarih ve vakitler alt alta, büyük yazıyla'),
    ('kompakt', Icons.timer_outlined, 'Sıradaki vakit',
        'Küçük boy: vaktin adı, saati ve kalan süre'),
    ('kuran', AppIkonlari.kuran, 'Kaldığım yer',
        'Küçük boy: Kur\'an’a son sayfanızdan devam edin'),
  ];

  Future<void> _ekle(BuildContext context, String tur) async {
    await AnaEkranWidget.yenile();
    final oldu = await AnaEkranWidget.ekle(tur);
    if (oldu || !context.mounted) return;
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Elle ekleyin'),
        content: const Text(
            'Telefonunuz buradan eklemeyi desteklemiyor. Ana ekranda boş bir '
            'yere uzun basın, “Widget’lar”ı açın ve listeden Mushaf Yoldaşım’ı '
            'seçin.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Tamam')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Ana ekran widget’ları')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            ListeKarti(children: [
              for (final (tur, ikon, ad, aciklama) in _turler)
                ListTile(
                  leading: SimgeRozeti(ikon),
                  title: Text(ad),
                  subtitle: Text(aciklama),
                  trailing: TextButton(
                    onPressed: () => _ekle(context, tur),
                    child: const Text('Ekle'),
                  ),
                ),
            ]),
            const DipNot('Eklediğiniz widget’a uzun basıp boyutunu '
                'değiştirebilirsiniz; içerik yeni boyuta uyar. Widget’a '
                'dokununca ilgili ekran açılır.'),
          ],
        ),
      );
}
