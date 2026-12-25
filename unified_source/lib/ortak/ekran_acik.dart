import 'package:flutter/services.dart';

/// Ders dinlerken ekranın kapanmasını engeller. Ekran kapanınca Android,
/// uygulamaya mikrofondan yalnızca sessizlik verir ve okuma kaybolur.
Future<void> ekraniAcikTut(bool acik) async {
  try {
    await const MethodChannel('hafizlik.app/ekran')
        .invokeMethod<void>('acikTut', acik);
  } on MissingPluginException {
    // Test ortamı.
  } on PlatformException {
    // Ekran ayarı değişmese de ders sürer.
  }
}
