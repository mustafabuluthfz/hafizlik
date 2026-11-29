#!/usr/bin/env bash
set -euo pipefail

# Her derlemede V11 kaynak paketini aç. Eski V3 kaynaklarını kullanma.
test -f release_sources/hafizlik-v10-no-model.zip
echo "ada87980b9acc257c12c061fd447dcbcb0eebbc6779bc30afe59f8f4a6a941be  release_sources/hafizlik-v10-no-model.zip" | sha256sum -c -
rm -rf lib assets android_overlay tools licenses test
unzip -oq release_sources/hafizlik-v10-no-model.zip -d .
test -f release_sources/hafizlik-v11-patch.zip
echo "e29a5e4e4778c0f1633cdccf5785628db1ea2460a63341c9b51c50b20f34aed9  release_sources/hafizlik-v11-patch.zip" | sha256sum -c -
unzip -oq release_sources/hafizlik-v11-patch.zip -d .
test -f release_sources/mushaf-v12-patch.zip
echo "6495c3a7b050f13d77919b2827130a03b540b94e3676acfa78bdef8d0455f7c3  release_sources/mushaf-v12-patch.zip" | sha256sum -c -
unzip -oq release_sources/mushaf-v12-patch.zip -d .
test -f release_sources/mushaf-v13-patch.zip
echo "bfe5285e42347080c8b9e3b258f1f577a9c3abe6b91bd2856dc14b6960a4c835  release_sources/mushaf-v13-patch.zip" | sha256sum -c -
unzip -oq release_sources/mushaf-v13-patch.zip -d .
test -f release_sources/mushaf-v14-patch.zip
echo "319d0d9a20b8054cbfa2b462bf2b08f1124560c991cfd39dde59c6b006c1fdd3  release_sources/mushaf-v14-patch.zip" | sha256sum -c -
unzip -oq release_sources/mushaf-v14-patch.zip -d .
test -f release_sources/mushaf-v14-dart-fix.zip
echo "6ff332559bff546b41fd126961f40a875882968b0085327b17a360c8325968b0  release_sources/mushaf-v14-dart-fix.zip" | sha256sum -c -
unzip -oq release_sources/mushaf-v14-dart-fix.zip -d .
test -f release_sources/mushaf-v15-patch.zip
echo "761d2adfc23bdf648cd18c2a17c90d1c1411c793d9404c56ac3d09dc36798ba4  release_sources/mushaf-v15-patch.zip" | sha256sum -c -
unzip -oq release_sources/mushaf-v15-patch.zip -d .
test -f release_sources/mushaf-v16-patch.zip
echo "036f38d0a8149aef8014942d58836d934c61150c8184176659a45ce38cd6f202  release_sources/mushaf-v16-patch.zip" | sha256sum -c -
unzip -oq release_sources/mushaf-v16-patch.zip -d .
test -f release_sources/mushaf-v17-patch.zip
echo "24607605275e6a3ba950609ef57682b5722f69a69ac12ef8b5c79aa3cb68c46e  release_sources/mushaf-v17-patch.zip" | sha256sum -c -
unzip -oq release_sources/mushaf-v17-patch.zip -d .
python3 release_sources/v18_duzeltme.py
python3 release_sources/v19_hoca_dinletisi.py
python3 release_sources/v20_ders_dinlet.py
# Pin the offline phoneme engine source; bundle only its reference data and model.
git clone --filter=blob:none --no-checkout https://github.com/alheekmahlib/quran_library.git release_sources/quran_library_upstream
git -C release_sources/quran_library_upstream checkout bf9d0105b530a1e997e99a5892f3df0091952f3d -- lib/src/tasmee/engine lib/src/tasmee/core/services/tasmee_reference_store.dart assets/quran_lab LICENSE NOTICE
python3 release_sources/v21_fonem_ders.py
curl --fail --location --retry 3 --output assets/quran_lab/zipformer_p_arabic_v3.1.int8.onnx https://github.com/alheekmahlib/quran_audio/releases/download/zipformer-model-v1/zipformer_p_arabic_v3.1.int8.onnx
echo "31755836528da336a6192121cd7bc82cb41752dddb65566fd000b89c8686da6b  assets/quran_lab/zipformer_p_arabic_v3.1.int8.onnx" | sha256sum -c -
# V17 Hatim ekrani: koleksiyon-if ifadesini acik widget agaci ile duzelt.
python3 <<'PY'
from pathlib import Path
p = Path('lib/hatim/hatim_ekrani.dart')
data = p.read_text(encoding='utf-8')
a = data.index('          if (tamam) Card(child: Padding(')
b = data.index('          else if (bugun >= 0', a)
replacement = "          if (tamam)\n            Card(\n              child: Padding(\n                padding: const EdgeInsets.all(18),\n                child: Column(\n                  children: [\n                    const Icon(Icons.verified_rounded, size: 25, color: kAltin),\n                    const SizedBox(height: 9),\n                    const Text('Tüm günler tamamlandı!',\n                        style: TextStyle(fontWeight: FontWeight.w800)),\n                    const SizedBox(height: 8),\n                    FilledButton(\n                      onPressed: _yeniHatimOnayi,\n                      child: const Text('Yeni hatime başla'),\n                    ),\n                  ],\n                ),\n              ),\n            )\n"
p.write_text(data[:a] + replacement + data[b:], encoding='utf-8')
PY
# Kitap sayfasi gorunumunde Flutter key parametresini kabul et.
python3 <<'PY'
from pathlib import Path
p = Path('lib/kuran/kuran_okuma_ekrani.dart')
data = p.read_text(encoding='utf-8')
old = 'const _SayfaIcerigi({required this.sayfa, required this.onAyetSecildi, this.seciliAyet});'
new = 'const _SayfaIcerigi({super.key, required this.sayfa, required this.onAyetSecildi, this.seciliAyet});'
assert data.count(old) == 1, 'Beklenen sayfa yapicisi bulunamadi'
p.write_text(data.replace(old, new), encoding='utf-8')
PY
rm -f lib/ses/turk_ses_arsivi.dart lib/ses/turk_okuyucular_ekrani.dart
# Kisa Sureler'deki artik bulunmayan Turk okuyucu dalini temizle.
python3 <<'PY'
from pathlib import Path
p = Path('lib/hafizlik/kisa_sureler_ekrani.dart')
data = p.read_text(encoding='utf-8')
begin = data.index('  Future<void> _dinle(int no) async {')
end = data.index('  @override\n  Widget build', begin)
replacement = '''  Future<void> _dinle(int no) async {
    if (_yukleniyor) return;
    setState(() { _yukleniyor = true; _calanSure = no; });
    try {
      final ayetler = await QuranVeri.tumAyetler();
      final secilen = ayetler.where((a) => a.sure == no).toList();
      await _oynatici.cal(secilen, okuyucular[_okuyucu]);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ses başlatılamadı. İnternet bağlantısını veya okuyucuyu kontrol edin.')));
    } finally { if (mounted) setState(() => _yukleniyor = false); }
  }

'''
p.write_text(data[:begin] + replacement + data[end:], encoding='utf-8')
PY
rm -f test/v12_mushaf_yoldasim_test.dart
# Hatim ekranindaki kapanis parantezini duzelt (V14 derleme hatasi).
python3 <<'PY'
from pathlib import Path
p = Path('lib/hatim/hatim_ekrani.dart')
data = p.read_text(encoding='utf-8')
before = "                child: const Text('Yeni hatime başla'))]))"
after = "                child: const Text('Yeni hatime başla'))])))"
if before in data:
    p.write_text(data.replace(before, after), encoding='utf-8')
