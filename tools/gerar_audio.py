#!/usr/bin/env python3
"""Sintetiza todos os sons originais do jogo em assets/audio/*.ogg (numpy + ffmpeg). Nenhuma amostra de terceiros."""
import os, subprocess, sys
import numpy as np
SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
rng = np.random.default_rng(7)
def t(d): return np.arange(int(d * SR)) / SR
def env(n, a=.004, r=None, k=5):
    x = np.arange(n) / SR; e = np.exp(-k * x / (n / SR)); na = max(1, int(a * SR)); e[:na] *= np.linspace(0, 1, na)
    nf = min(n, int(.01 * SR)); e[-nf:] *= np.linspace(1, 0, nf); return e
def osc(f, d, forma="sin"):
    f = np.full(int(d * SR), f, float) if np.isscalar(f) else np.interp(np.linspace(0, 1, int(d * SR)), np.linspace(0, 1, len(f)), f)
    p = np.cumsum(f) / SR; s = np.sin(2 * np.pi * p)
    if forma == "quad": return np.tanh(4 * s) * .8
    if forma == "tri": return 2 / np.pi * np.arcsin(s)
    if forma == "serra": return 2 * (p % 1) - 1
    return s
def nota(f, d, forma="sin", k=5, a=.004): x = osc(f, d, forma); return x * env(len(x), a, k=k)
def ruido(d, lo=200, hi=6000):
    n = int(d * SR); F = np.fft.rfft(rng.standard_normal(n)); fr = np.fft.rfftfreq(n, 1 / SR)
    F *= np.exp(-(np.minimum(fr / lo, 1) - 1) ** 2 * 9) * (1 / (1 + (fr / hi) ** 4)); x = np.fft.irfft(F, n); return x / (np.abs(x).max() + 1e-9)
def junta(*p):
    fim = max(int(o * SR) + len(x) for o, x in p); y = np.zeros(fim)
    for o, x in p: i = int(o * SR); y[i:i + len(x)] += x
    return y
