import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import '../fonem_motoru/engine/quran_units.dart';

/// Modelin o ana kadar duyduğu seslerin tamamı ve başlangıç saniyeleri.
class DuyulanSesler {
  final List<String> birimler;
  final List<double> zamanlar;
  const DuyulanSesler(this.birimler, this.zamanlar);
}

class MikrofonIzniYok implements Exception {
  const MikrofonIzniYok();
}

/// Mikrofonu dinler ve Kur'an fonem modelini ayrı bir isolate'te çalıştırır.
///
/// Model arayüzle aynı iş parçacığında çalışırsa ekran takılır, ses birikir
/// ve ders bitirilirken bekleyen son kelimeler kaybolur. Burada her ses
/// paketi sırayla işlenir; [bitir] kuyruk tamamen boşalmadan dönmez.
class TilavetMotoru {
  /// [sesKaynagi] yalnız testlerde mikrofonun yerine geçer.
  TilavetMotoru({this.sesKaynagi});
  final Stream<Uint8List> Function()? sesKaynagi;

  static const modelAdi = 'zipformer_p_arabic_v3.1.int8.onnx';
  static const _modelBoyutu = 72705392;
  static const _hiz = 16000;

  /// Yeni ses duyulduğunda (yalnız değişiklik olunca) çağrılır.
  void Function(DuyulanSesler)? sesGeldi;

  /// Yaklaşık saniyede 10 kez, 0..1 arası ses düzeyi.
  void Function(double)? duzeyDegisti;
  void Function(String)? hata;

  AudioRecorder? _kayit;
  StreamSubscription<Uint8List>? _mikrofon;
  Completer<void>? _akisBitti;
  ReceivePort? _alici;
  SendPort? _isci;
  Completer<void>? _hazir;
  Completer<DuyulanSesler>? _sonuc;
  int? _artikBayt;
  bool _dinliyor = false;
  bool _kapandi = false;

  bool get dinliyor => _dinliyor;

  Future<void> hazirla() {
    if (_hazir != null) return _hazir!.future;
    final c = _hazir = Completer<void>();
    () async {
      try {
        final dir = await getApplicationSupportDirectory();
        final model = await _varliktanKopyala(
            'assets/quran_lab/$modelAdi', '${dir.path}/$modelAdi', _modelBoyutu);
        final sozluk = await _varliktanKopyala(
            'assets/quran_lab/tokens.txt', '${dir.path}/zipformer_tokens.txt');
        if (_kapandi) return;
        final alici = _alici = ReceivePort();
        alici.listen(_mesaj);
        await Isolate.spawn<List<Object>>(
          _isciGovdesi,
          [alici.sendPort, model, sozluk],
          debugName: 'tilavet-tanima',
          onError: alici.sendPort,
        );
      } catch (e, s) {
        if (!c.isCompleted) c.completeError(e, s);
      }
    }();
    // Başarısız hazırlık kalıcı olmasın; kullanıcı yeniden deneyebilsin.
    return c.future.catchError((Object e, StackTrace s) {
      _hazir = null;
      Error.throwWithStackTrace(e, s);
    });
  }

  static Future<String> _varliktanKopyala(String varlik, String hedef,
      [int? boyut]) async {
    final f = File(hedef);
    if (boyut != null && await f.exists() && await f.length() == boyut) {
      return hedef;
    }
    final veri = await rootBundle.load(varlik);
    if (boyut != null && veri.lengthInBytes != boyut) {
      throw StateError('Ses modeli dosyası eksik veya bozuk.');
    }
    final gecici = File('$hedef.part');
    await gecici.writeAsBytes(
        veri.buffer.asUint8List(veri.offsetInBytes, veri.lengthInBytes),
        flush: true);
    await gecici.rename(hedef);
    return hedef;
  }

  void _mesaj(dynamic m) {
    if (m is! List || m.isEmpty) return;
    switch (m.first) {
      case 'hazir':
        _isci = m[1] as SendPort;
        if (_kapandi) {
          _isci!.send(const ['kapat']);
          return;
        }
        if (!_hazir!.isCompleted) _hazir!.complete();
      case 'ses':
        if (!_kapandi) sesGeldi?.call(_oku(m));
      case 'son':
        final c = _sonuc;
        _sonuc = null;
        if (c != null && !c.isCompleted) c.complete(_oku(m));
      case 'kapandi':
        _alici?.close();
      default:
        final mesaj = m.length > 1 ? '${m[1]}' : '${m.first}';
        final aciklama = m.first == 'hata' ? mesaj : '${m.first}';
        final c = _sonuc;
        if (_hazir != null && !_hazir!.isCompleted) {
          _hazir!.completeError(StateError(aciklama));
        } else if (c != null && !c.isCompleted) {
          _sonuc = null;
          c.completeError(StateError(aciklama));
        } else {
          hata?.call(aciklama);
        }
    }
  }

  static DuyulanSesler _oku(List<dynamic> m) => DuyulanSesler(
      (m[1] as List).cast<String>(), (m[2] as List).cast<double>());

  Future<void> basla() async {
    if (_dinliyor) return;
    await hazirla();
    if (_kapandi) return;
    _artikBayt = null;
    final akis = sesKaynagi?.call() ?? await _mikrofonuAc();
    _isci!.send(const ['basla']);
    _dinliyor = true;
    final bitti = _akisBitti = Completer<void>();
    _mikrofon = akis.listen(
      _paket,
      onError: (Object e) => hata?.call('Mikrofon okunamadı: $e'),
      onDone: () {
        if (!bitti.isCompleted) bitti.complete();
      },
    );
  }

