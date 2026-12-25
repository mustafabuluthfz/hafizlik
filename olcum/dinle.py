"""Hareke/tecvid modelinin ne duyduğunu yazar (geçici ölçüm; uygulamaya girmez)."""
import base64, json, subprocess, zlib, urllib.request
import numpy as np, onnxruntime as ort
SR = 16000; LEAD = int(SR * .4)
cfg = json.load(open('config.json'))
S = ort.InferenceSession('int8.onnx', providers=['CPUExecutionProvider'])

def filtre():
    # Whisper'ın 80 bantlı Slaney mel süzgeci.
    f = np.linspace(0, SR / 2, 201)
    def mel2hz(m): return np.where(m >= 15, 1000 * np.exp(np.log(6.4) / 27 * (m - 15)), m * 200 / 3)
    p = mel2hz(np.linspace(0, 15 + np.log(8) * 27 / np.log(6.4), 82))
    M = np.zeros((80, 201))
    for i in range(80):
        a, b, c = p[i:i + 3]
        M[i] = np.maximum(0, np.minimum((f - a) / (b - a), (c - f) / (c - b))) * 2 / (c - a)
    return M
MEL = filtre(); W = np.hanning(401)[:-1]

def mel(a):
    x = np.pad(a, 200, mode='reflect')
    fr = np.lib.stride_tricks.sliding_window_view(x, 400)[::160] * W
    P = np.abs(np.fft.rfft(fr, 400)) ** 2
    m = np.log10(np.maximum(MEL @ P[:-1].T, 1e-10))
    return ((np.maximum(m, m.max() - 8) + 4) / 4).astype(np.float32)

def duy(a):
    a = np.concatenate([np.zeros(LEAD, np.float32), a.astype(np.float32), np.zeros(LEAD, np.float32)])
    m = mel(a); m = m[:, :min(3000, m.shape[1] // 2 * 2)]
    lp = S.run(None, {'mel': m[None], 'riwaya': np.array([0], np.int64)})[0][0]
    o, pr, tm, on = '', [], [], 0
    for t, i in enumerate(lp.argmax(-1)):
        if i != on and i: o += cfg['phonemes'][i - 1]; pr.append(int(100 * np.exp(lp[t, i]))); tm.append(round(t * .02 - .4, 2))
        on = i
    return o, pr, tm

def oku(b):
    r = subprocess.run(['ffmpeg', '-v', 'error', '-i', '-', '-ac', '1', '-ar', str(SR), '-f', 's16le', '-'], input=b, capture_output=True, check=True)
    return np.frombuffer(r.stdout, '<i2').astype(np.float32) / 32768

def yaz(ad, v):
    b = base64.b64encode(zlib.compress(json.dumps(v, ensure_ascii=False).encode(), 9)).decode()
    for i in range(0, len(b), 30000): print('VERI', ad, b[i:i + 30000])

try:
    from faster_whisper.feature_extractor import FeatureExtractor
    a = np.random.default_rng(0).normal(0, .1, SR * 3).astype(np.float32)
    b = FeatureExtractor(feature_size=80)(a, padding=0); m = mel(a); n = min(b.shape[1], m.shape[1])
    print('MEL', b.shape, m.shape, float(np.abs(b[:, :n] - m[:, :n]).max()))
except Exception as e: print('MEL denetlenemedi', repr(e)[:300])

K = 'https://raw.githubusercontent.com/semarketir/quranjson/master/source/audio'
son = {}
for s, n in ((1, 7), (2, 30), (18, 26), (20, 40), (25, 25), (67, 30), (79, 46)):
    for i in range(1, n + 1):
        try: x = oku(urllib.request.urlopen(f'{K}/{s:03d}/{i:03d}.mp3', timeout=30).read())
        except Exception: continue
        if len(x) < SR * 29: son[f'{s}:{i}'] = duy(x)
yaz('kari', son)

from datasets import load_dataset, Audio
try:
    D = load_dataset('obadx/qdat_bench'); print('SET', D)
    c = []
    for b in D:
        d = D[b]; ses = [k for k, f in d.features.items() if isinstance(f, Audio)]
        for k in ses: d = d.cast_column(k, Audio(decode=False))
        for r in d:
            a = r[ses[0]]; x = oku(a['bytes'] or open(a['path'], 'rb').read())
            c.append([b, {k: (v if isinstance(v, (int, float, str, bool, type(None))) else str(v)) for k, v in r.items() if k not in ses}, duy(x[:SR * 29])])
    yaz('qdat', c)
except Exception as e: print('HATA', repr(e)[:600])