M = lambda n: 440 * 2 ** ((n - 69) / 12)
def sino(f, d, k=5): return nota(f, d, k=k) + .4 * nota(f * 2.76, d, k=k * 2) + .2 * nota(f * 5.4, d, k=k * 3)
def cacarejo(f, d): x = osc([f, f * 1.6, f * 1.1, f * .8], d, "serra"); fm = 1 + .5 * osc(31, d); return x * fm * np.sin(np.pi * np.linspace(0, 1, len(x))) ** .6
S = {}
S["bipe"] = nota(1960, .11, "quad", 2) * .6
S["erro"] = junta((0, nota(220, .16, "quad", 2)), (.17, nota(165, .26, "quad", 3))) * .6
S["gaveta"] = junta((0, sino(2100, .5)), (.05, sino(2640, .6)), (.12, ruido(.12, 800, 5000) * env(int(.12 * SR)) * .7), (.2, nota(110, .15, k=6)))
S["moeda"] = junta((0, sino(1568, .12)), (.07, sino(2093, .4)))
S["ploc"] = nota([300, 900, 700], .09, k=3)
S["pancada"] = junta((0, nota([190, 60], .3, k=6) * 1.2), (0, ruido(.09, 100, 2500) * env(int(.09 * SR), k=6)))
S["arremesso"] = ruido(.32, 700, 4000) * np.sin(np.pi * np.linspace(0, 1, int(.32 * SR))) ** 2
S["esfregar"] = junta((0, ruido(.17, 1500, 6000) * np.hanning(int(.17 * SR))), (.17, ruido(.2, 1000, 5000) * np.hanning(int(.2 * SR))))
S["cesta"] = junta(*[(i * .075, nota(M(n), .28, "tri", 4)) for i, n in enumerate((72, 76, 79, 84))], (.3, sino(M(88), .7) * .6))
S["tombo"] = junta((0, nota([900, 200], .38, "tri", 1.2)), (.38, nota([150, 50], .3, k=6) * 1.3), (.38, ruido(.12, 80, 1800) * env(int(.12 * SR))), (.55, nota([420, 300], .16, "tri") * .6))
S["vidro"] = junta(*[(rng.random() * .22, sino(rng.uniform(2400, 5200), .3, 9) * .4) for _ in range(14)], (0, ruido(.1, 3000, 9000) * env(int(.1 * SR))))
S["galinha"] = junta((0, cacarejo(420, .1)), (.14, cacarejo(430, .1)), (.28, cacarejo(410, .1)), (.42, cacarejo(520, .36) * 1.2)) * .7
S["melancia"] = junta((0, nota([140, 40], .5, k=5) * 1.3), (0, ruido(.5, 90, 1500) * env(int(.5 * SR), k=4)), (.12, ruido(.5, 500, 3500) * env(int(.5 * SR), k=6) * .6))
toque = (osc(1050, .4) + osc(1320, .4)) * (osc(22, .4, "quad") * .5 + .5) * .5
S["telefone"] = junta((0, toque), (.55, toque))
S["porta"] = junta((0, sino(M(76), .5)), (.24, sino(M(72), .8)))
S["buzina"] = junta((0, (osc(294, .22, "serra") + osc(370, .22, "serra")) * .5), (.3, (osc(294, .5, "serra") + osc(370, .5, "serra")) * .5))
S["sirene"] = osc([600, 1100, 600, 1100, 600], 1.3, "tri") * np.minimum(1, np.linspace(6, 0, int(1.3 * SR)))
S["forno"] = junta((0, sino(M(84), .7)), (.02, ruido(.4, 2000, 7000) * env(int(.4 * SR)) * .2))
S["apagao"] = nota([260, 40], 1.0, "serra", 1.6) * .8
S["energia"] = junta((0, ruido(.05, 500, 5000)), (.04, osc([50, 240], .6, "serra") * np.linspace(.2, .8, int(.6 * SR)) * env(int(.6 * SR), k=1)))
S["rangido"] = osc([1500, 1750, 1480], .16, "serra") * np.hanning(int(.16 * SR)) * (.6 + .4 * osc(90, .16)) * .5
S["conquista"] = junta(*[(o, nota(M(n), d, "tri", 3) + .4 * nota(M(n + 12), d, "sin", 4)) for o, n, d in ((0, 67, .18), (.12, 72, .18), (.24, 76, .18), (.36, 79, .8), (.36, 84, .8))])
S["estrela"] = junta((0, sino(M(79), .3)), (.08, sino(M(91), .7)))
def musica(bpm, comp=16):
    """Bossa-mambo de supermercado: baixo, violão sincopado, sininho, chocalho e bumbo. Laço exato."""
    b = 60 / bpm; total = comp * 4 * b; y = np.zeros(int(round(total * SR)) + SR)
    def por(o, x, g): i = int(round(o * SR)); y[i:i + len(x)] += x[: len(y) - i] * g
    acordes = [(48, (60, 64, 67, 71)), (45, (60, 64, 67, 69)), (50, (60, 65, 69, 72)), (43, (59, 65, 67, 71)), (48, (60, 64, 67, 71)), (52, (59, 62, 67, 68)), (53, (57, 60, 64, 69)), (43, (59, 62, 65, 68))]
    tema = {0: (76, 1), 1.5: (79, .5), 2: (76, .5), 2.5: (74, .5), 3: (72, 1), 4: (69, 1), 5.5: (72, .5), 6: (74, 1.5), 8: (77, 1), 9.5: (81, .5), 10: (79, .5), 10.5: (77, .5), 11: (74, 1), 12: (71, .75), 13: (74, .75), 14: (79, 1.5)}
    for c in range(comp):
        baixo, ac = acordes[c % 8]; o = c * 4 * b
        for q, n in ((0, 0), (1.5, 7), (2, 7), (3.5, 0)): por(o + q * b, nota(M(baixo - 12 + n), .5 * b * 1.6, "tri", 3), .34)
        for q in (0, .5, 1.5, 2.5, 3): [por(o + q * b, nota(M(n), .28, "tri", 6), .075) for n in ac]
        for q in range(8): por(o + q * b / 2, ruido(.05, 5000, 9000) * env(int(.05 * SR), k=6), .05 if q % 2 else .09)
        for q in (0, 2, 3.5): por(o + q * b, nota([120, 45], .16, k=5), .3)
        for q in (1, 2.5): por(o + q * b, ruido(.04, 900, 3000) * env(int(.04 * SR), k=7), .12)
    for rep in range(comp // 4):
        if rep % 4 == 2: continue
        for q, (n, d) in tema.items(): por((rep * 16 + q) * b, junta((0, nota(M(n + (12 if rep % 4 == 3 else 0)), d * b * 1.3, "sin", 3)), (0, .3 * nota(M(n) * 4, .1, k=8))), .16)
    n = int(round(total * SR)); y[: len(y) - n] += y[n:]; return y[:n]
S["musica"] = musica(112, 20)
S["musica_rapida"] = musica(152, 24)
amb = ruido(12, 150, 900) * .5 + ruido(12, 60, 200) * .4; f = int(1.5 * SR); amb[:f] = amb[:f] * np.linspace(0, 1, f) + amb[-f:] * np.linspace(1, 0, f); S["ambiente"] = amb[:-f] * .5
os.makedirs(OUT, exist_ok=True)
ruim = 0
for nome, x in S.items():
    x = x - x.mean(); x = x / np.abs(x).max() * (.5 if nome == "ambiente" else .8)
    p = subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", f"{OUT}/{nome}.ogg"], input=x.astype("<f4").tobytes())
    d = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", f"{OUT}/{nome}.ogg", "-f", "f32le", "-ac", "1", "-"], capture_output=True).stdout
    y = np.frombuffer(d, "<f4"); pico = np.abs(y).max(); ok = p.returncode == 0 and pico < .99 and abs(len(y) - len(x)) < 3000; ruim += not ok
    print(f"{nome:14s} {len(y) / SR:6.2f}s pico {pico:.2f} rms {np.sqrt((y ** 2).mean()):.3f} {'ok' if ok else 'RUIM'}")
sys.exit(bool(ruim))
