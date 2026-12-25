import 'package:flutter/material.dart';

import 'tema.dart';

/// Ortak kart: tutarlı boşluk, köşe ve dokunma efekti.
class AppCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(kBosluk16),
  });

  @override
  Widget build(BuildContext context) {
    final icerik = Padding(padding: padding, child: child);
    return Card(
      child: onTap == null
          ? icerik
          : InkWell(
              borderRadius: BorderRadius.circular(kYaricap16),
              onTap: onTap,
              child: icerik,
            ),
    );
  }
}

/// Bölüm başlığı: büyük, koyu ve alt boşluklu.
class BolumBasligi extends StatelessWidget {
  final String metin;
  final Widget? sag;

  const BolumBasligi(this.metin, {super.key, this.sag});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: kBosluk12, top: kBosluk8),
      child: Row(
        children: [
          Expanded(
            child: Text(metin, style: Theme.of(context).textTheme.titleMedium),
          ),
          if (sag != null) sag!,
        ],
      ),
    );
  }
}

/// Boş durum: simge, başlık ve açıklama.
class BosDurum extends StatelessWidget {
  final IconData ikon;
  final String baslik;
  final String? aciklama;

  const BosDurum({super.key, required this.ikon, required this.baslik, this.aciklama});

  @override
  Widget build(BuildContext context) {
    final soluk = Theme.of(context).colorScheme.onSurface.withOpacity(0.55);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(kBosluk24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: kAltin.withOpacity(.13), borderRadius: BorderRadius.circular(18)),
              child: Icon(ikon, size: 26, color: kAltin)),
            const SizedBox(height: kBosluk12),
            Text(baslik,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium),
            if (aciklama != null) ...[
              const SizedBox(height: kBosluk8),
              Text(aciklama!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: soluk)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Küçük bilgi rozeti (seri, gün sayısı vb.).
class BilgiRozeti extends StatelessWidget {
  final IconData ikon;
  final String metin;
  final Color renk;

  const BilgiRozeti({super.key, required this.ikon, required this.metin, required this.renk});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: kBosluk12, vertical: 6),
      decoration: BoxDecoration(
        color: renk.withOpacity(0.12),
        borderRadius: BorderRadius.circular(kYaricap20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ikon, size: 16, color: renk),
          const SizedBox(width: kBosluk4),
          Text(metin,
              style: TextStyle(fontSize: 12, color: renk, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// Yan yana dar düğmelerde yazı bölünmez, gerekirse küçülür.
class DugmeYazisi extends StatelessWidget {
  final String metin;
  const DugmeYazisi(this.metin, {super.key});

  @override
  Widget build(BuildContext context) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(metin, maxLines: 1));
}

/// Satırları tek kartta, ince çizgilerle ayrılmış gösterir.
class ListeKarti extends StatelessWidget {
  final List<Widget> children;
  const ListeKarti({super.key, required this.children});

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
            children[i],
          ],
        ]),
      );
}

/// Uzun listelerde [ListeKarti] görünümünü tembel yükleyerek verir.
class ListeKartiSatiri extends StatelessWidget {
  final int sira;
  final int toplam;
  final Widget child;
  const ListeKartiSatiri(
      {super.key, required this.sira, required this.toplam, required this.child});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const r = Radius.circular(19);
    final ilk = sira == 0, son = sira == toplam - 1;
    return Material(
      color: cs.surface,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.vertical(
          top: ilk ? r : Radius.zero, bottom: son ? r : Radius.zero),
      child: Column(children: [
        if (!ilk) const Divider(height: 1, indent: 16, endIndent: 16),
        child,
      ]),
    );
  }
}

/// Satır başındaki sayfa, sure veya sıra numarası.
class NumaraRozeti extends StatelessWidget {
  final String metin;
  final bool dolu;
  const NumaraRozeti(this.metin, {super.key, this.dolu = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: dolu ? cs.primary : cs.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(metin,
          style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: dolu ? cs.onPrimary : cs.onPrimaryContainer)),
    );
  }
}

