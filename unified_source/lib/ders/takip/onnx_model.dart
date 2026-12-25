import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

typedef _Durum = Pointer<Void>;

/// sherpa_onnx ile birlikte zaten pakete giren ONNX Runtime'ı kullanan küçük
/// sarmalayıcı. İşlev sıraları onnxruntime_c_api.h (sürüm 17) içindendir; bu
/// sıra ONNX Runtime'ın geriye uyum sözüdür ve değişmez.
class OnnxModel {
  OnnxModel(String yol) {
    final kitaplik = DynamicLibrary.open(
        Platform.isWindows ? 'onnxruntime.dll' : 'libonnxruntime.so');
    final taban = kitaplik.lookupFunction<Pointer<Pointer<Void>> Function(),
        Pointer<Pointer<Void>> Function()>('OrtGetApiBase')();
    final api = taban[0]
        .cast<NativeFunction<Pointer<Pointer<Void>> Function(Uint32)>>()
        .asFunction<Pointer<Pointer<Void>> Function(int)>()(17);
    if (api == nullptr) throw StateError('ONNX Runtime sürümü uyumsuz.');
    _api = api;

    using((a) {
      final p = a<Pointer<Void>>();
      _denetle(_api[3]
          .cast<
              NativeFunction<
                  _Durum Function(
                      Int32, Pointer<Utf8>, Pointer<Pointer<Void>>)>>()
          .asFunction<
              _Durum Function(int, Pointer<Utf8>,
                  Pointer<Pointer<Void>>)>()(3, 'hareke'.toNativeUtf8(allocator: a), p));
      _ortam = p.value;
      _denetle(_api[10]
          .cast<NativeFunction<_Durum Function(Pointer<Pointer<Void>>)>>()
          .asFunction<_Durum Function(Pointer<Pointer<Void>>)>()(p));
      final secenek = p.value;
      try {
        _denetle(_api[24]
            .cast<NativeFunction<_Durum Function(Pointer<Void>, Int32)>>()
            .asFunction<_Durum Function(Pointer<Void>, int)>()(secenek, 2));
        _denetle(_api[7]
            .cast<
                NativeFunction<
                    _Durum Function(Pointer<Void>, Pointer<Utf8>,
                        Pointer<Void>, Pointer<Pointer<Void>>)>>()
            .asFunction<
                _Durum Function(Pointer<Void>, Pointer<Utf8>, Pointer<Void>,
                    Pointer<Pointer<Void>>)>()(
            _ortam, yol.toNativeUtf8(allocator: a), secenek, p));
        _oturum = p.value;
      } finally {
        _birak(100, secenek);
      }
      _denetle(_api[69]
          .cast<
              NativeFunction<
                  _Durum Function(Int32, Int32, Pointer<Pointer<Void>>)>>()
          .asFunction<_Durum Function(int, int, Pointer<Pointer<Void>>)>()(
          0, 0, p));
      _bellek = p.value;
    });
  }

  late final Pointer<Pointer<Void>> _api;
  late final Pointer<Void> _ortam, _oturum, _bellek;

  void _birak(int sira, Pointer<Void> p) => _api[sira]
      .cast<NativeFunction<Void Function(Pointer<Void>)>>()
      .asFunction<void Function(Pointer<Void>)>()(p);

  void _denetle(_Durum d) {
    if (d == nullptr) return;
    final m = _api[2]
        .cast<NativeFunction<Pointer<Utf8> Function(_Durum)>>()
        .asFunction<Pointer<Utf8> Function(_Durum)>()(d)
        .toDartString();
    _birak(93, d);
    throw StateError(m);
  }

