import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ortak/bilesenler.dart';
import '../ortak/uygulama.dart';
import '../ortak/mushaf.dart';
import '../ortak/ikonlar.dart';

class EsmaIsmi {
  final int no;
  final String arapca;
  final String okunus;
  final String anlam;

  const EsmaIsmi(this.no, this.arapca, this.okunus, this.anlam);
}

const List<EsmaIsmi> esmaulHusna = [
  EsmaIsmi(1, 'الرَّحْمَنُ', 'Er-Rahman', 'Rahmân · Esirgeyen, çok merhametli'),
  EsmaIsmi(2, 'الرَّحِيمُ', 'Er-Rahim', 'Rahîm · Çok merhametli'),
  EsmaIsmi(3, 'الْمَلِكُ', 'El-Melik', 'Melik · Mülkün sahibi'),
  EsmaIsmi(4, 'الْقُدُّوسُ', 'El-Kuddus', 'Kuddüs · Her türlü noksanlıktan münezzeh'),
  EsmaIsmi(5, 'السَّلَامُ', 'Es-Selam', 'Selam · Esenlik veren'),
  EsmaIsmi(6, 'الْمُؤْمِنُ', 'El-Mü\'min', 'Mü\'min · Güven veren'),
  EsmaIsmi(7, 'الْمُهَيْمِنُ', 'El-Müheymin', 'Müheymin · Koruyup gözeten'),
  EsmaIsmi(8, 'الْعَزِيزُ', 'El-Aziz', 'Aziz · Üstün, güçlü'),
  EsmaIsmi(9, 'الْجَبَّارُ', 'El-Cebbar', 'Cebbar · Dilediğini yapan'),
  EsmaIsmi(10, 'الْمُتَكَبِّرُ', 'El-Mütekebbir', 'Mütekebbir · Büyüklük sahibi'),
  EsmaIsmi(11, 'الْخَالِقُ', 'El-Halık', 'Halık · Yaratan'),
  EsmaIsmi(12, 'الْبَارِئُ', 'El-Bari', 'Bari · Var eden'),
  EsmaIsmi(13, 'الْمُصَوِّرُ', 'El-Musavvir', 'Musavvir · Şekil veren'),
  EsmaIsmi(14, 'الْغَفَّارُ', 'El-Gaffar', 'Gaffar · Çok bağışlayan'),
  EsmaIsmi(15, 'الْقَهَّارُ', 'El-Kahhar', 'Kahhar · Her şeye egemen'),
  EsmaIsmi(16, 'الْوَهَّابُ', 'El-Vehhab', 'Vehhab · Çokça veren'),
  EsmaIsmi(17, 'الرَّزَّاقُ', 'Er-Rezzak', 'Rezzak · Rızık veren'),
  EsmaIsmi(18, 'الْفَتَّاحُ', 'El-Fettah', 'Fettah · Açan, fetheden'),
  EsmaIsmi(19, 'الْعَلِيمُ', 'El-Alim', 'Alim · Her şeyi bilen'),
  EsmaIsmi(20, 'الْقَابِضُ', 'El-Kabız', 'Kabız · Daraltan'),
  EsmaIsmi(21, 'الْبَاسِطُ', 'El-Basıt', 'Basıt · Genişleten'),
  EsmaIsmi(22, 'الْخَافِضُ', 'El-Hafıd', 'Hafıd · Alçaltan'),
  EsmaIsmi(23, 'الرَّافِعُ', 'Er-Rafi', 'Rafi · Yükselten'),
  EsmaIsmi(24, 'الْمُعِزُّ', 'El-Muiz', 'Muiz · Aziz eden'),
  EsmaIsmi(25, 'المُذِلُّ', 'El-Müzil', 'Müzil · Zelil eden'),
  EsmaIsmi(26, 'السَّمِيعُ', 'Es-Semi', 'Semi · Hakkıyla işiten'),
  EsmaIsmi(27, 'الْبَصِيرُ', 'El-Basir', 'Basir · Hakkıyla gören'),
  EsmaIsmi(28, 'الْحَكَمُ', 'El-Hakem', 'Hakem · Hüküm veren'),
  EsmaIsmi(29, 'الْعَدْلُ', 'El-Adl', 'Adl · Adil'),
  EsmaIsmi(30, 'اللَّطِيفُ', 'El-Latif', 'Latif · İnce ve lütufkâr'),
  EsmaIsmi(31, 'الْخَبِيرُ', 'El-Habir', 'Habir · Her şeyden haberdar'),
  EsmaIsmi(32, 'الْحَلِيمُ', 'El-Halim', 'Halim · Yumuşak huylu, sabırlı'),
  EsmaIsmi(33, 'الْعَظِيمُ', 'El-Azim', 'Azim · Yüce'),
  EsmaIsmi(34, 'الْغَفُورُ', 'El-Gafur', 'Gafur · Çok bağışlayan'),
  EsmaIsmi(35, 'الشَّكُورُ', 'Eş-Şekur', 'Şekûr · Az amele çok karşılık veren'),
  EsmaIsmi(36, 'الْعَلِيُّ', 'El-Aliyy', 'Aliyy · Yüce'),
  EsmaIsmi(37, 'الْكَبِيرُ', 'El-Kebir', 'Kebir · Büyük'),
  EsmaIsmi(38, 'الْحَفِيظُ', 'El-Hafiz', 'Hafiz · Koruyan'),
  EsmaIsmi(39, 'الْمُقِيتُ', 'El-Mukit', 'Mukît · Rızık veren, gözeten'),
  EsmaIsmi(40, 'الْحَسِيبُ', 'El-Hasib', 'Hasib · Hesap gören'),
  EsmaIsmi(41, 'الْجَلِيلُ', 'El-Celil', 'Celil · Celâl sahibi'),
  EsmaIsmi(42, 'الْكَرِيمُ', 'El-Kerim', 'Kerim · Cömert'),
  EsmaIsmi(43, 'الرَّقِيبُ', 'Er-Rakib', 'Rakib · Gözetleyen'),
  EsmaIsmi(44, 'الْمُجِيبُ', 'El-Mucib', 'Mucib · Duaları kabul eden'),
  EsmaIsmi(45, 'الْوَاسِعُ', 'El-Vasi', 'Vasi · Geniş ilim ve rahmet sahibi'),
  EsmaIsmi(46, 'الْحَكِيمُ', 'El-Hakim', 'Hakîm · Hikmet sahibi'),
  EsmaIsmi(47, 'الْوَدُودُ', 'El-Vedud', 'Vedûd · Çok seven'),
  EsmaIsmi(48, 'الْمَجِيدُ', 'El-Mecid', 'Mecid · Şanı yüce'),
  EsmaIsmi(49, 'الْبَاعِثُ', 'El-Bais', 'Bais · Dirilten'),
  EsmaIsmi(50, 'الشَّهِيدُ', 'Eş-Şehid', 'Şehid · Her şeye şahit'),
  EsmaIsmi(51, 'الْحَقُّ', 'El-Hakk', 'Hakk · Gerçek'),
  EsmaIsmi(52, 'الْوَكِيلُ', 'El-Vekil', 'Vekil · Güvenilir koruyucu'),
  EsmaIsmi(53, 'الْقَوِيُّ', 'El-Kavi', 'Kavî · Çok güçlü'),
  EsmaIsmi(54, 'الْمَتِينُ', 'El-Metin', 'Metin · Sağlam kuvvet sahibi'),
  EsmaIsmi(55, 'الْوَلِيُّ', 'El-Veliyy', 'Veliyy · Dost, yardımcı'),
  EsmaIsmi(56, 'الْحَمِيدُ', 'El-Hamid', 'Hamîd · Övgüye layık'),
  EsmaIsmi(57, 'الْمُحْصِي', 'El-Muhsi', 'Muhsî · Her şeyi sayan'),
  EsmaIsmi(58, 'الْمُبْدِئُ', 'El-Mübdi', 'Mübdi · Başlatan'),
  EsmaIsmi(59, 'الْمُعِيدُ', 'El-Muid', 'Muîd · Geri döndüren'),
  EsmaIsmi(60, 'الْمُحْيِي', 'El-Muhyi', 'Muhyî · Hayat veren'),
  EsmaIsmi(61, 'الْمُمِيتُ', 'El-Mümit', 'Mümit · Öldüren'),
  EsmaIsmi(62, 'الْحَيُّ', 'El-Hayy', 'Hayy · Diri, canlı'),
  EsmaIsmi(63, 'الْقَيُّومُ', 'El-Kayyum', 'Kayyûm · Her şeyi ayakta tutan'),
  EsmaIsmi(64, 'الْوَاجِدُ', 'El-Vacid', 'Vâcid · Bulan, kaybolmayan'),
  EsmaIsmi(65, 'الْمَاجِدُ', 'El-Macid', 'Macid · Yüce, şerefli'),
  EsmaIsmi(66, 'الْوَاحِدُ', 'El-Vahid', 'Vahid · Bir'),
  EsmaIsmi(67, 'الأَحَدُ', 'El-Ahad', 'Ahad · Tek'),
  EsmaIsmi(68, 'الصَّمَدُ', 'Es-Samed', 'Samed · Her şey ona muhtaç'),
  EsmaIsmi(69, 'الْقَادِرُ', 'El-Kadir', 'Kadir · Gücü yeten'),
  EsmaIsmi(70, 'الْمُقْتَدِرُ', 'El-Muktedir', 'Muktedir · Dilediğini yapan'),
  EsmaIsmi(71, 'الْمُقَدِّمُ', 'El-Mukaddim', 'Mukaddim · Öne alan'),
  EsmaIsmi(72, 'الْمُؤَخِّرُ', 'El-Muahhir', 'Muahhir · Geri bırakan'),
  EsmaIsmi(73, 'الأَوَّلُ', 'El-Evvel', 'Evvel · İlk'),
  EsmaIsmi(74, 'الآخِرُ', 'El-Ahir', 'Âhir · Son'),
  EsmaIsmi(75, 'الظَّاهِرُ', 'Ez-Zahir', 'Zâhir · Açık ve belli'),
  EsmaIsmi(76, 'الْبَاطِنُ', 'El-Batın', 'Bâtın · Gizli'),
  EsmaIsmi(77, 'الْوَالِي', 'El-Vali', 'Vali · Her şeyin yöneticisi'),
  EsmaIsmi(78, 'الْمُتَعَالِي', 'El-Müteali', 'Müteâli · Yüceler yücesi'),
  EsmaIsmi(79, 'الْبَرُّ', 'El-Berr', 'Berr · İyilik eden'),
  EsmaIsmi(80, 'التَّوَّابُ', 'Et-Tevvab', 'Tevvab · Tövbeleri kabul eden'),
  EsmaIsmi(81, 'الْمُنْتَقِمُ', 'El-Müntekim', 'Müntekim · İntikam alan'),
  EsmaIsmi(82, 'العَفُوُّ', 'El-Afüv', 'Afüvv · Affeden'),
  EsmaIsmi(83, 'الرَّءُوفُ', 'Er-Rauf', 'Raûf · Çok şefkatli'),
  EsmaIsmi(84, 'مَالِكُ الْمُلْكِ', 'Malikü\'l-Mülk', 'Mâlikü\'l-Mülk · Mülkün sahibi'),
  EsmaIsmi(85, 'ذُو الْجَلاَلِ وَالإِكْرَامِ', 'Zü\'l-Celali vel-İkram', 'Celâl ve ikram sahibi'),
  EsmaIsmi(86, 'الْمُقْسِطُ', 'El-Muksit', 'Muksit · Adaleti gerçekleştiren'),
  EsmaIsmi(87, 'الْجَامِعُ', 'El-Cami', 'Cami · Toplayan'),
  EsmaIsmi(88, 'الْغَنِيُّ', 'El-Ganiyy', 'Ganiyy · Zengin, ihtiyaçsız'),
  EsmaIsmi(89, 'الْمُغْنِي', 'El-Mugni', 'Mugnî · Zengin eden'),
  EsmaIsmi(90, 'الْمَانِعُ', 'El-Mani', 'Mani · Engelleyen'),
  EsmaIsmi(91, 'الضَّارَّ', 'Ed-Darr', 'Darr · Zarar veren'),
  EsmaIsmi(92, 'النَّافِعُ', 'En-Nafi', 'Nafi · Fayda veren'),
  EsmaIsmi(93, 'النُّورُ', 'En-Nur', 'Nûr · Nur'),
  EsmaIsmi(94, 'الْهَادِي', 'El-Hadi', 'Hadi · Hidayet veren'),
  EsmaIsmi(95, 'الْبَدِيعُ', 'El-Bedi', 'Bedî · Eşsiz yaratan'),
  EsmaIsmi(96, 'الْبَاقِي', 'El-Baki', 'Bâki · Daimi, ebedi'),
  EsmaIsmi(97, 'الْوَارِثُ', 'El-Varis', 'Varis · Mirası devralan'),
  EsmaIsmi(98, 'الرَّشِيدُ', 'Er-Reşid', 'Reşid · Doğru yolu gösteren'),
  EsmaIsmi(99, 'الصَّبُورُ', 'Es-Sabur', 'Sabûr · Çok sabırlı'),
];