/// Satır başındaki simge.
class SimgeRozeti extends StatelessWidget {
  final IconData ikon;
  const SimgeRozeti(this.ikon, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
          color: cs.primaryContainer, borderRadius: BorderRadius.circular(12)),
      child: Icon(ikon, size: 21, color: cs.onPrimaryContainer),
    );
  }
}

/// Ekran altındaki küçük açıklama.
class DipNot extends StatelessWidget {
  final String metin;
  const DipNot(this.metin, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
        child: Text(metin,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                height: 1.5,
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );
}

/// Büyük değer ve altında adı.
class Olcum extends StatelessWidget {
  final String deger;
  final String ad;
  const Olcum(this.deger, this.ad, {super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(children: [
      Text(deger,
          style: t.titleLarge
              ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
      const SizedBox(height: 2),
      Text(ad,
          textAlign: TextAlign.center,
          style: t.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant)),
    ]);
  }
}

/// Ölçümleri tek kartta eşit aralıkla dizer.
class OlcumKarti extends StatelessWidget {
  final List<Olcum> children;
  const OlcumKarti({super.key, required this.children});

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final c in children) Expanded(child: c)],
          ),
        ),
      );
}

Color dogruRengi(BuildContext c) =>
    Theme.of(c).brightness == Brightness.dark
        ? const Color(0xFF6FD39B)
        : const Color(0xFF1B7F4B);

/// Kâğıt renginde, okunaklı Arapça metin kutusu.
class AyetKutusu extends StatelessWidget {
  final String metin;
  final String? alt;
  final double boyut;
  const AyetKutusu(this.metin, {super.key, this.alt, this.boyut = 27});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Color>(
        valueListenable: kMushafKagitRengi,
        builder: (context, kagit, _) {
          final yazi = kagit.computeLuminance() < .35
              ? Colors.white70
              : Colors.black87;
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 22, 18, 16),
            decoration: BoxDecoration(
              color: kagit,
              borderRadius: BorderRadius.circular(19),
              border: Border.all(color: kAltin.withOpacity(.6)),
            ),
            child: Column(children: [
              Text(metin,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: boyut,
                      height: 1.95,
                      color: yazi)),
              if (alt != null) ...[
                const SizedBox(height: 8),
                Text(alt!,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: yazi)),
              ],
            ]),
          );
        },
      );
}

enum SecenekDurumu { acik, dogru, yanlis, diger }

/// Sınavlardaki cevap seçeneği.
class SecenekKarti extends StatelessWidget {
  final String metin;
  final String? alt;
  final bool arapca;
  final SecenekDurumu durum;
  final VoidCallback? onTap;