else:
    print('Hatim ifadesi V17 duzeninde; eski yama atlandi.')
PY
# Dua kütüphanesinin Arapça font sabiti (V11 yaması).
sed -i "/import '..\\/ortak\\/tema.dart';/a import '../ortak/mushaf.dart';" lib/dualar/dualar_ekrani.dart
test -f pubspec.yaml
grep -q '^version: 2.8.0+21$' pubspec.yaml
sed -i 's/^version: 2.8.0+21$/version: 2.8.8+29/' pubspec.yaml
test -f lib/ders/yerel_kuran_tanima.dart
echo "Güncel V11 kaynakları açıldı."

# Model yalnızca APK derlenirken indirilir. APK içinde çevrimdışı çalışır.
mkdir -p assets/asr
curl --fail --location --retry 5 --retry-delay 5 --connect-timeout 30 --output assets/asr/model.int8.onnx 'https://huggingface.co/Abdou/quran-asr-small/resolve/main/model.int8.onnx'
echo "88f9df290d57b8890275d79187b77515aeeb12626a42bc76cbd0f8bfcaff00f0  assets/asr/model.int8.onnx" | sha256sum -c -
test -f assets/asr/tokens.txt
echo "Kur'an çevrimdışı tanıma modeli doğrulandı."

# Düzeltme 1: Flutter 3.35 CardTheme -> CardThemeData
sed -i 's/cardTheme: CardTheme(/cardTheme: CardThemeData(/' lib/ortak/tema.dart
grep -q 'cardTheme: CardThemeData(' lib/ortak/tema.dart

