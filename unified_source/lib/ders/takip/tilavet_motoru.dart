import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import 'canli_tanima.dart';
import 'hareke_dinleyici.dart';

/// Modelin o ana kadar duyduğu harflerin tamamı. Son kelimeler, okuma
/// sürdükçe düzelebilir.
class DuyulanSesler {
  final List<String> harfler;

  /// Bölüm bölüm hareke ve tecvid dinlemesi; yalnız ders bitince dolar.
  final List<OkunusParcasi> okunuslar;
  const DuyulanSesler(this.harfler, [this.okunuslar = const []]);
}

/// [DuyulanSesler.harfler] içindeki bir bölümün harekeli hâli.
class OkunusParcasi {
  final int ilk, son;
  final bool nefesleBasladi, nefesleBitti;
  final DuyulanOkunus okunus;
  const OkunusParcasi(this.ilk, this.son, this.nefesleBasladi,
      this.nefesleBitti, this.okunus);
}

class MikrofonIzniYok implements Exception {
  const MikrofonIzniYok();
}

/// Mikrofonu dinler ve Kur'an ses modelini ayrı bir isolate'te çalıştırır.
///
/// Model arayüzle aynı iş parçacığında çalışırsa ekran takılır, ses birikir
/// ve ders bitirilirken bekleyen son kelimeler kaybolur. Burada her ses
/// paketi sırayla işlenir; [bitir] kuyruk tamamen boşalmadan dönmez.
class TilavetMotoru {
  /// [sesKaynagi] yalnız testlerde mikrofonun yerine geçer.
  TilavetMotoru({this.sesKaynagi, this.harekeDinle = true});

  /// Hareke ve tecvid de dinlensin mi? Ayet aramada gerekmez.
  final bool harekeDinle;
  final Stream<Uint8List> Function()? sesKaynagi;

  static const _harekeBoyutu = 23173931;
  static const _modelBoyutu = 36081762;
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

  // Hareke dinlemesi canlı takibi bekletmesin diye ayrı bir isolate'tedir.
  SendPort? _harekeci;
  bool _harekeKuruluyor = false;
  int _bekleyenParca = 0;
  final List<List<dynamic>> _parcaKuyrugu = [];
  final List<OkunusParcasi> _okunuslar = [];
  Completer<void>? _parcalarBitti;
  bool _kapandi = false;

  bool get dinliyor => _dinliyor;

