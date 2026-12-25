import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Tamamlanan bir ders dinletmenin özeti.
class DersKaydi {
  final DateTime tarih;
  final int sayfa;
  final int puan;
  final int okunan;
  final int toplam;
  final int ipucu;

  const DersKaydi({
    required this.tarih,
    required this.sayfa,
    required this.puan,
    required this.okunan,
    required this.toplam,
    this.ipucu = 0,
  });

  Map<String, dynamic> toJson() => {
        't': tarih.toIso8601String(),
        's': sayfa,
        'p': puan,
        'o': okunan,
        'n': toplam,
        'i': ipucu,
      };

  static DersKaydi? oku(dynamic v) {
    if (v is! Map) return null;
    final t = DateTime.tryParse('${v['t']}');
    if (t == null || v['s'] is! int || v['p'] is! int) return null;
    return DersKaydi(
      tarih: t,
      sayfa: v['s'] as int,
      puan: v['p'] as int,
      okunan: v['o'] is int ? v['o'] as int : 0,
      toplam: v['n'] is int ? v['n'] as int : 0,
      ipucu: v['i'] is int ? v['i'] as int : 0,
    );
  }

  static const _anahtar = 'ders_gecmisi_v1';
  static const _enCok = 60;

  /// En yeni kayıt başta.
  static Future<List<DersKaydi>> gecmis() async {
    final p = await SharedPreferences.getInstance();
    try {
      final liste = jsonDecode(p.getString(_anahtar) ?? '[]') as List;
      return liste.map(oku).whereType<DersKaydi>().toList();
    } catch (_) {
      return [];
    }
  }

  static Future<List<DersKaydi>> ekle(DersKaydi k) async {
    final liste = [k, ...await gecmis()].take(_enCok).toList();
    final p = await SharedPreferences.getInstance();
    await p.setString(_anahtar, jsonEncode(liste));
    return liste;
  }
}