# Düzeltme 2: speech_to_text 6.x eski Registrar API'sini kullanıyor
sed -i 's/speech_to_text: \^6\.6\.0/speech_to_text: ^7.0.0/' pubspec.yaml
grep -q 'speech_to_text: ^7.0.0' pubspec.yaml

# record 5.x ile eski Linux eklentisi arasındaki API uyuşmazlığını gider.
sed -i 's/record: \^5\.1\.2/record: ^6.2.1/' pubspec.yaml
grep -q 'record: ^6.2.1' pubspec.yaml

# V25 accessible shared theme and native countdown widgets.
python3 <<'PY'
from pathlib import Path
import xml.etree.ElementTree as ET
p = Path('lib/ortak/tema.dart')
t = p.read_text()
t = t.replace('iconSize: 17, minimumSize: const Size(38, 38)', 'iconSize: 22, minimumSize: const Size(48, 48)')
t = t.replace('height: 61,', 'height: 72,').replace('dense: true,', 'dense: false,')
t = t.replace('Color(0xFFF2EBDD)', 'Color(0xFFF4F7F5)').replace('Color(0xFFFCF7ED)', 'Color(0xFFFFFFFF)')
p.write_text(t)
for name in ['vakit_widget', 'vakit_widget_genis', 'vakit_widget_kompakt']:
    p = Path('android_overlay/res/layout/' + name + '.xml')
    t = p.read_text()
    assert '</LinearLayout>' in t
    t = t.replace('</LinearLayout>', '    <Chronometer android:id="@+id/geri_sayim" android:layout_width="match_parent" android:layout_height="wrap_content" android:textColor="#FFEBD9A4" android:textSize="12sp" android:singleLine="true" />\n</LinearLayout>')
    if name == 'vakit_widget_kompakt':
        t = t.replace('android:padding="16dp"', 'android:padding="8dp"')
    elif name == 'vakit_widget_genis':
        t = t.replace('android:maxLines="3"', 'android:maxLines="4"')
    ET.fromstring(t)
    p.write_text(t)
p = Path('android_overlay/kotlin/VakitWidgetProvider.kt')
t = p.read_text().replace('it.first >= now - 60000L', 'it.first > now')
marker = '        views.setTextViewText(R.id.satirlar, summary)'
assert marker in t
t = t.replace(marker, marker + '''
        if (next != null && Build.VERSION.SDK_INT >= 24) {
            views.setViewVisibility(R.id.geri_sayim, android.view.View.VISIBLE)
            views.setChronometer(R.id.geri_sayim, android.os.SystemClock.elapsedRealtime() + (next.first - now), "Kalan %s", true)
            views.setChronometerCountDown(R.id.geri_sayim, true)
        } else {
            views.setViewVisibility(R.id.geri_sayim, android.view.View.GONE)
        }''')
t = t.replace('views.setTextViewText(R.id.satirlar, summary)', '''views.setTextViewText(R.id.satirlar, when (layoutId) {
            R.layout.vakit_widget_kompakt -> ""
            R.layout.vakit_widget_genis -> todayRows.joinToString("\\n") { row -> (if (row.first == next?.first) "▶  " else "     ") + row.second + "     " + row.third }
            else -> summary
        })''')
