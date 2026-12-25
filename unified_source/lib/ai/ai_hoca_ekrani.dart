import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ortak/bilesenler.dart';
import 'ai_hoca_servisi.dart';

class AiHocaEkrani extends StatefulWidget {
  final int? sayfa;
  final String? beklenenMetin;
  final String? taninanMetin;

  const AiHocaEkrani({super.key, this.sayfa, this.beklenenMetin, this.taninanMetin});

  @override
  State<AiHocaEkrani> createState() => _AiHocaEkraniState();
}

class _AiHocaEkraniState extends State<AiHocaEkrani> {
  bool _islemde = false;
  String? _sonuc;
  String? _hata;

  bool get _analizModu => widget.beklenenMetin != null && widget.taninanMetin != null;

  @override
  void initState() {
    super.initState();
    if (_analizModu) _analizEt();
  }

  Future<void> _analizEt() async {
    setState(() { _islemde = true; _hata = null; _sonuc = null; });
    try {
      _sonuc = await AiHocaServisi.instance.analizEt(
        sayfa: widget.sayfa ?? 0,
        beklenenMetin: widget.beklenenMetin ?? '',
        taninanMetin: widget.taninanMetin ?? '',
      );
    } catch (e) {
      _hata = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) setState(() => _islemde = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Tekrar önerileri'),
          actions: [
            if (_sonuc != null)
              IconButton(
                tooltip: 'Kopyala',
                icon: const Icon(Icons.copy_rounded),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: _sonuc!));
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Kopyalandı')));
                },
              ),
          ],
        ),
        body: _islemde
            ? const Center(child: CircularProgressIndicator())
            : _hata != null
                ? BosDurum(ikon: Icons.info_outline_rounded, baslik: _hata!)
                : _sonuc == null
                    ? const BosDurum(
                        ikon: Icons.school_outlined,
                        baslik: 'Önce bir ders okuyun')
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        children: [
                          AppCard(
                              padding: const EdgeInsets.all(20),
                              child: SelectableText(_sonuc!,
                                  style: const TextStyle(height: 1.6))),
                        ],
                      ),
      );
}
