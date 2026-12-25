/// Mağaza bağlantısı. Uygulama Google Play'de yayınlandıktan sonra
/// paket adı ve adres buraya göre güncellenmelidir.
const String kPaketAdi = 'com.hafizlik.app';
const String kMagazaAdresi =
    'https://play.google.com/store/apps/details?id=$kPaketAdi';

/// pubspec.yaml ile aynı olmalıdır; surum_test bunu denetler.
const String kSurum = '2.10.0';

/// Aramada büyük/küçük harf, Türkçe harf ve şapka farkını yok sayar:
/// "ilerleme" yazınca "İlerlemem", "sura" yazınca "Şûrâ" bulunur.
String aramaMetni(String s) {
  const esler = {
    'İ': 'i', 'I': 'i', 'ı': 'i', 'î': 'i', 'Î': 'i', //
    'ğ': 'g', 'Ğ': 'g', 'ü': 'u', 'Ü': 'u', 'û': 'u', 'Û': 'u',
    'ş': 's', 'Ş': 's', 'ö': 'o', 'Ö': 'o', 'ç': 'c', 'Ç': 'c',
    'â': 'a', 'Â': 'a', '’': '', "'": '', '-': ' ',
  };
  return s.split('').map((c) => esler[c] ?? c).join().toLowerCase().trim();
}