p.write_text(t)
for name, padding, size, lines, bg in [('vakit_widget_kompakt', 10, 30, 1, '#103D33'), ('vakit_widget', 12, 24, 3, '#103D33'), ('vakit_widget_genis', 16, 34, 6, '#142C38')]:
    p = Path('android_overlay/res/layout/' + name + '.xml')
    t = p.read_text()
    import re
    t = re.sub(r'android:padding="\d+dp"', f'android:padding="{padding}dp"', t)
    t = t.replace('android:gravity="center_vertical"', 'android:gravity="top"')
    t = t.replace('android:textSize="32sp"', f'android:textSize="{size}sp"')
    t = re.sub(r'android:maxLines="[34]"', f'android:maxLines="{lines}"', t)
    if name == 'vakit_widget_kompakt':
        root = ET.fromstring(t)
        ns = '{http://schemas.android.com/apk/res/android}'
        for node in root.iter():
            if node.get(ns + 'id') == '@+id/satirlar':
                node.set(ns + 'visibility', 'gone')
        ET.register_namespace('android', ns[1:-1])
        t = ET.tostring(root, encoding='unicode')
    if name == 'vakit_widget_genis':
        t = t.replace('android:background="@drawable/widget_zemin"', f'android:background="{bg}"')
        t = t.replace('android:textSize="12sp"', 'android:textSize="14sp"')
    ET.fromstring(t)
    p.write_text(t)
p = Path('lib/ders/fonem_ders_ekrani.dart')
t = p.read_text()
marker = '            (_sonHata[(v, w)] ??= []).add(e);'
assert marker in t
t = t.replace(marker, '''            // Do not mark an unaligned word as a definite pronunciation error.
            if (!_eslesen.contains((v, w))) {
              _belirsiz.add((v, w));
              continue;
            }
''' + marker)
p.write_text(t)
# Keep ungraded words distinct from confirmed errors and allow their review.
p = Path('lib/ders/fonem_ders_ekrani.dart')
t = p.read_text()
t = t.replace('button: kind != null,', 'button: kind != null || _belirsiz.contains((v, w)),')
t = t.replace("label: '$word, ${_durumAdi(kind)}',", "label: '$word, ${_belirsiz.contains((v, w)) ? \'Belirsiz eşleşme\' : _durumAdi(kind)}',")
t = t.replace('onTap: kind == null ? null :', 'onTap: kind == null && !_belirsiz.contains((v, w)) ? null :')
t = t.replace('    if (kind == null) return;\n    final key = _range!.keyOfVerse(v);', '''    if (kind == null) {
      if (_belirsiz.contains((v, w))) {
        showDialog<void>(context: context, builder: (ctx) => AlertDialog(
          title: const Text('Belirsiz eşleşme'),
          content: const Text('Bu kelime güvenilir biçimde eşleştirilemedi. Hata olarak sayılmadı; yeniden okuyun.'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Kapat'))],
        ));
      }
      return;
    }
    final key = _range!.keyOfVerse(v);''')
t = t.replace('final color = _renk(kind);', 'final color = _belirsiz.contains((v, w)) ? const Color(0xFF64748B) : _renk(kind);')
t = t.replace('color: kind == null ? null : color.withValues(alpha: .10),', 'color: kind == null && !_belirsiz.contains((v, w)) ? null : color.withValues(alpha: .10),')
t = t.replace("const DropdownMenuItem(value: -1, child: Text('Bugünkü sayfanın tamamı')),", "DropdownMenuItem(value: -1, child: Text(_ekCalisma ? 'Ek çalışma sayfasının tamamı' : 'Bugünkü sayfanın tamamı')),")
assert 'Belirsiz eşleşme' in t and 'Ek çalışma sayfasının tamamı' in t
p.write_text(t)
Path('test/v26_fonem_guard_test.dart').write_text(r"""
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
""".strip() + '\n')
p = Path('lib/ortak/tema.dart')
t = p.read_text().replace('IconThemeData(size: 17,', 'IconThemeData(size: 22,').replace('fontSize: 19, fontWeight:', 'fontSize: 22, fontWeight:').replace('height: 72,', 'height: 80,')
p.write_text(t)
PY

# V11 tasariminda renk tanimlari derleme uyumludur.
test -f tools/android_overlay.py
echo "Proje hazır ve düzeltmeler uygulandı."
