import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../bulmaca/sureler.dart';
import '../hafizlik/hafizlik_sira.dart';
import '../hafizlik/quran_veri.dart';
import '../namaz/vakit_ayarlari.dart';
import '../namaz/vakit_hesap.dart';
import 'ilerleme_depo.dart';

/// Telefonun ana ekranındaki widget'lar. Android tarafı, burada yazılan
/// bilgileri "FlutterSharedPreferences" dosyasından okur; uygulama kapalıyken
/// de doğru kalması için önümüzdeki günler önceden yazılır.
class AnaEkranWidget {
  static const kanal = MethodChannel('hafizlik.app/widgets');
  static const _gunSayisi = 32;

  /// Bütün widget bilgilerini yazar ve widget'ları yeniler.
  static Future<void> yenile() async {
    final p = await SharedPreferences.getInstance();
    final simdi = DateTime.now();
    await _yaz(p, 'widget_zaman_cizelgesi', await _vakitler(p, simdi));
    await _yaz(p, 'widget_dersler', await _dersler(p, simdi));
    await _yaz(p, 'widget_kuran', await _kuran());
    try {
      await kanal.invokeMethod<void>('refresh');
    } on MissingPluginException {
      // Android dışında widget yoktur.
    } on PlatformException {
      // Widget yenilenemese de uygulama çalışmaya devam eder.
    }
  }

  static Future<void> _yaz(SharedPreferences p, String ad, String? v) async {
    if (v == null) {
      await p.remove(ad);
    } else if (p.getString(ad) != v) {
      await p.setString(ad, v);
    }
  }

  static Future<String?> _vakitler(SharedPreferences p, DateTime simdi) async {
    final enlem = p.getDouble('konum_enlem');
    final boylam = p.getDouble('konum_boylam');
    if (enlem == null || boylam == null) return null;
    final duzeltmeler = await VakitAyarlari.yukle();
    return [
      for (var g = 0; g < _gunSayisi; g++)
        for (final e in _gunVakitleri(
                DateTime(simdi.year, simdi.month, simdi.day + g),
                enlem, boylam, duzeltmeler)
            .entries)
          '${e.value.millisecondsSinceEpoch},${e.key}',
    ].join('|');
  }

  static Map<String, DateTime> _gunVakitleri(DateTime gun, double enlem,
          double boylam, Map<String, int> duzeltmeler) =>
      VakitAyarlari.uygula(
          // Yaz saati değişse de o günün kendi saat farkı kullanılır.
          VakitHesap.gunVakitleri(gun, enlem, boylam,
              gun.add(const Duration(hours: 12)).timeZoneOffset.inMinutes / 60),
          duzeltmeler);

  static Future<String?> _dersler(SharedPreferences p, DateTime simdi) async {
    final kayit = DateTime.tryParse(p.getString('baslangic_tarihi') ?? '');
    if (kayit == null) return null;
    final satirlar = <String>[];
    for (var g = 0; g < _gunSayisi; g++) {
      final gun = DateTime(simdi.year, simdi.month, simdi.day + g);
      final sayfa = HafizlikSira.pageForDay(kayit, gun);
      satirlar.add('${IlerlemeDepo.gunAnahtari(gun)},$sayfa,'
          '${HafizlikSira.cuzOf(sayfa)},${await _sureAdi(sayfa)}');
    }
    return satirlar.join('|');
  }

  static Future<String?> _kuran() async {
    final sayfa = await OkumaKaydi.sonSayfa();
    if (sayfa == null) return null;
    return '$sayfa,${await _sureAdi(sayfa)}';
  }

  static Future<String> _sureAdi(int sayfa) async {
    final a = await QuranVeri.sayfa(sayfa);
    return a.isEmpty ? '' : sureler[a.first.sure - 1].trAd;
  }

  /// Uygulama bir widget'a dokunularak açıldıysa istenen ekran.
  static Future<String?> acilisHedefi() async {
    try {
      return await kanal.invokeMethod<String>('acilis');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Ana ekrana ekleme penceresini açar. Telefon desteklemiyorsa false.
  static Future<bool> ekle(String tur) async {
    try {
      return await kanal.invokeMethod<bool>('ekle', tur) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
