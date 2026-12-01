import 'package:flutter_test/flutter_test.dart';
import '../lib/ders/fonem_ders_ekrani.dart';
void main() {
  test('Hareke adları gerçek işaretlerden okunur', () {
    expect(fonemHarekeAdi('ب\u064e'), 'Üstün');
    expect(fonemHarekeAdi('ب\u0650'), 'Esre');
    expect(fonemHarekeAdi('ب\u064f'), 'Ötre');
    expect(fonemHarekeAdi('ب\u0651'), 'Şedde');
  });
  test('İlgisiz ünsüz kesin hata olarak atanmaz', () {
    expect(fonemKelimeUyumlu('بسم', 'ق'), isFalse);
    expect(fonemKelimeUyumlu('بسم', 'ب'), isTrue);
    expect(fonemKelimeUyumlu('إياك', 'ك'), isTrue);
    expect(fonemKelimeUyumlu('بسم', 'ص'), isFalse);
  });
}
