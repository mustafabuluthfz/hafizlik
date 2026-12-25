import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ortak/mushaf.dart';

class Zikir {
  final String ad;
  final String arapca;
  final int hedef; // 0 = serbest

  const Zikir(this.ad, this.arapca, this.hedef);
}

const List<Zikir> zikirler = [
  Zikir('Sübhanallah', 'سُبْحَانَ اللَّهِ', 33),
  Zikir('Elhamdülillah', 'الْحَمْدُ لِلَّهِ', 33),
  Zikir('Allahu Ekber', 'اللَّهُ أَكْبَرُ', 34),
  Zikir('La ilahe illallah', 'لَا إِلَٰهَ إِلَّا اللَّهُ', 100),
  Zikir('Estağfirullah', 'أَسْتَغْفِرُ اللَّهَ', 100),
  Zikir('Salavat', 'اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ', 100),
  Zikir('Serbest', '', 0),
];

class ZikirmatikEkrani extends StatefulWidget {
  const ZikirmatikEkrani({super.key});

  @override
  State<ZikirmatikEkrani> createState() => _ZikirmatikEkraniState();
}

class _ZikirmatikEkraniState extends State<ZikirmatikEkrani> {
  static const String _anahtar = 'zikir_sayac';
  int _secili = 0;
  Map<String, int> _sayaclar = {};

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
      _sayaclar = kayit == null
          ? {}
          : (jsonDecode(kayit) as Map<String, dynamic>)
              .map((k, v) => MapEntry(k, v as int));
    });
  }

  Future<void> _kaydet() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_anahtar, jsonEncode(_sayaclar));
  }

  Zikir get _zikir => zikirler[_secili];
  int get _sayi => _sayaclar[_zikir.ad] ?? 0;

  Future<void> _artir() async {
    final yeni = _sayi + 1;
    setState(() => _sayaclar[_zikir.ad] = yeni);
    // Hedef dolunca telefon belirgin biçimde titrer.
    _zikir.hedef > 0 && yeni % _zikir.hedef == 0
        ? HapticFeedback.vibrate()
        : HapticFeedback.lightImpact();
    await _kaydet();

  }

  Future<void> _geriAl() async {
    if (_sayi == 0) return;
    setState(() => _sayaclar[_zikir.ad] = _sayi - 1);
    await _kaydet();
  }

  Future<void> _sifirla() async {
    final ad = _zikir.ad, eski = _sayi;
    if (eski == 0) return;
    setState(() => _sayaclar[ad] = 0);
    await _kaydet();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('$ad sayacı sıfırlandı'),
        action: SnackBarAction(
          label: 'Geri al',
          onPressed: () async {
            if (!mounted) return;
            setState(() => _sayaclar[ad] = eski);
            await _kaydet();
          },
        ),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final hedef = _zikir.hedef;
    final tur = hedef == 0 ? 0 : _sayi ~/ hedef;
    // Hedef dolunca halka boşalmasın; dolu görünsün.
    final turIci = hedef == 0
        ? _sayi
        : (_sayi > 0 && _sayi % hedef == 0 ? hedef : _sayi % hedef);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Zikirmatik'),
        actions: [
          IconButton(
              tooltip: 'Bir geri al',
              onPressed: _sayi == 0 ? null : _geriAl,
              icon: const Icon(Icons.undo_rounded)),
          IconButton(
              tooltip: 'Sayacı sıfırla',
              onPressed: _sayi == 0 ? null : _sifirla,
              icon: const Icon(Icons.restart_alt_rounded)),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (var i = 0; i < zikirler.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(zikirler[i].ad),
                      showCheckmark: false,
                      selected: _secili == i,
                      onSelected: (_) => setState(() => _secili = i),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            // Bakmadan da çekilebilsin diye bütün alan sayar.
            child: Semantics(
              button: true,
              label: '${_zikir.ad}, $_sayi. Saymak için dokunun',
              excludeSemantics: true,
              child: InkWell(
                onTap: _artir,
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(children: [
                      if (_zikir.arapca.isNotEmpty)
                        Text(_zikir.arapca,
                            textDirection: TextDirection.rtl,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontFamily: kMushafFontu,
                                fontSize: 34,
                                height: 1.8,
                                color: cs.primary)),
                      const SizedBox(height: 24),
                      SizedBox.square(
                        dimension: 260,
                        child: Stack(alignment: Alignment.center, children: [
                          SizedBox.expand(
                            child: CircularProgressIndicator(
                              value: hedef == 0 ? 0 : turIci / hedef,
                              strokeWidth: 14,
                              strokeCap: StrokeCap.round,
                              backgroundColor: cs.primaryContainer,
                            ),
                          ),
                          Column(mainAxisSize: MainAxisSize.min, children: [
                            Text('$turIci',
                                style: TextStyle(
                                    fontSize: 76,
                                    height: 1.1,
                                    fontWeight: FontWeight.w800,
                                    color: cs.onSurface,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ])),
                            if (hedef > 0)
                              Text('/ $hedef',
                                  style: t.titleMedium?.copyWith(
                                      color: cs.onSurfaceVariant)),
                          ]),
                        ]),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        tur > 0
                            ? '$tur kez tamamlandı · toplam $_sayi'
                            : 'Ekranın herhangi bir yerine dokunun',
                        textAlign: TextAlign.center,
                        style: t.bodyLarge
                            ?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
