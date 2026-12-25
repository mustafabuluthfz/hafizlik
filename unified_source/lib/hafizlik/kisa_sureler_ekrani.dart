import 'dart:async';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../bulmaca/sureler.dart';
import '../hafizlik/quran_veri.dart';
import '../ortak/bilesenler.dart';
import '../ortak/mushaf.dart';
import '../ses/okuyucu.dart';
import '../ses/sayfa_oynatici.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Namazda sık okunan kısa sureleri cihazdaki Kur'an metninden listeler.
class KisaSurelerEkrani extends StatefulWidget {
  const KisaSurelerEkrani({super.key});
  @override
  State<KisaSurelerEkrani> createState() => _KisaSurelerEkraniState();
}

class _KisaSurelerEkraniState extends State<KisaSurelerEkrani> {
  static const List<int> _sureNo = [1, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111, 112, 113, 114];
  final _oynatici = SayfaOynatici();
  int _okuyucu = 0;
  int? _calanSure;
  bool _yukleniyor = false;
  StreamSubscription<PlayerState>? _durumAboneligi;

  @override
  void initState() { super.initState(); _okuyucuyuYukle(); }
  Future<void> _okuyucuyuYukle() async {
    final p = await SharedPreferences.getInstance();
    if (mounted) setState(() => _okuyucu = (p.getInt('okuyucu_dizin') ?? 0).clamp(0, okuyucular.length - 1).toInt());
  }
  @override
  void dispose() { _durumAboneligi?.cancel(); _oynatici.kapat(); super.dispose(); }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _durumAboneligi ??= _oynatici.durum.listen((d) {
      // Sure bitince düğme yeniden "dinle" olur.
      if (d.processingState == ProcessingState.completed && mounted) {
        setState(() => _calanSure = null);
      }
    });
  }

  Future<void> _dinle(int no) async {
    if (_yukleniyor) return;
    if (_calanSure == no) {
      await _oynatici.durdur();
      if (mounted) setState(() => _calanSure = null);
      return;
    }
    setState(() { _yukleniyor = true; _calanSure = no; });
    try {
      final ayetler = await QuranVeri.tumAyetler();
      final secilen = ayetler.where((a) => a.sure == no).toList();
      await _oynatici.cal(secilen, okuyucular[_okuyucu]);
    } catch (_) {
      if (mounted) setState(() => _calanSure = null);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ses başlatılamadı. İnternet bağlantısını veya okuyucuyu kontrol edin.')));
    } finally { if (mounted) setState(() => _yukleniyor = false); }
  }

  void _oku(SureBilgi s, List<Ayet> ayetler) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (c) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: .7,
          maxChildSize: .95,
          builder: (_, sc) => ListView(
            controller: sc,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              MushafSayfaGorunumu(ayetler: ayetler),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(c);
                  if (_calanSure != s.no) _dinle(s.no);
                },
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Sureyi dinle'),
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final liste = sureler.where((s) => _sureNo.contains(s.no)).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Kısa Sureler')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          ListeKarti(children: [
            for (final s in liste)
              ListTile(
                leading: NumaraRozeti('${s.no}', dolu: _calanSure == s.no),
                title: Text(s.trAd,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${s.trAnlam} · ${s.ayetSayisi} ayet'),
                trailing: _yukleniyor && _calanSure == s.no
                    ? const SizedBox(
                        width: 48,
                        height: 48,
                        child: Padding(
                            padding: EdgeInsets.all(14),
                            child: CircularProgressIndicator(strokeWidth: 2)))
                    : IconButton(
                        tooltip: _calanSure == s.no ? 'Durdur' : 'Dinle',
                        icon: Icon(_calanSure == s.no
                            ? Icons.stop_circle_rounded
                            : Icons.play_circle_outline_rounded),
                        iconSize: 28,
                        onPressed: () => _dinle(s.no),
                      ),
                onTap: () async {
                  final a = (await QuranVeri.tumAyetler())
                      .where((a) => a.sure == s.no)
                      .toList();
                  if (mounted && a.isNotEmpty) _oku(s, a);
                },
              ),
          ]),
          const DipNot('Metni görmek için sureye dokunun. İndirilmemiş '
              'sureler internetten dinlenir.'),
        ],
      ),
    );
  }
}