  Pointer<Void> _tensor(Arena a, Pointer<Void> veri, int bayt,
      List<int> boyutlar, int tur) {
    final b = a<Int64>(boyutlar.length);
    for (var i = 0; i < boyutlar.length; i++) {
      b[i] = boyutlar[i];
    }
    final p = a<Pointer<Void>>();
    _denetle(_api[49]
        .cast<
            NativeFunction<
                _Durum Function(Pointer<Void>, Pointer<Void>, Size,
                    Pointer<Int64>, Size, Int32, Pointer<Pointer<Void>>)>>()
        .asFunction<
            _Durum Function(Pointer<Void>, Pointer<Void>, int, Pointer<Int64>,
                int, int, Pointer<Pointer<Void>>)>()(
        _bellek, veri, bayt, b, boyutlar.length, tur, p));
    return p.value;
  }

  /// [mel]: 80 × [kare]. Sonuç: her çıktı karesi için [sinif] log-olasılık.
  Float32List calistir(Float32List mel, int kare, {required int sinif}) =>
      using((a) {
        final veri = a<Float>(mel.length);
        veri.asTypedList(mel.length).setAll(0, mel);
        final rivayet = a<Int64>()..value = 0; // Hafs
        final girdi = a<Pointer<Void>>(2);
        girdi[0] = _tensor(a, veri.cast(), mel.length * 4, [1, 80, kare], 1);
        girdi[1] = _tensor(a, rivayet.cast(), 8, [1], 7);
        final cikti = a<Pointer<Void>>()..value = nullptr;
        try {
          final gAd = a<Pointer<Utf8>>(2);
          gAd[0] = 'mel'.toNativeUtf8(allocator: a);
          gAd[1] = 'riwaya'.toNativeUtf8(allocator: a);
          final cAd = a<Pointer<Utf8>>()
            ..value = 'logprobs'.toNativeUtf8(allocator: a);
          _denetle(_api[9]
              .cast<
                  NativeFunction<
                      _Durum Function(
                          Pointer<Void>,
                          Pointer<Void>,
                          Pointer<Pointer<Utf8>>,
                          Pointer<Pointer<Void>>,
                          Size,
                          Pointer<Pointer<Utf8>>,
                          Size,
                          Pointer<Pointer<Void>>)>>()
              .asFunction<
                  _Durum Function(
                      Pointer<Void>,
                      Pointer<Void>,
                      Pointer<Pointer<Utf8>>,
                      Pointer<Pointer<Void>>,
                      int,
                      Pointer<Pointer<Utf8>>,
                      int,
                      Pointer<Pointer<Void>>)>()(
              _oturum, nullptr, gAd, girdi, 2, cAd, 1, cikti));

          final p = a<Pointer<Void>>();
          _denetle(_api[65]
              .cast<
                  NativeFunction<
                      _Durum Function(
                          Pointer<Void>, Pointer<Pointer<Void>>)>>()
              .asFunction<
                  _Durum Function(Pointer<Void>, Pointer<Pointer<Void>>)>()(
              cikti.value, p));
          final sekil = p.value;
          final b = a<Int64>(3);
          try {
            _denetle(_api[62]
                .cast<
                    NativeFunction<
                        _Durum Function(Pointer<Void>, Pointer<Int64>, Size)>>()
                .asFunction<
                    _Durum Function(Pointer<Void>, Pointer<Int64>, int)>()(
                sekil, b, 3));
          } finally {
            _birak(99, sekil);
          }
          if (b[2] != sinif) throw StateError('Beklenmeyen model çıktısı.');
          _denetle(_api[51]
              .cast<
                  NativeFunction<
                      _Durum Function(
                          Pointer<Void>, Pointer<Pointer<Void>>)>>()
              .asFunction<
                  _Durum Function(Pointer<Void>, Pointer<Pointer<Void>>)>()(
              cikti.value, p));
          return Float32List.fromList(
              p.value.cast<Float>().asTypedList(b[1] * b[2]));
        } finally {
          _birak(96, girdi[0]);
          _birak(96, girdi[1]);
          if (cikti.value != nullptr) _birak(96, cikti.value);
        }
      });

  void kapat() {
    _birak(94, _bellek);
    _birak(95, _oturum);
    _birak(92, _ortam);
  }
}
