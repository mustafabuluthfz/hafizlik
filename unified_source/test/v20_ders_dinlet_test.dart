import 'package:flutter_test/flutter_test.dart';
import 'package:hafizlik_app/ders/karsilastirma.dart';

void main() {
  test('Yanlış kelime boşluğu gerçek harf eşleşmesini bozmaz', () {
    final split = karsilastir(['الرحمن', 'الرحيم'], 'ال رحمن الرحيم');
    expect(split.every((k) => k.durum == KelimeDurumuTipi.dogru), isTrue);
    final joined = karsilastir(['بسم', 'الله', 'الرحمن'], 'بسمالله الرحمن');
    expect(joined.every((k) => k.durum == KelimeDurumuTipi.dogru), isTrue);
    expect(fazlaKelimeSayisi(['بسم', 'الله'], 'بسمالله'), 0);
  });
  test('Farklı harf sırf benzerlik nedeniyle doğru sayılmaz', () {
    expect(karsilastir(['كتب'], 'كذب').single.durum, KelimeDurumuTipi.yanlis);
  });
  test('Okunmayan son kelimeler hata sayılmaz', () {
    final r = karsilastir(['بسم', 'الله', 'الرحمن'], 'بسمالله', tamamlandi: true);
    expect(r.last.durum, KelimeDurumuTipi.bekliyor);
  });
  test('Hareke hakkında modelin taşımadığı bilgi varsayılmaz', () {
    final r = karsilastir(['كَتَبَ'], 'كتب').single;
    expect(kelimeAciklamasi(r), contains('hareke doğruluğu ölçülmedi'));
  });
}