class EsmaulHusnaEkrani extends StatefulWidget {
  const EsmaulHusnaEkrani({super.key});
  @override
  State<EsmaulHusnaEkrani> createState() => _EsmaulHusnaEkraniState();
}

class _EsmaulHusnaEkraniState extends State<EsmaulHusnaEkrani> {
  String _ara = '';
  bool _yalnizFavoriler = false;
  final Set<int> _favoriler = {};

  @override
  void initState() { super.initState(); _yukle(); }

  Future<void> _yukle() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() => _favoriler.addAll(
      prefs.getStringList('esma_favoriler')?.map(int.tryParse).whereType<int>() ?? const <int>[]));
  }

  Future<void> _favoriDegistir(EsmaIsmi isim) async {
    setState(() { if (!_favoriler.add(isim.no)) _favoriler.remove(isim.no); });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('esma_favoriler', [for(final n in _favoriler) '$n']);
  }

  void _ayrinti(EsmaIsmi e) {
    showModalBottomSheet<void>(context: context, showDragHandle: true,
      isScrollControlled: true, builder: (ctx) => SafeArea(
        child: Padding(padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${e.no}. isim', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 18),
            Text(e.arapca, textDirection: TextDirection.rtl, textAlign: TextAlign.center,
              style: TextStyle(fontFamily: kMushafFontu, fontSize: 42, color: Theme.of(context).colorScheme.primary)),
            const SizedBox(height: 16),
            Text(e.okunus, style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
            const SizedBox(height: 10),
            Text(e.anlam, style: Theme.of(context).textTheme.bodyLarge, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: FilledButton.tonalIcon(onPressed: () async {
                await Clipboard.setData(ClipboardData(text: '${e.arapca} — ${e.okunus}: ${e.anlam}'));
                if (ctx.mounted) Navigator.pop(ctx);
              }, icon: const Icon(Icons.copy_rounded, size: 18), label: const Text('Kopyala'))),
              const SizedBox(width: 10),
              Expanded(child: OutlinedButton.icon(onPressed: () async {
                await _favoriDegistir(e); if (ctx.mounted) Navigator.pop(ctx);
              }, icon: Icon(_favoriler.contains(e.no) ? Icons.favorite : Icons.favorite_border, size: 18),
                label: Text(_favoriler.contains(e.no) ? 'Kaydedildi' : 'Favorile'))),
            ]),
          ])),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final q = aramaMetni(_ara);
    final liste = esmaulHusna.where((e) =>
      (!_yalnizFavoriler || _favoriler.contains(e.no)) &&
      (q.isEmpty || aramaMetni(e.okunus).contains(q) ||
        aramaMetni(e.anlam).contains(q) || e.arapca.contains(_ara.trim()) || '${e.no}' == q)).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Esmaül Hüsna'),
        actions: [
          IconButton(
            tooltip: _yalnizFavoriler ? 'Tümünü göster' : 'Yalnızca favoriler',
            isSelected: _yalnizFavoriler,
            icon: const Icon(Icons.favorite_border_rounded),
            selectedIcon: const Icon(Icons.favorite_rounded),
            onPressed: () =>
                setState(() => _yalnizFavoriler = !_yalnizFavoriler),
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: TextField(
            onChanged: (v) => setState(() => _ara = v),
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              hintText: 'İsim veya anlam ara',
              prefixIcon: Icon(AppIkonlari.arama),
            ),
          ),
        ),
        Expanded(
          child: liste.isEmpty
              ? BosDurum(
                  ikon: _yalnizFavoriler
                      ? Icons.favorite_border_rounded
                      : AppIkonlari.arama,
                  baslik: _yalnizFavoriler
                      ? 'Henüz favoriniz yok'
                      : 'Eşleşen isim bulunamadı',
                )
              : LayoutBuilder(
                  builder: (context, k) => GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: k.maxWidth > 610 ? 3 : 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      mainAxisExtent: 156 *
                          MediaQuery.textScalerOf(context)
                              .scale(1)
                              .clamp(1.0, 1.6),
                    ),
                    itemCount: liste.length,
                    itemBuilder: (context, i) {
                      final e = liste[i];
                      return Card(
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => _ayrinti(e),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                FittedBox(
                                  child: Text(e.arapca,
                                      textDirection: TextDirection.rtl,
                                      style: TextStyle(
                                          fontFamily: kMushafFontu,
                                          fontSize: 30,
                                          height: 1.7,
                                          color: cs.primary)),
                                ),
                                Text('${e.no}. ${e.okunus}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700)),
                                const SizedBox(height: 2),
                                Text(e.anlam.split(' · ').last,
                                    maxLines: 2,
                                    textAlign: TextAlign.center,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        fontSize: 13,
                                        color: cs.onSurfaceVariant)),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ]),
    );
  }
}
