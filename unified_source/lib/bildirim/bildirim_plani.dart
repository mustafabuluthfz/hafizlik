import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../namaz/vakit_ayarlari.dart';
import '../namaz/vakit_hesap.dart';
import 'bildirim_servisi.dart';

/// Kayıtlı tercihlere göre bildirimleri yeniden kurar. Her açılışta çalışır;
/// böylece Namaz Vakitleri ekranı açılmasa da plan tazelenir.
Future<void> bildirimleriYenile() async {
  final p = await SharedPreferences.getInstance();
  final namaz = p.getBool('bildirim_namaz') ?? false;
  final hatirlatma = p.getBool('bildirim_hatirlatma') ?? false;
  final liste = <MapEntry<String, DateTime>>[];
  final enlem = p.getDouble('konum_enlem');
  final boylam = p.getDouble('konum_boylam');
  if (namaz && enlem != null && boylam != null) {
    final duzeltme = await VakitAyarlari.yukle();
    final n = DateTime.now();
    for (var g = 0; g < BildirimServisi.planGunu; g++) {
      final gun = DateTime(n.year, n.month, n.day + g);
      liste.addAll(VakitAyarlari.uygula(
        VakitHesap.gunVakitleri(
            gun, enlem, boylam, n.timeZoneOffset.inMinutes / 60.0),
        duzeltme,
      ).entries);
    }
  }
  await BildirimServisi.planla(
    namazVakitleri: liste,
    hatirlatma: hatirlatma
        ? TimeOfDay(
            hour: (p.getInt('hatirlatma_saat') ?? 20).clamp(0, 23).toInt(),
            minute: (p.getInt('hatirlatma_dakika') ?? 0).clamp(0, 59).toInt())
        : null,
  );
}
