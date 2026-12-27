"""Compone y sintetiza la música (original, estilo 8 bits). Uso: python tools/gen_music.py"""
import math, os, random, struct, wave
from concurrent.futures import ProcessPoolExecutor
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
R = 22050
N = {n: i for i, n in enumerate("C C# D D# E F F# G G# A A# B".split())}
def hz(s): return 440 * 2 ** ((N[s[:-1]] + 12 * (int(s[-1]) + 1) - 69) / 12)
CH = {"Am": "A C E", "F": "F A C", "C": "C E G", "G": "G B D", "Dm": "D F A", "E": "E G# B", "Em": "E G B", "Bb": "A# D F"}

# Melodía: 8 corcheas por compás; "-" alarga, "." silencia. Batería: 16 semicorcheas (K bombo, S caja, h plato).
SONGS = {
 "gym": dict(bpm=92, duty=.25, chords="Am F C G Am F Dm E".split(), arp=.10, lead=.17, bass="r...r.o.r...r.r.", drums="K.h.S.h.K.hKS.h.",
  mel="E4 - A4 - C5 B4 A4 -|F4 - A4 - C5 - A4 -|G4 - C5 - E5 D5 C5 -|B4 - G4 - D4 - . .|E4 - A4 - C5 B4 A4 C5|D5 - C5 - A4 - F4 -|D4 - F4 - A4 - D5 C5|B4 - G#4 - E4 - - ."),
 "story": dict(bpm=66, duty=.5, chords="Am Em F C Dm Am F E".split(), arp=.12, lead=.13, bass="r.......o.......", drums="................",
  mel="A4 - - - C5 - B4 -|G4 - - - E4 - - -|A4 - - - C5 - D5 -|E5 - - - - - . .|F5 - E5 - D5 - C5 -|E5 - C5 - A4 - - -|A4 - G4 - F4 - A4 -|G#4 - - - - - . ."),
 "fuerza": dict(bpm=100, duty=.125, chords="Am Am F G Am Am Dm E".split(), arp=.05, lead=.16, bass="r.r...r.r.r...o.", drums="K...S..KK.K.S...",
  mel="A4 . A4 . C5 . A4 .|E4 - - . G4 . A4 .|F4 . A4 . C5 . A4 .|G4 - - . B4 . D5 .|E5 . E5 . D5 . C5 .|A4 - - . C5 . E5 .|F5 . D5 . A4 . D5 .|E5 - - - B4 - G#4 -"),
 "cardio": dict(bpm=132, duty=.25, chords="C G Am F C G F G".split(), arp=.09, lead=.15, bass="r.o.r.o.r.o.r.o.", drums="K.h.S.h.K.h.S.hh",
  mel="E5 - G5 - E5 D5 C5 -|D5 - B4 - G4 - B4 D5|C5 - E5 - A5 G5 E5 -|F5 - E5 - C5 - A4 -|G4 - C5 - E5 - G5 -|D5 - G5 - F5 E5 D5 -|C5 - A4 - F4 A4 C5 F5|G5 - D5 - B4 - . ."),
 "fight": dict(bpm=148, duty=.125, chords="Am Am F E Am C Dm E".split(), arp=.08, lead=.17, bass="r.rrr.rrr.rro.o.", drums="K.hKS.h.K.KKS.hS",
  mel="A4 C5 E5 A5 G5 E5 D5 C5|A4 - E5 - D5 C5 D5 E5|F5 - C5 - A4 C5 F5 A5|G#5 - E5 - B4 - G#4 -|A5 - G5 - E5 G5 A5 -|G5 E5 C5 E5 G5 - E5 -|F5 D5 A4 D5 F5 - A5 -|G#5 B5 G#5 E5 B4 E5 G#5 B5"),
 "cold": dict(bpm=56, duty=.5, chords="Am F Am E".split(), arp=.07, lead=.10, bass="r...............", drums="................",
  mel="E5 - - - . . C5 -|A4 - - - - - . .|. . E5 - D5 - C5 -|B4 - - - - - . ."),
}
def make(item):
    name, s = item; rnd = random.Random(name)
    beat = 60 / s["bpm"]; bars = s["mel"].split("|"); reps = 2 if len(bars) * 4 * beat < 24 else 1
    total = int(len(bars) * reps * 4 * beat * R); buf = [0.0] * total
    # el sobrante de cada nota cae al principio: el bucle no hace clic
    def tone(t, dur, f, vol, kind, duty=.5, decay=2.5):
        a, n = int(t * R), int(dur * R); rel = max(1, int(.03 * R))
        for i in range(n):
            x = i / R; p = (f * (x + (.0012 * math.sin(35 * x) / 6 if kind == "sq" else 0))) % 1
            v = (1 if p < duty else -1) - (2 * duty - 1) if kind == "sq" else 4 * abs(p - .5) - 1
            buf[(a + i) % total] += v * vol * min(1, i / 60) * math.exp(-decay * x) * min(1, (n - i) / rel)
    def drum(t, k):
        a = int(t * R); n = int({"K": .16, "S": .13, "h": .035}[k] * R)
        for i in range(n):
            x = i / R
            v = math.sin(2 * math.pi * (45 * x + 5.5 * (1 - math.exp(-28 * x)))) * .55 * math.exp(-16 * x) if k == "K" else rnd.uniform(-1, 1) * ((.24 * math.exp(-24 * x)) if k == "S" else .07 * math.exp(-60 * x))
            buf[(a + i) % total] += v
    for rep in range(reps):
        for b, bar in enumerate(bars):
            t0 = (rep * len(bars) + b) * 4 * beat; tri = CH[s["chords"][b]].split()
            for i, c in enumerate(s["bass"]):
                if c != ".": tone(t0 + i * beat / 4, beat * (.45 if s["bpm"] > 80 else 1.8), hz(tri[0] + ("2" if c == "r" else "3")), .30, "tri", decay=1.5)
            for i in range(8 if s["bpm"] < 90 else 16):
                st = beat / 2 if s["bpm"] < 90 else beat / 4
                tone(t0 + i * st, st * .9, hz(tri[i % 3] + ("4" if i % 6 < 3 else "5")), s["arp"] * (.7 if rep == 0 else 1), "sq", .125, 6)
            ns = bar.split(); i = 0
            while i < 8:
                j = i + 1
                while j < 8 and ns[j] == "-": j += 1
                if ns[i] not in ".-":
                    tone(t0 + i * beat / 2, (j - i) * beat / 2 * .95, hz(ns[i]), s["lead"], "sq", s["duty"], 1.6)
                    tone(t0 + (i + .75) * beat / 2, (j - i) * beat / 2 * .9, hz(ns[i]), s["lead"] * .28, "sq", s["duty"], 2.2)
                i = j
            for i, c in enumerate(s["drums"]):
                if c != ".": drum(t0 + i * beat / 4, c)
    pk = max(abs(v) for v in buf); lp = 0.0; out = bytearray()
    for v in buf:
        lp += .55 * (v - lp); out += struct.pack("<h", int(lp / pk * 26000))
    with wave.open(os.path.join(OUT, f"music_{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes(bytes(out))
    rms = math.sqrt(sum(v * v for v in buf) / total) / pk
    return f"{name}: {total / R:.1f} s, rms {rms:.2f}"
if __name__ == "__main__":
    for bar_check in SONGS.values():
        assert all(len(b.split()) == 8 for b in bar_check["mel"].split("|")) and len(bar_check["drums"]) == 16 == len(bar_check["bass"])
        assert len(bar_check["chords"]) == len(bar_check["mel"].split("|"))
    with ProcessPoolExecutor(3) as ex: print(*ex.map(make, SONGS.items()), sep="\n")
