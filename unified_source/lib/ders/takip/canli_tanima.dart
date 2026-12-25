import 'dart:math' as math;
import 'dart:typed_data';

/// Bir ses parçasını yazıya çeviren işlev: (saniye, harf) listesi döndürür.
/// Kelime arası boşluk da ayrı bir birim olarak gelir.
typedef SesCozucu = List<(double, String)> Function(Float32List ses);

/// Kesinleşmiş bir okuma bölümü ve [CanliTanima.harfler] içindeki yeri.
class SesParcasi {
  final Float32List ses;
  final int ilk, son;

  /// Bölümün nefesle başlayıp başlamadığı, durularak bitip bitmediği.
  final bool nefesleBasladi, nefesleBitti;
  const SesParcasi(
      this.ses, this.ilk, this.son, this.nefesleBasladi, this.nefesleBitti);
}

/// Tamamlanmış cümle bekleyen modeli canlı takipte kullanır.
///
/// Ses nefes aralarından bölünür. Biten bölüm bir kez çözülüp kesinleşir;
/// süren bölüm ise her yeni sesle baştan çözülür, böylece son kelimeler
/// okundukça düzelir. Hiç durulmazsa bölüm bir kelime arasından ayrılır.
class CanliTanima {
  CanliTanima(this.coz, {this.parcaBitti});

  final SesCozucu coz;

  /// Kesinleşen her bölümün sesi. Hareke dinlemesi bunu kullanır.
  final void Function(SesParcasi)? parcaBitti;

  static const _hiz = 16000;
  static const _kare = 320; // 20 ms
  static const _kareSn = .02;
  static const _adim = 30; // 0,6 sn
  static const _nefes = 18; // 0,36 sn sessizlik
  static const _enUzun = 1200; // 24 sn
  static const _kuyruk = 2.5;
  static const _gecmis = 600; // Ses düzeyi son 12 saniyeye göre ölçülür.

  final List<double> _db = [];
  Float32List _tampon = Float32List(_hiz * 32);
  int _tamponBasi = 0; // Tampondaki ilk örneğin sırası.
  int _dolu = 0;

  int _islenen = 0;
  int _bas = 0;
  double _kesinSn = 0;
  int _bekle = _adim;
  bool _nefesleBasladi = true;

  final List<String> _kesin = [];
  List<(double, String)> _gecici = const [];

  /// O ana kadar duyulan bütün harfler.
  List<String> get harfler => [
        ..._kesin,
        for (final (_, h) in _gecici)
          if (!_bosluk(h)) h,
      ];

  static bool _bosluk(String h) => h.trim().isEmpty || h == '▁';

  void ekle(Float32List ses) {
    if (_dolu + ses.length > _tampon.length) {
      final at = _bas * _kare - _tamponBasi;
      final kalan = _dolu - at;
      final yeni = kalan + ses.length > _tampon.length
          ? Float32List((kalan + ses.length) * 2)
          : _tampon;
      yeni.setRange(0, kalan, Float32List.sublistView(_tampon, at, _dolu));
      _tampon = yeni;
      _tamponBasi += at;
      _dolu = kalan;
    }
    _tampon.setRange(_dolu, _dolu + ses.length, ses);
    _dolu += ses.length;
    while ((_db.length + 1) * _kare <= _tamponBasi + _dolu) {
      final b = _db.length * _kare - _tamponBasi;
      var g = 0.0;
      for (var i = b; i < b + _kare; i++) {
        g += _tampon[i] * _tampon[i];
      }
      _db.add(10 * math.log(g / _kare + 1e-9) / math.ln10);
    }
  }

  /// Bekleyen sesi işler. Harfler değiştiyse true döndürür.
  bool isle({bool bitti = false}) {
    final son = _db.length;
    if (!bitti && son - _islenen < _bekle) return false;
    final once = harfler.join();
    while (_islenen < son) {
      _islenen = math.min(son, _islenen + _adim);
      _bol(_islenen, sonAdim: _islenen == son);
    }
    if (bitti) {
      _kesinlestir(_gecici, son, true);
      _kesinSn = son * _kareSn;
      _bas = son;
    }
    return harfler.join() != once;
  }