  const SecenekKarti({
    super.key,
    required this.metin,
    required this.durum,
    this.alt,
    this.arapca = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final renk = switch (durum) {
      SecenekDurumu.dogru => dogruRengi(context),
      SecenekDurumu.yanlis => cs.error,
      _ => null,
    };
    final yazi = TextStyle(
      fontFamily: arapca ? 'Amiri' : null,
      fontSize: arapca ? 22 : 16,
      height: arapca ? 1.8 : 1.4,
      fontWeight: arapca ? null : FontWeight.w600,
      color: durum == SecenekDurumu.diger ? cs.onSurfaceVariant : cs.onSurface,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        button: true,
        label: switch (durum) {
          SecenekDurumu.dogru => 'Doğru cevap',
          SecenekDurumu.yanlis => 'Yanlış cevap',
          _ => null,
        },
        child: Material(
          color: renk == null
              ? cs.surface
              : Color.alphaBlend(renk.withOpacity(.12), cs.surface),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
                color: renk ?? cs.outlineVariant, width: renk == null ? 1 : 2),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: durum == SecenekDurumu.acik ? onTap : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(children: [
                  if (renk != null) ...[
                    Icon(
                        durum == SecenekDurumu.dogru
                            ? Icons.check_circle_rounded
                            : Icons.cancel_rounded,
                        color: renk),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: arapca
                          ? CrossAxisAlignment.end
                          : CrossAxisAlignment.start,
                      children: [
                        Text(metin,
                            textDirection: arapca ? TextDirection.rtl : null,
                            style: yazi),
                        if (alt != null)
                          Text(alt!,
                              style: TextStyle(
                                  fontSize: 13, color: cs.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bütün sınavların ortak düzeni: ilerleme, soru, seçenekler, altta devam.
class SinavDuzeni extends StatelessWidget {
  final int soruNo;
  final int toplam;
  final int dogru;
  final int yanlis;
  final String soru;
  final Widget? govde;
  final List<Widget> secenekler;
  final String? sonuc;
  final String devamYazisi;
  final VoidCallback? onDevam;

  const SinavDuzeni({
    super.key,
    required this.soruNo,
    required this.toplam,
    required this.dogru,
    required this.yanlis,
    required this.soru,
    required this.secenekler,
    this.govde,
    this.sonuc,
    this.devamYazisi = 'Sonraki soru',
    this.onDevam,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Column(children: [
          Row(children: [
            Expanded(
                child: Text(toplam > 0 ? 'Soru $soruNo / $toplam' : 'Soru $soruNo',
                    style: t.bodyMedium)),
            Icon(Icons.check_rounded, size: 18, color: dogruRengi(context)),
            Text(' $dogru   ', style: t.bodyMedium),
            Icon(Icons.close_rounded, size: 18, color: cs.error),
            Text(' $yanlis', style: t.bodyMedium),
          ]),
          if (toplam > 0) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(
                value: soruNo / toplam,
                minHeight: 6,
                borderRadius: BorderRadius.circular(3)),
          ],
        ]),
      ),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Text(soru, style: t.titleLarge),
            const SizedBox(height: 12),
            if (govde != null) ...[govde!, const SizedBox(height: 16)],
            ...secenekler,
            if (sonuc != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(sonuc!, style: t.bodyLarge),
              ),
          ],
        ),
      ),
      if (onDevam != null)
        SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: FilledButton(
            onPressed: onDevam,
            style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56)),
            child: Text(devamYazisi),
          ),
        ),
    ]);
  }
}

/// Sınav bitince gösterilen ortak sonuç.
class SinavSonucu extends StatelessWidget {
  final int dogru;
  final int toplam;
  final String tekrarYazisi;
  final VoidCallback onTekrar;
  final String? digerYazisi;
  final VoidCallback? onDiger;

  const SinavSonucu({
    super.key,
    required this.dogru,
    required this.toplam,
    required this.onTekrar,
    this.tekrarYazisi = 'Yeniden çöz',
    this.digerYazisi,
    this.onDiger,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final yuzde = toplam == 0 ? 0 : (dogru * 100 / toplam).round();
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          SizedBox(
            width: 140,
            height: 140,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: yuzde / 100,
                  strokeWidth: 12,
                  strokeCap: StrokeCap.round,
                  backgroundColor: cs.primaryContainer,
                ),
              ),
              Text('%$yuzde', style: t.headlineMedium),
            ]),
          ),
          const SizedBox(height: 24),
          Text(
              yuzde >= 80
                  ? 'Maşallah, çok iyi'
                  : yuzde >= 50
                      ? 'İyi gidiyorsunuz'
                      : 'Biraz daha tekrar edelim',
              textAlign: TextAlign.center,
              style: t.headlineSmall),
          const SizedBox(height: 8),
          Text('$toplam sorudan $dogru doğru', style: t.bodyLarge),
          const SizedBox(height: 32),
          FilledButton(
            onPressed: onTekrar,
            style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56)),
            child: Text(tekrarYazisi),
          ),
          if (onDiger != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: onDiger,
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(56)),
              child: Text(digerYazisi ?? ''),
            ),
          ],
        ]),
      ),
    );
  }
}
