# Üçüncü taraf lisans ve kaynak bildirimleri

- Model: **Abdou/quran-asr-small**, Abdeladim Fadheli / Abdou, 2026.  
  Kaynak: https://huggingface.co/Abdou/quran-asr-small  
  Lisans: MIT. Tam bildirim: `Abdou-quran-asr-small-MIT.txt` ve uygulama içinde `assets/asr/LICENSE.txt`.
- Yerel ses tanıma çalışma zamanı: **sherpa-onnx**, k2-fsa topluluğu.  
  Kaynak: https://github.com/k2-fsa/sherpa-onnx  
  Lisans: Apache-2.0; lisans metni: `sherpa-onnx-Apache-2.0.txt`.
- Modeli eğitmek için kullanılan ses verileri modelin MIT lisansından farklı şartlara tabi olabilir. Model ağırlıklarıyla birlikte ham ses kayıtları dağıtılmamaktadır. Üçüncü taraf ses kayıtlarının yayınlanması ayrı izin gerektirebilir.

Bu belge hukuki görüş değildir; uygulamayı kamuya açık mağazada yayınlamadan önce kendi kullanım ve dağıtım koşullarınızı doğrulayın.

## Ders Dinlet
- Ders Dinlet, Kelime Kontrolü ve Sesli Ayet Bul yalnızca yukarıdaki MIT
  lisanslı modeli kullanır. Ticari kullanımı yasaklayan Quran-Lab modeli ve
  ondan türeyen ses sözlüğü 2.11.0 sürümünde tamamen çıkarılmıştır.
- Modelin eğitiminde kullanılan `tarteel-ai/tlog` verisi CC-BY-4.0'dır.

## Hareke ve tecvid dinleme
- Model: **Hisnlabs/tajweed-v2** (`onnx/model-int8.onnx`, değiştirilmeden).
  Kaynak: https://huggingface.co/Hisnlabs/tajweed-v2 · Lisans: Apache-2.0.
- Kelimelerin okunuş tablosu `quran-transcript` 0.11.0 ile üretildi (MIT).
- Lisans metinleri: `assets/hareke/`.

## Türkçe sesli meal ve Türk hafızlar bağlantısı (V11)
- Türkçe meal seslendirmesi uygulamaya kopyalanmamıştır. İnternet üzerinden
  Al Quran Cloud / Turkish Vakfi Audio akışı kullanılır.
  Kaynak: https://community.islamic.network/d/237-turkish-vakfi-audio-now-available-on-the-cdn
- Servis şartları: https://alquran.cloud/terms-and-conditions
  Çeviri ve kayıt hakları ilgili hak sahiplerine aittir. Ticari dağıtımda ayrı
  izin gereksinimi doğabilir. Bu özellik Kur'an Arapça tilaveti değildir.
- Türkiye'den hafızların adları Diyanet'in yayımladığı katalogda yer alır.
  Resmî dinleme portalı: https://kuran.diyanet.gov.tr/mushaf_v2
  Kayıtlar uygulamaya gömülmez, kopyalanmaz veya yeniden barındırılmaz.
