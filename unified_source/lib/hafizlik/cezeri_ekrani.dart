import 'package:flutter/material.dart';
import '../ortak/bilesenler.dart';
import '../ortak/mushaf.dart';
import 'cezeri_meal.dart';
import 'cezeri_mukaddime.dart';

class CezeriEkrani extends StatefulWidget {
  const CezeriEkrani({super.key});
  @override
  State<CezeriEkrani> createState() => _CezeriEkraniState();
}

class _CezeriEkraniState extends State<CezeriEkrani> {
  bool _turkceGoster = true;

  Widget _beyit(CezeriBeyit b, String meal) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AyetKutusu('${b.birinci}\n${b.ikinci}',
                boyut: 23, alt: b.ekBeyit ? 'Ek beyit' : null),
            if (_turkceGoster)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(meal,
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, height: 1.5)),
                    const SizedBox(height: 4),
                    Text(b.turkce, style: const TextStyle(height: 1.5)),
                  ],
                ),
              ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Cezerî Mukaddime')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Card(
              clipBehavior: Clip.antiAlias,
              child: SwitchListTile(
                title: const Text('Türkçe meal ve açıklama'),
                value: _turkceGoster,
                onChanged: (v) => setState(() => _turkceGoster = v),
              ),
            ),
            const SizedBox(height: 12),
            ListeKarti(children: [
              for (var bi = 0; bi < cezeriBablar.length; bi++)
                ExpansionTile(
                  shape: const Border(),
                  title: Text(cezeriBablar[bi].turkceAd,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(cezeriBablar[bi].ad,
                      style: const TextStyle(
                          fontFamily: kMushafFontu, fontSize: 19)),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  children: [
                    for (var k = 0; k < cezeriBablar[bi].beyitler.length; k++)
                      _beyit(cezeriBablar[bi].beyitler[k], cezeriMealler[bi][k]),
                  ],
                ),
            ]),
            const DipNot('Muhammed b. el-Cezerî’nin tecvid manzumesi. Meal ve '
                'açıklamalar öğretim amaçlıdır; okuyuşu hocanızla teyit edin.'),
          ],
        ),
      );
}