  Future<Stream<Uint8List>> _mikrofonuAc() async {
    final kayit = _kayit ??= AudioRecorder();
    if (!await kayit.hasPermission()) throw const MikrofonIzniYok();
    // Telefon görüşmesi için tasarlanan yankı/gürültü giderme uzatmaları ve
    // genizden gelen sesleri bozabildiğinden kapalıdır; ham ses modele gider.
    return kayit.startStream(const RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: _hiz,
      numChannels: 1,
      autoGain: false,
      echoCancel: false,
      noiseSuppress: false,
      androidConfig: AndroidRecordConfig(
        audioSource: AndroidAudioSource.voiceRecognition,
      ),
    ));
  }

  void _paket(Uint8List paket) {
    var b = paket;
    final artik = _artikBayt;
    if (artik != null) {
      b = Uint8List(paket.length + 1)
        ..[0] = artik
        ..setRange(1, paket.length + 1, paket);
      _artikBayt = null;
    }
    if (b.length.isOdd) _artikBayt = b.last;
    final n = b.length ~/ 2;
    if (n == 0) return;
    final veri = ByteData.sublistView(b);
    final ornek = Float32List(n);
    var guc = 0.0;
    for (var i = 0; i < n; i++) {
      final v = veri.getInt16(i * 2, Endian.little) / 32768.0;
      ornek[i] = v;
      guc += v * v;
    }
    _isci?.send(['pcm', ornek]);
    // -60 dB ile -15 dB arasını göstergeye yay.
    final db = 10 * math.log(guc / n + 1e-10) / math.ln10;
    duzeyDegisti?.call(((db + 60) / 45).clamp(0.0, 1.0).toDouble());
  }

  /// Mikrofonu kapatır, bekleyen bütün sesi işletir ve son hâli döndürür.
  Future<DuyulanSesler> bitir() async {
    if (!_dinliyor) return const DuyulanSesler([], []);
    _dinliyor = false;
    await _kayit?.stop();
    // Mikrofon durduktan sonra yolda kalan paketleri de al.
    await _akisBitti?.future
        .timeout(const Duration(milliseconds: 700), onTimeout: () {});
    await _mikrofon?.cancel();
    _mikrofon = null;
    final c = _sonuc = Completer<DuyulanSesler>();
    _isci!.send(const ['bitir']);
    return c.future.timeout(const Duration(minutes: 2));
  }

  Future<void> kapat() async {
    if (_kapandi) return;
    _kapandi = true;
    _dinliyor = false;
    sesGeldi = null;
    duzeyDegisti = null;
    hata = null;
    try {
      await _kayit?.stop();
    } catch (_) {/* zaten durmuş */}
    await _mikrofon?.cancel();
    await _kayit?.dispose();
    // Model kendi isolate'inde, işlediği paketten sonra serbest bırakılır.
    if (_isci != null) {
      _isci!.send(const ['kapat']);
    } else if (_hazir == null) {
      _alici?.close();
    }
  }
}

void _isciGovdesi(List<Object> arg) {
  final ana = arg[0] as SendPort;
  final istek = ReceivePort();
  final sherpa.OnlineRecognizer tanima;
  try {
    sherpa.initBindings();
    tanima = sherpa.OnlineRecognizer(sherpa.OnlineRecognizerConfig(
      model: sherpa.OnlineModelConfig(
        zipformer2Ctc:
            sherpa.OnlineZipformer2CtcModelConfig(model: arg[1] as String),
        tokens: arg[2] as String,
        numThreads: 2,
        debug: false,
      ),
      feat: const sherpa.FeatureConfig(sampleRate: 16000, featureDim: 80),
      decodingMethod: 'greedy_search',
      enableEndpoint: false,
    ));
  } catch (e) {
    ana.send(['hata', 'Ses modeli açılamadı: $e']);
    istek.close();
    return;
  }

  sherpa.OnlineStream? akis;
  var bildirilen = 0;

  void isle(sherpa.OnlineStream a) {
    while (tanima.isReady(a)) {
      tanima.decode(a);
    }
  }

  (List<String>, List<double>) oku(sherpa.OnlineStream a) {
    final r = tanima.getResult(a);
    final birim = <String>[], zaman = <double>[];
    for (var i = 0; i < r.tokens.length; i++) {
      final t = r.tokens[i];
      if (t == '<blank>' || t == kSilenceSymbol) continue;
      birim.add(t);
      zaman.add(i < r.timestamps.length ? r.timestamps[i] : 0.0);
    }
    return (birim, zaman);
  }

  istek.listen((dynamic m) {
    final mesaj = m as List;
    try {
      switch (mesaj.first) {
        case 'basla':
          akis?.free();
          akis = tanima.createStream();
          bildirilen = 0;
        case 'pcm':
          final a = akis;
          if (a == null) return;
          a.acceptWaveform(
              samples: mesaj[1] as Float32List, sampleRate: 16000);
          if (!tanima.isReady(a)) return;
          isle(a);
          final (b, z) = oku(a);
          if (b.length != bildirilen) {
            bildirilen = b.length;
            ana.send(['ses', b, z]);
          }
        case 'bitir':
          final a = akis;
          if (a == null) {
            ana.send(['son', <String>[], <double>[]]);
            return;
          }
          // Son kelimenin modelden çıkması için kısa sessizlik eklenir.
          a.acceptWaveform(samples: Float32List(16000), sampleRate: 16000);
          a.inputFinished();
          isle(a);
          final (b, z) = oku(a);
          a.free();
          akis = null;
          ana.send(['son', b, z]);
        case 'kapat':
          akis?.free();
          akis = null;
          tanima.free();
          ana.send(const ['kapandi']);
          istek.close();
      }
    } catch (e) {
      ana.send(['hata', '$e']);
    }
  });
  ana.send(['hazir', istek.sendPort]);
}