  double _esik(int son) {
    final d = _db.sublist(math.max(0, son - _gecmis), son)..sort();
    final taban = d[(d.length * .05).floor()];
    final tepe = d[(d.length * .95).floor()];
    final fark = tepe - taban;
    // Aralık çok darsa ortam ya sessizdir ya da hiç durulmadan okunuyordur.
    if (fark < 7) return tepe < -52 ? -55 : -99;
    return math.max(-62, taban + math.min(9, .4 * fark));
  }

  void _bol(int son, {required bool sonAdim}) {
    while (true) {
      final esik = _esik(son);
      var ilk = _bas;
      while (ilk < son && _db[ilk] <= esik) {
        ilk++;
      }
      if (ilk == son) {
        _bas = math.max(_bas, son - 10);
        _gecici = const [];
        return;
      }
      if (_kesinSn <= _bas * _kareSn + 1e-9) _bas = math.max(_bas, ilk - 10);

      // Nefes arası var mı?
      var sessiz = 0, ara = -1;
      for (var j = math.max(ilk, (_kesinSn / _kareSn).floor());
          j < son;
          j++) {
        sessiz = _db[j] > esik ? 0 : sessiz + 1;
        if (sessiz >= _nefes && j - ilk >= 20) {
          ara = j;
          break;
        }
      }
      if (ara >= 0) {
        _kesinlestir(_oku(_bas, ara - _nefes + 13), ara - _nefes + 13, true);
        _bas = ara - 3;
        _kesinSn = _bas * _kareSn;
        continue;
      }
      if (son - _bas >= _enUzun) {
        final kes = _bas + _enUzun;
        final h = _oku(_bas, kes);
        final sinir = kes * _kareSn - _kuyruk;
        final bosluk = [
          for (final (t, c) in h)
            if (_bosluk(c) && t <= sinir) t,
        ];
        final son_ = bosluk.isEmpty ? sinir : bosluk.last;
        // Yeni bölüm birkaç kelime geriden başlar; o kelimeler yalnız
        // modelin sözü tanımasına yarar, ikinci kez yazılmaz.
        final yeniBas = bosluk.isEmpty
            ? sinir
            : bosluk[math.max(0, bosluk.length - 3)];
        _kesinlestir([
          for (final x in h)
            if (x.$1 <= son_) x,
        ], (son_ / _kareSn).round(), false);
        _kesinSn = son_;
        _bas = math.max(_bas + 50, (yeniBas / _kareSn).floor());
        continue;
      }
      if (sonAdim) {
        final s = Stopwatch()..start();
        _gecici = _oku(_bas, son);
        // Yavaş telefonda çözümleme sesin gerisinde kalmasın.
        final kare = s.elapsedMilliseconds * 1.5 / 20;
        _bekle = kare.round().clamp(_adim, 250).toInt();
      }
      return;
    }
  }

  List<(double, String)> _oku(int bas, int son) {
    final a = bas * _kare - _tamponBasi;
    final b = math.min(son * _kare - _tamponBasi, _dolu);
    if (b - a < 4000) return const [];
    final sn = bas * _kareSn;
    return [
      for (final (t, h) in coz(Float32List.sublistView(_tampon, a, b)))
        if (sn + t > _kesinSn) (sn + t, h),
    ];
  }

  void _kesinlestir(List<(double, String)> h, int sonKare, bool nefesleBitti) {
    final ilk = _kesin.length;
    for (final (_, c) in h) {
      if (!_bosluk(c)) _kesin.add(c);
    }
    _gecici = const [];
    final parca = parcaBitti;
    final basladi = _nefesleBasladi;
    _nefesleBasladi = nefesleBitti;
    if (parca == null || _kesin.length - ilk < 3) return;
    final a = math.max(_bas, (_kesinSn / _kareSn).round()) * _kare - _tamponBasi;
    final b = math.min(sonKare * _kare - _tamponBasi, _dolu);
    if (b - a < 4000) return;
    parca(SesParcasi(Float32List.fromList(Float32List.sublistView(_tampon, a, b)),
        ilk, _kesin.length, basladi, nefesleBitti));
  }
}
