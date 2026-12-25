import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../hafizlik/hafizlik_sira.dart';
import '../kuran/kuran_okuma_ekrani.dart';
import '../ortak/bilesenler.dart';
import 'hatim_hesap.dart';

class HatimEkrani extends StatefulWidget {
  const HatimEkrani({super.key});
  @override
  State<HatimEkrani> createState() => _HatimEkraniState();
}

class _HatimEkraniState extends State<HatimEkrani> {
  static const _secenekler = [15, 20, 30, 40, 60];
  bool _yukleniyor = true;
  DateTime? _baslangic;
  int _gun = 30;
  int _tamamlananHatim = 0;
  Set<int> _tamamlananGunler = {};
  int get _sayfaSayisi => HafizlikSira.toplamSayfa;

  @override
  void initState() { super.initState(); _yukle(); }

  Future<void> _yukle() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('hatim_tamam') ?? '[]';
    List<dynamic> liste = [];
    try { liste = jsonDecode(raw) as List<dynamic>; } catch (_) { /* Eski kayıt bozuk olabilir. */ }
    if (!mounted) return;
    setState(() {
      _baslangic = DateTime.tryParse(p.getString('hatim_bas') ?? '');
      _gun = _secenekler.contains(p.getInt('hatim_gun')) ? p.getInt('hatim_gun')! : 30;
      _tamamlananHatim = p.getInt('hatim_sayi') ?? 0;
      _tamamlananGunler = liste.whereType<int>().where((v) => v >= 0 && v < _gun).toSet();
      _yukleniyor = false;
    });
  }

  int get _bugunIndeks {
    if (_baslangic == null) return 0;
    final b = _baslangic!, n = DateTime.now();
    return DateTime.utc(n.year, n.month, n.day)
      .difference(DateTime.utc(b.year, b.month, b.day)).inDays;
  }

  (int, int) _aralik(int i) => HatimHesap.aralik(i, _gun, _sayfaSayisi);
  double get _ilerleme => HatimHesap.ilerleme(_tamamlananGunler, _gun);
  int get _okunanSayfa => [for (final i in _tamamlananGunler) HatimHesap.sayfaSayisi(i, _gun, _sayfaSayisi)]
    .fold<int>(0, (a,b) => a+b);

  Future<void> _baslat({bool yeniHatim = false}) async {
    final p = await SharedPreferences.getInstance();
    final n = DateTime.now();
    if (yeniHatim) await p.setInt('hatim_sayi', _tamamlananHatim + 1);
    await p.setString('hatim_bas', DateTime(n.year, n.month, n.day).toIso8601String());
    await p.setString('hatim_tamam', '[]');
    await _yukle();
  }

  Future<void> _gunSec(int gun) async {
    if (_baslangic != null) return; // Devam eden planın dağılımını değiştirme.
    final p = await SharedPreferences.getInstance();
    await p.setInt('hatim_gun', gun);
    if (mounted) setState(() => _gun = gun);
  }

  Future<void> _gunDurumunuDegistir(int i) async {
    final yeni = {..._tamamlananGunler};
    if (!yeni.add(i)) yeni.remove(i);
    final p = await SharedPreferences.getInstance();
    await p.setString('hatim_tamam', jsonEncode(yeni.toList()..sort()));
    if (mounted) setState(() => _tamamlananGunler = yeni);
  }

  Future<void> _yeniHatimOnayi() async {
    final onay = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text(_ilerleme >= 1 ? 'Yeni hatim başlatılsın mı?' : 'Plan sıfırlansın mı?'),
      content: Text(_ilerleme >= 1
          ? 'Tamamlanan hatim sayınız bir artacak ve yeni plan bugün başlayacak.'
          : 'Mevcut planınızın işaretlenmiş günleri silinecek. Tamamlanmamış hatim sayılmaz.'),
      actions: [TextButton(onPressed: ()=>Navigator.pop(ctx,false),child:const Text('Vazgeç')),
        FilledButton(onPressed: ()=>Navigator.pop(ctx,true),child:const Text('Onayla'))],
    ));
    if (onay == true) await _baslat(yeniHatim: _ilerleme >= 1);
  }

  void _okumayaGit(int i) {
    final (ilk, _) = _aralik(i);
    Navigator.push(context, MaterialPageRoute(builder: (_) => KuranOkumaEkrani(baslangicSayfa: ilk)));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final aktif = _baslangic != null;
    final bugun = _bugunIndeks;
    final bitti = aktif && _ilerleme >= 1;
    final geciken = [
      for (var i = 0; i < _gun && i < bugun; i++)
        if (!_tamamlananGunler.contains(i)) i,
    ].length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hatim Planı'),
        actions: [
          if (aktif && !bitti)
            PopupMenuButton<int>(
              tooltip: 'Plan seçenekleri',
              onSelected: (_) => _yeniHatimOnayi(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 0, child: Text('Planı sıfırla')),
              ],
            ),
        ],
      ),
      body: _yukleniyor
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: aktif
                  ? _planGorunumu(t, cs, bugun, bitti, geciken)
                  : _baslangicGorunumu(t, cs),
            ),
    );
  }

  List<Widget> _baslangicGorunumu(TextTheme t, ColorScheme cs) => [
        Text('Hatmi kaç günde bitirmek istersiniz?', style: t.titleLarge),
        const SizedBox(height: 16),
        ListeKarti(children: [
          for (final g in _secenekler)
            RadioListTile<int>(
              value: g,
              groupValue: _gun,
              title: Text('$g gün'),
              subtitle: Text('Günde yaklaşık ${(_sayfaSayisi / g).ceil()} sayfa'),
              onChanged: (v) => _gunSec(v ?? 30),
            ),
        ]),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => _baslat(),
          style:
              FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          child: const Text('Bugün başla'),
        ),
        if (_tamamlananHatim > 0)
          DipNot('Şimdiye kadar $_tamamlananHatim hatim tamamladınız.'),
      ];

  List<Widget> _planGorunumu(
          TextTheme t, ColorScheme cs, int bugun, bool bitti, int geciken) =>
      [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (bitti) ...[
                  Text('Hatminiz tamamlandı', style: t.titleLarge),
                  const SizedBox(height: 4),
                  Text('Allah kabul etsin. $_gun günlük planı bitirdiniz.'),
                  const SizedBox(height: 16),
                  FilledButton(
                      onPressed: _yeniHatimOnayi,
                      child: const Text('Yeni hatime başla')),
                ] else if (bugun < _gun) ...[
                  Text('Bugün, ${bugun + 1}. gün', style: t.bodyLarge),
                  const SizedBox(height: 2),
                  Text(
                      'Sayfa ${_aralik(bugun).$1} – ${_aralik(bugun).$2}',
                      style: t.headlineSmall),
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _gunDurumunuDegistir(bugun),
                        icon: Icon(_tamamlananGunler.contains(bugun)
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded),
                        label: DugmeYazisi(_tamamlananGunler.contains(bugun)
                            ? 'Okundu'
                            : 'Okudum'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                          onPressed: () => _okumayaGit(bugun),
                          child: const DugmeYazisi('Okumaya git')),
                    ),
                  ]),
                ] else ...[
                  Text('Planın süresi doldu', style: t.titleLarge),
                  const SizedBox(height: 4),
                  const Text('Eksik günleri aşağıdan tamamlayabilirsiniz.'),
                ],
                const Divider(height: 40),
                LinearProgressIndicator(
                    value: _ilerleme,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4)),
                const SizedBox(height: 8),
                Text(
                  '%${(_ilerleme * 100).round()} · $_okunanSayfa / $_sayfaSayisi sayfa'
                  '${geciken > 0 && !bitti ? ' · $geciken gün eksik' : ''}',
                  style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text('Günler', style: t.titleMedium),
        const SizedBox(height: 8),
        ListeKarti(children: [
          for (var i = 0; i < _gun; i++)
            CheckboxListTile(
              value: _tamamlananGunler.contains(i),
              onChanged: (_) => _gunDurumunuDegistir(i),
              title: Text(
                i == bugun ? '${i + 1}. gün, bugün' : '${i + 1}. gün',
                style: TextStyle(
                    fontWeight:
                        i == bugun ? FontWeight.w800 : FontWeight.w500),
              ),
              subtitle: Text('Sayfa ${_aralik(i).$1} – ${_aralik(i).$2}'),
              secondary: IconButton(
                tooltip: 'Bu günün sayfalarını aç',
                icon: const Icon(Icons.menu_book_rounded),
                onPressed: () => _okumayaGit(i),
              ),
            ),
        ]),
        if (_tamamlananHatim > 0)
          DipNot('Şimdiye kadar $_tamamlananHatim hatim tamamladınız.'),
      ];
}