  Future<void> hazirla() {
    if (_hazir != null) return _hazir!.future;
    final c = _hazir = Completer<void>();
    () async {
      try {
        final dir = await getApplicationSupportDirectory();
        final klasor = await Directory('${dir.path}/quran_asr_small')
            .create(recursive: true);
        // Önceki sürümün artık kullanılmayan 70 MB'lık modeli yer kaplamasın.
        final eski = File('${dir.path}/zipformer_p_arabic_v3.1.int8.onnx');
        if (await eski.exists()) await eski.delete();
        final model = await _varliktanKopyala(
            'assets/asr/model.int8.onnx', '${klasor.path}/model.int8.onnx',
            _modelBoyutu);
        final sozluk = await _varliktanKopyala(
            'assets/asr/tokens.txt', '${klasor.path}/tokens.txt');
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
        if (harekeDinle) _harekeciyiKur();
      case 'harekehazir':
        _harekeci = m[1] as SendPort;
        if (_kapandi) {
          _harekeci!.send(const ['kapat']);
          return;
        }
        _parcaKuyrugu
          ..forEach(_harekeci!.send)
          ..clear();
      case 'harekeyok':
        // Hareke modeli açılmazsa ders yalnız kelime ve harf kontrolüyle sürer.
        _harekeKuruluyor = false;
        _harekeci = null;
        _parcaKuyrugu.clear();
        _bekleyenParca = 0;
        _parcaKontrol();
      case 'parca':
        if (_kapandi || !_harekeKuruluyor) return;
        _bekleyenParca++;
        final p = ['dinle', _ders, ...m.skip(1)];
        final h = _harekeci;
        h == null ? _parcaKuyrugu.add(p) : h.send(p);
      case 'okunus':
        if (m[1] != _ders) return;
        _bekleyenParca--;
        if (m[6] != null) {
          _okunuslar.add(OkunusParcasi(
              m[2] as int, m[3] as int, m[4] as bool, m[5] as bool,
              DuyulanOkunus(m[6] as String, (m[7] as List).cast<double>())));
        }
        _parcaKontrol();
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

  int _ders = 0;

  void _parcaKontrol() {
    final c = _parcalarBitti;
    if (_bekleyenParca <= 0 && c != null && !c.isCompleted) c.complete();
  }

  Future<void> _harekeciyiKur() async {
    if (_harekeKuruluyor || _kapandi) return;
    _harekeKuruluyor = true;
    try {
      final dir = await getApplicationSupportDirectory();
      final klasor =
          await Directory('${dir.path}/hareke').create(recursive: true);
      final model = await _varliktanKopyala('assets/hareke/model-int8.onnx',
          '${klasor.path}/model-int8.onnx', _harekeBoyutu);
      if (_kapandi) return;
      await Isolate.spawn<List<Object>>(
          _harekeciGovdesi, [_alici!.sendPort, model],
          debugName: 'hareke-dinleme');
    } catch (_) {
      _mesaj(const ['harekeyok']);
    }
  }

  static DuyulanSesler _oku(List<dynamic> m) =>
      DuyulanSesler((m[1] as List).cast<String>());

  Future<void> basla() async {
    if (_dinliyor) return;
    await hazirla();
    if (_kapandi) return;
    _artikBayt = null;
    final akis = sesKaynagi?.call() ?? await _mikrofonuAc();
    _ders++;
    _bekleyenParca = 0;
    _parcaKuyrugu.clear();
    _okunuslar.clear();
    _isci!.send(['basla', harekeDinle]);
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
    if (!_dinliyor) return const DuyulanSesler([]);
    _dinliyor = false;
    await _kayit?.stop();
    // Mikrofon durduktan sonra yolda kalan paketleri de al.
    await _akisBitti?.future
        .timeout(const Duration(milliseconds: 700), onTimeout: () {});
    await _mikrofon?.cancel();
    _mikrofon = null;
    final c = _sonuc = Completer<DuyulanSesler>();
    _isci!.send(const ['bitir']);
    final sesler = await c.future.timeout(const Duration(minutes: 2));
    if (_bekleyenParca > 0) {
      final p = _parcalarBitti = Completer<void>();
      // Yavaş telefonda hareke sonucu gecikirse eldekiyle yetinilir.
      await p.future.timeout(const Duration(seconds: 45), onTimeout: () {});
      _parcalarBitti = null;
    }
    return DuyulanSesler(sesler.harfler, List.of(_okunuslar));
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
    _harekeci?.send(const ['kapat']);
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
  final sherpa.OfflineRecognizer tanima;
  try {
    sherpa.initBindings();
    tanima = sherpa.OfflineRecognizer(sherpa.OfflineRecognizerConfig(
      model: sherpa.OfflineModelConfig(
        zipformerCtc:
            sherpa.OfflineZipformerCtcModelConfig(model: arg[1] as String),
        tokens: arg[2] as String,
        numThreads: 2,
        debug: false,
      ),
    ));
  } catch (e) {
    ana.send(['hata', 'Ses modeli açılamadı: $e']);
    istek.close();
    return;
  }

  List<(double, String)> coz(Float32List ses) {
    final a = tanima.createStream();
    try {
      a.acceptWaveform(samples: ses, sampleRate: 16000);
      tanima.decode(a);
      final r = tanima.getResult(a);
      return [
        for (var i = 0; i < r.tokens.length; i++)
          (i < r.timestamps.length ? r.timestamps[i] : 0.0, r.tokens[i]),
      ];
    } finally {
      a.free();
    }
  }

  CanliTanima? canli;
  var sirada = false;

  void isle() {
    sirada = false;
    final c = canli;
    if (c == null) return;
    try {
      if (c.isle()) ana.send(['ses', c.harfler]);
    } catch (e) {
      ana.send(['hata', '$e']);
    }
  }

  istek.listen((dynamic m) {
    final mesaj = m as List;
    try {
      switch (mesaj.first) {
        case 'basla':
          canli = CanliTanima(coz,
              parcaBitti: mesaj[1] == true
                  ? (p) => ana.send([
                        'parca', p.ilk, p.son, p.nefesleBasladi, //
                        p.nefesleBitti, p.ses,
                      ])
                  : null);
        case 'pcm':
          canli?.ekle(mesaj[1] as Float32List);
          // Birikmiş bütün ses paketleri alınsın, sonra tek seferde işlensin.
          if (!sirada) {
            sirada = true;
            Timer.run(isle);
          }
        case 'bitir':
          final c = canli;
          canli = null;
          c?.isle(bitti: true);
          ana.send(['son', c?.harfler ?? <String>[]]);
        case 'kapat':
          canli = null;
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

void _harekeciGovdesi(List<Object> arg) {
  final ana = arg[0] as SendPort;
  final istek = ReceivePort();
  final HarekeDinleyici model;
  try {
    model = HarekeDinleyici(arg[1] as String);
  } catch (_) {
    ana.send(const ['harekeyok']);
    istek.close();
    return;
  }
  istek.listen((dynamic m) {
    final mesaj = m as List;
    if (mesaj.first == 'kapat') {
      model.kapat();
      istek.close();
      return;
    }
    DuyulanOkunus? o;
    try {
      o = model.dinle(mesaj[6] as Float32List);
    } catch (_) {/* Bu bölümün harekesi değerlendirilmez. */}
    ana.send(['okunus', ...mesaj.sublist(1, 6), o?.sesler, o?.olasilik]);
  });
  ana.send(['harekehazir', istek.sendPort]);
}
