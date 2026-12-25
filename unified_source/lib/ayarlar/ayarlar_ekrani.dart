import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ortak/bilesenler.dart';
import '../ortak/tema.dart';
import '../ortak/uygulama.dart';
import '../hafizlik/egitim_araclari_ekrani.dart';
import '../namaz/namaz_ekrani.dart';
import '../ses/okuyucu.dart';
import '../ses/ses_kutuphanesi_ekrani.dart';
import 'widget_ekrani.dart';

class AyarlarEkrani extends StatefulWidget {
  const AyarlarEkrani({super.key});
  @override
  State<AyarlarEkrani> createState() => _AyarlarEkraniState();
}

class _AyarlarEkraniState extends State<AyarlarEkrani> {
  int _okuyucuDizin = 0;
  @override
  void initState() { super.initState(); _yukle(); }
  Future<void> _yukle() async {
    final p = await SharedPreferences.getInstance();
    if (mounted) setState(() => _okuyucuDizin = (p.getInt('okuyucu_dizin') ?? 0).clamp(0, okuyucular.length - 1).toInt());
  }

  Future<void> _verileriSil(BuildContext context) async {
    final onay = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('Veriler silinsin mi?'),
      content: const Text('Okuma geçmişiniz, seriniz, yer imleriniz, notlarınız, ders sonuçlarınız ve zikir sayaçlarınız silinir. Bu işlem geri alınamaz.'),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sil'))],
    ));
    if (onay != true) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    kTemaModu.value = ThemeMode.system;
    kMushafKagitRengi.value = const Color(0xFFFBF6E9);
    kMushafYaziBoyutu.value = 26;
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Veriler silindi. Görünüm tercihleri varsayılana döndü.')));
  }

  Future<void> _okuyucuSec(int? index) async {
    if (index == null) return;
    final p = await SharedPreferences.getInstance();
    await p.setInt('okuyucu_dizin', index);
    if (mounted) setState(() => _okuyucuDizin = index);
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${okuyucular[index].ad} varsayılan okuyucu seçildi.')));
  }

  Future<void> _temaSec(ThemeMode mod) async {
    kTemaModu.value = mod;
    final p = await SharedPreferences.getInstance();
    await p.setInt('tema', mod.index);
  }

  Future<void> _kagitSec(Color renk) async {
    kMushafKagitRengi.value = renk;
    final p = await SharedPreferences.getInstance();
    await p.setInt('mushaf_kagit', renk.value);
  }

  Future<void> _yaziBoyutu(double boyut) async {
    kMushafYaziBoyutu.value = boyut;
    final p = await SharedPreferences.getInstance();
    await p.setDouble('mushaf_yazi_boyutu', boyut);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    Widget baslik(String s) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
        child: Text(s, style: t.titleMedium));
    return Scaffold(
      appBar: AppBar(title: const Text('Ayarlar')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text('Tema', style: t.titleMedium),
          const SizedBox(height: 8),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: kTemaModu,
            builder: (context, mod, _) => SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: ThemeMode.system, label: Text('Sistem')),
                ButtonSegment(value: ThemeMode.light, label: Text('Açık')),
                ButtonSegment(value: ThemeMode.dark, label: Text('Koyu')),
              ],
              selected: {mod},
              onSelectionChanged: (s) => _temaSec(s.first),
            ),
          ),
          baslik('Mushaf görünümü'),
          ValueListenableBuilder<double>(
            valueListenable: kMushafYaziBoyutu,
            builder: (context, boyut, _) => Column(children: [
              AyetKutusu('بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ', boyut: boyut),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Yazı boyutu'),
                      Slider(
                        min: 20,
                        max: 40,
                        divisions: 10,
                        label: '${boyut.round()}',
                        value: boyut.clamp(20, 40).toDouble(),
                        onChanged: _yaziBoyutu,
                      ),
                      const SizedBox(height: 4),
                      const Text('Sayfa rengi'),
                      const SizedBox(height: 8),
                      ValueListenableBuilder<Color>(
                        valueListenable: kMushafKagitRengi,
                        builder: (context, secili, _) =>
                            Wrap(spacing: 4, runSpacing: 4, children: [
                          for (var i = 0; i < kKagitPaleti.length; i++)
                            _renkSecenegi(i, secili.value == kKagitPaleti[i].value),
                        ]),
                      ),
                    ],
                  ),
                ),
              ),
            ]),
          ),
          baslik('Dinleme'),
          ListeKarti(children: [
            ListTile(
              leading: const SimgeRozeti(Icons.record_voice_over_rounded),
              title: const Text('Okuyucu'),
              subtitle: Text(okuyucular[_okuyucuDizin].tamEtiket),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _okuyucuListesi,
            ),
            ListTile(
              leading: const SimgeRozeti(Icons.download_rounded),
              title: const Text('İndirilen sesler'),
              subtitle: const Text('İnternetsiz dinlemek için sure indirin'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const SesKutuphanesiEkrani())),
            ),
          ]),
          baslik('Uygulama'),
          ListeKarti(children: [
            ListTile(
              leading: const SimgeRozeti(Icons.widgets_outlined),
              title: const Text('Ana ekran widget’ları'),
              subtitle: const Text('Ders, namaz vakti ve kaldığınız sayfa'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const WidgetEkrani())),
            ),
            ListTile(
              leading: const SimgeRozeti(Icons.notifications_outlined),
              title: const Text('Hatırlatmalar'),
              subtitle: const Text('Namaz vakti ve günlük ezber'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const NamazEkrani())),
            ),
            ListTile(
              leading: const SimgeRozeti(Icons.save_alt_rounded),
              title: const Text('Yedekle ve geri yükle'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const EgitimAraclariEkrani())),
            ),
            ListTile(
              leading: const SimgeRozeti(Icons.description_outlined),
              title: const Text('Açık kaynak lisansları'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'Mushaf Yoldaşım',
                  applicationVersion: kSurum),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline_rounded, color: cs.error),
              title: Text('Verileri sıfırla', style: TextStyle(color: cs.error)),
              subtitle: const Text('Seri, yer imi, not, zikir ve hatim silinir'),
              onTap: () => _verileriSil(context),
            ),
          ]),
          const DipNot('Mushaf Yoldaşım $kSurum\n'
              'Kayıtlarınız ve sesiniz yalnızca bu telefonda tutulur.'
              '\nKur\'an metni: Tanzil Projesi (tanzil.net)'),
        ],
      ),
    );
  }

  Widget _renkSecenegi(int i, bool secili) {
    final cs = Theme.of(context).colorScheme;
    final renk = kKagitPaleti[i];
    return Semantics(
      button: true,
      selected: secili,
      label: kKagitAdlari[i],
      child: InkWell(
        onTap: () => _kagitSec(renk),
        customBorder: const CircleBorder(),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: renk,
              shape: BoxShape.circle,
              border: Border.all(
                  color: secili ? cs.primary : cs.outlineVariant,
                  width: secili ? 3 : 1),
            ),
            child: secili
                ? Icon(Icons.check_rounded,
                    size: 20,
                    color: renk.computeLuminance() < .35
                        ? Colors.white
                        : Colors.black87)
                : null,
          ),
        ),
      ),
    );
  }

  Future<void> _okuyucuListesi() async {
    final i = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .7,
        maxChildSize: .95,
        builder: (_, sc) => ListView(
          controller: sc,
          children: [
            for (var i = 0; i < okuyucular.length; i++)
              ListTile(
                title: Text(okuyucular[i].ad),
                trailing: i == _okuyucuDizin
                    ? Icon(Icons.check_rounded,
                        color: Theme.of(c).colorScheme.primary)
                    : null,
                onTap: () => Navigator.pop(c, i),
              ),
          ],
        ),
      ),
    );
    await _okuyucuSec(i);
  }
}
