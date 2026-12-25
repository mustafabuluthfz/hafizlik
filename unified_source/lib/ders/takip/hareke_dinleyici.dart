import 'dart:math' as math;
import 'dart:typed_data';

import 'onnx_model.dart';

/// Bir nefeslik okumada duyulan sesler: hareke, uzatma, gunne ve kalkale
/// dahil her ses bir simgedir.
class DuyulanOkunus {
  final String sesler;

  /// Her sesten ne kadar emin olunduğu, 0-1.
  final List<double> olasilik;
  const DuyulanOkunus(this.sesler, this.olasilik);
}

/// Hareke ve tecvidi duyan model: Hisnlabs/tajweed-v2 (Apache-2.0).
class HarekeDinleyici {
  HarekeDinleyici(String yol) : _model = OnnxModel(yol);

  final OnnxModel _model;

  static const _simgeler = 'ءبتثجحخدذرزسشصضطظعغفقكلمنهويا'
      '\u06e6\u06e5\u064e\u064f\u0650\u06eaـٲڇں۾\u06dc\u0619';
  static const _sessizlik = 6400; // Eğitimdeki gibi iki uçta 0,4 sn.

  DuyulanOkunus dinle(Float32List ses) {
    final a = Float32List(ses.length + 2 * _sessizlik)
      ..setRange(_sessizlik, _sessizlik + ses.length, ses);
    final (mel, kare) = melSpektrum(a);
    final sinif = _simgeler.length + 1;
    final lp = _model.calistir(mel, kare, sinif: sinif);
    final b = StringBuffer();
    final p = <double>[];
    var once = 0;
    for (var t = 0; t < lp.length; t += sinif) {
      var e = 0;
      for (var i = 1; i < sinif; i++) {
        if (lp[t + i] > lp[t + e]) e = i;
      }
      if (e != once && e != 0) {
        b.write(_simgeler[e - 1]);
        p.add(math.exp(lp[t + e]));
      }
      once = e;
    }
    return DuyulanOkunus(b.toString(), p);
  }

  void kapat() => _model.kapat();
}

const _n = 400, _adim = 160, _bant = 80;

/// Whisper'ın 80 bantlı log-mel tablosu; kare sayısı çifte yuvarlanır.
(Float32List, int) melSpektrum(Float32List ses) {
  final kare = math.min(3000, (ses.length ~/ _adim) ~/ 2 * 2);
  final sonuc = Float32List(_bant * kare);
  final re = Float64List(_n), im = Float64List(_n);
  var enBuyuk = -1e9;
  double ornek(int i) {
    if (i < 0) i = -i;
    if (i >= ses.length) i = 2 * (ses.length - 1) - i;
    return ses[i];
  }

  for (var k = 0; k < kare; k += 2) {
    // İki gerçek kare tek dönüşümde hesaplanır.
    for (var i = 0; i < _n; i++) {
      re[i] = ornek(k * _adim - _n ~/ 2 + i) * _pencere[i];
      im[i] = ornek((k + 1) * _adim - _n ~/ 2 + i) * _pencere[i];
    }
    final (x, y) = _fourier(re, im);
    final g1 = Float64List(201), g2 = Float64List(201);
    for (var f = 0; f <= 200; f++) {
      final z = (_n - f) % _n;
      final ar = (x[f] + x[z]) / 2, ai = (y[f] - y[z]) / 2;
      final br = (y[f] + y[z]) / 2, bi = (x[z] - x[f]) / 2;
      g1[f] = ar * ar + ai * ai;
      g2[f] = br * br + bi * bi;
    }
    for (var m = 0; m < _bant; m++) {
      final (bas, agirlik) = _suzgec[m];
      var t1 = 0.0, t2 = 0.0;
      for (var i = 0; i < agirlik.length; i++) {
        t1 += agirlik[i] * g1[bas + i];
        t2 += agirlik[i] * g2[bas + i];
      }
      final l1 = math.log(math.max(t1, 1e-10)) / math.ln10;
      final l2 = math.log(math.max(t2, 1e-10)) / math.ln10;
      sonuc[m * kare + k] = l1;
      sonuc[m * kare + k + 1] = l2;
      enBuyuk = math.max(enBuyuk, math.max(l1, l2));
    }
  }
  for (var i = 0; i < sonuc.length; i++) {
    sonuc[i] = (math.max(sonuc[i], enBuyuk - 8) + 4) / 4;
  }
  return (sonuc, kare);
}

final Float64List _pencere = Float64List.fromList([
  for (var i = 0; i < _n; i++) .5 - .5 * math.cos(2 * math.pi * i / _n),
]);

final List<(int, List<double>)> _suzgec = () {
  double hz(double m) =>
      m >= 15 ? 1000 * math.exp(math.log(6.4) / 27 * (m - 15)) : m * 200 / 3;
  final enUst = 15 + math.log(8) * 27 / math.log(6.4);
  final p = [for (var i = 0; i < _bant + 2; i++) hz(enUst * i / (_bant + 1))];
  return [
    for (var m = 0; m < _bant; m++)
      () {
        final a = p[m], b = p[m + 1], c = p[m + 2];
        final bas = (a / 40).floor(), son = math.min(200, (c / 40).ceil());
        return (
          bas,
          [
            for (var f = bas; f <= son; f++)
              math.max(0.0,
                      math.min((f * 40 - a) / (b - a), (c - f * 40) / (c - b))) *
                  2 /
                  (c - a),
          ]
        );
      }(),
  ];
}();

final _kos = Float64List.fromList(
    [for (var i = 0; i < _n; i++) math.cos(2 * math.pi * i / _n)]);
final _sin = Float64List.fromList(
    [for (var i = 0; i < _n; i++) -math.sin(2 * math.pi * i / _n)]);

/// 400 = 16 × 25 noktalı ayrık Fourier dönüşümü.
(Float64List, Float64List) _fourier(Float64List re, Float64List im) {
  const n1 = 16, n2 = 25;
  final ar = Float64List(_n), ai = Float64List(_n);
  for (var b = 0; b < n2; b++) {
    for (var k = 0; k < n1; k++) {
      var tr = 0.0, ti = 0.0;
      for (var a = 0; a < n1; a++) {
        final w = (a * k * n2) % _n;
        final x = re[n2 * a + b], y = im[n2 * a + b];
        tr += x * _kos[w] - y * _sin[w];
        ti += x * _sin[w] + y * _kos[w];
      }
      final w = b * k;
      ar[b * n1 + k] = tr * _kos[w] - ti * _sin[w];
      ai[b * n1 + k] = tr * _sin[w] + ti * _kos[w];
    }
  }
  final xr = Float64List(_n), xi = Float64List(_n);
  for (var k1 = 0; k1 < n1; k1++) {
    for (var k2 = 0; k2 < n2; k2++) {
      var tr = 0.0, ti = 0.0;
      for (var b = 0; b < n2; b++) {
        final w = (b * k2 * n1) % _n;
        final x = ar[b * n1 + k1], y = ai[b * n1 + k1];
        tr += x * _kos[w] - y * _sin[w];
        ti += x * _sin[w] + y * _kos[w];
      }
      xr[k1 + n1 * k2] = tr;
      xi[k1 + n1 * k2] = ti;
    }
  }
  return (xr, xi);
}
