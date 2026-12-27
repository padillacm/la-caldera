"""Genera sprites, fondos, fuente pixel y sonidos. Uso: python tools/gen_assets.py"""
import math, os, random, struct, wave, zlib
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
os.makedirs(OUT, exist_ok=True)
random.seed(7)

def hx(s): return (int(s[0:2],16), int(s[2:4],16), int(s[4:6],16), 255)
def mul(c, k): return tuple(max(0, min(255, int(v*k))) for v in c[:3]) + (255,)

class Img:
    def __init__(s, w, h, c=(0,0,0,0)): s.w, s.h, s.p = w, h, [c]*(w*h)
    def put(s, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < s.w and 0 <= y < s.h: s.p[y*s.w+x] = c
    def get(s, x, y): return s.p[y*s.w+x] if 0 <= x < s.w and 0 <= y < s.h else (0,0,0,0)
    def rect(s, x, y, w, h, c):
        for j in range(y, y+h):
            for i in range(x, x+w): s.put(i, j, c)
    def disc(s, x, y, r, c):
        for j in range(int(y-r)-1, int(y+r)+2):
            for i in range(int(x-r)-1, int(x+r)+2):
                if (i-x)**2 + (j-y)**2 <= r*r+.3: s.put(i, j, c)
    def limb(s, a, b, r, c, r2=None):
        r2 = r if r2 is None else r2
        n = int(max(abs(b[0]-a[0]), abs(b[1]-a[1]))*2)+1
        for col, off, k in ((mul(c,.72),0,1), (c,-.6,.72)):
            for i in range(n+1):
                t = i/n
                s.disc(a[0]+(b[0]-a[0])*t+off, a[1]+(b[1]-a[1])*t+off, (r+(r2-r)*t)*k, col)
    def blit(s, o, x, y):
        for j in range(o.h):
            for i in range(o.w):
                c = o.get(i, j)
                if c[3]: s.put(x+i, y+j, c)
    def outline(s, c):
        q = s.p[:]
        for y in range(s.h):
            for x in range(s.w):
                if not s.get(x,y)[3] and any(s.get(x+a,y+b)[3] for a,b in ((1,0),(-1,0),(0,1),(0,-1))): q[y*s.w+x] = c
        s.p = q
    def save(s, name):
        raw = b"".join(b"\0"+b"".join(bytes(c) for c in s.p[y*s.w:(y+1)*s.w]) for y in range(s.h))
        def ch(t, d): return struct.pack(">I",len(d))+t+d+struct.pack(">I",zlib.crc32(t+d))
        with open(os.path.join(OUT,name),"wb") as f:
            f.write(b"\x89PNG\r\n\x1a\n"+ch(b"IHDR",struct.pack(">IIBBBBB",s.w,s.h,8,6,0,0,0))+ch(b"IDAT",zlib.compress(raw,9))+ch(b"IEND",b""))

# ---------- Personajes: esqueleto por pose, 64x64, mirando a la derecha ----------
# cabeza, cuello, cadera, (codo, mano) atrás y delante, (rodilla, pie) atrás y delante
def pose(h, n, c, eb, mb, ef, mf, kb, pb, kf, pf): return locals()
G = 59
POSES = [
 pose((33,15),(31,22),(29,39),(26,29),(34,25),(36,30),(41,24),(25,48),(21,G),(34,48),(37,G)),   # 0 idle A
 pose((33,16),(31,23),(29,40),(26,30),(34,26),(36,31),(41,25),(25,49),(21,G),(34,49),(37,G)),   # 1 idle B
 pose((35,16),(33,23),(30,39),(27,30),(34,26),(43,25),(54,23),(25,48),(20,G),(37,48),(40,G)),   # 2 jab
 pose((37,17),(35,24),(31,39),(45,25),(56,22),(34,32),(39,27),(27,49),(20,G),(39,48),(42,G)),   # 3 directo
 pose((24,17),(25,24),(28,39),(20,31),(26,27),(31,31),(36,27),(28,49),(27,G),(40,36),(55,31)),  # 4 patada
 pose((22,17),(25,24),(29,39),(20,31),(17,38),(31,32),(35,39),(25,48),(21,G),(35,48),(39,G)),   # 5 golpeado
 pose((9,55),(16,56),(32,56),(20,58),(26,59),(21,53),(29,55),(42,53),(51,58),(43,57),(55,58)),  # 6 KO
 pose((31,18),(30,24),(28,40),(28,32),(35,18),(36,32),(39,19),(24,49),(21,G),(34,49),(37,G)),   # 7 guardia
 pose((34,28),(31,34),(24,47),(37,36),(44,35),(38,37),(46,36),(34,47),(29,G),(36,48),(32,G)),   # 8 sentadilla
 pose((51,37),(45,40),(28,47),(45,49),(46,58),(47,50),(48,58),(18,52),(8,58),(19,53),(9,59)),   # 9 flexión arriba
 pose((51,48),(45,50),(28,53),(39,50),(45,58),(40,51),(48,58),(18,56),(8,58),(19,57),(9,59)),   # 10 flexión abajo
 pose((32,14),(32,21),(32,38),(22,15),(19,5),(42,15),(45,5),(25,48),(19,G),(39,48),(45,G)),     # 11 tijera
 pose((34,14),(32,21),(30,37),(25,28),(29,34),(38,28),(42,22),(27,47),(18,52),(39,43),(36,54)), # 12 trote A
 pose((34,15),(32,22),(30,38),(37,29),(41,23),(26,29),(30,35),(38,44),(35,55),(28,48),(20,54)), # 13 trote B
 pose((36,20),(32,25),(29,40),(31,14),(39,6),(27,33),(29,42),(24,49),(19,G),(37,48),(43,G)),    # 14 estirar
 pose((52,45),(46,48),(28,50),(43,57),(50,58),(45,57),(52,59),(18,54),(8,58),(19,55),(9,59)),   # 15 plancha
 pose((9,55),(16,55),(33,45),(21,58),(28,59),(22,57),(30,59),(43,42),(45,58),(44,43),(47,59)),   # 16 puente
 pose((32,23),(31,30),(30,45),(27,37),(31,42),(35,37),(32,43),(24,56),(13,G),(42,47),(43,G)),    # 17 zancada
]
# piel, pelo, torso, pantalón, guante, zapatilla, peinado, corpulencia
CH = [
 ("d99a6c","2b1b22","e8e0cf","c8472c","e2542f","33303f","corto",1.0),
 ("b97a50","b9bcc8","7a2f3b","2e2b3b","e8a13a","33303f","mono",.95),
 ("c98a5e","5a3420","f0b63a","3d4a6b","8a5a3a","d8d8e0","gorra",.95),
 ("e0ae86","7c2f6a","4a4458","22202c","9aa3b5","22202c","cresta",.95),
 ("e6bf9f","d8d8c0","dfeaf0","5a7f94","5fd0c0","dfeaf0","corto",.9),
 ("8e5a3c","1c1620","39405a","23283b","5a627a","1c1620","calvo",1.3),
 ("ecc9ad","e9eef5","27415f","1b2c44","62c7ff","e9eef5","mono",.95),
 ("5d6f8c","1a2030","26304a","1a2138","62c7ff","101626","mascara",1.0),
 ("c98a5e","3a2418","37c26b","1e2b26","f2e85c","f2e85c","cresta",.85),
 ("e6bf9f","4a2b20","6d6f7d","3c3d49","b03a4a","22202c","mono",.9),
 ("b97a50","3a2f22","6b7340","4a4f2f","2b2b22","22202c","gorra",1.15),
 ("a86b45","d8d8e0","2f8f9d","1f4d5c","e8e0cf","a86b45","corto",1.05),
 ("d99a6c","c79a3a","f3e2a0","b8892b","c8472c","f3ead7","corto",1.1),
]
# Contexturas del protagonista: 4 niveles de grasa (g) x 3 de músculo (u).
# brazo, antebrazo, muslo, pantorrilla, pecho, cintura, panza (radio, avance), cara
def body(g, u):
    return dict(a=.95+.5*g+.85*u, f=.95+.35*g+.45*u, t=.95+.75*g+.3*u, g=.95+.5*g+.25*u, ch=5.2+2.2*g+2.3*u, w=3.7+5.2*g+.2*u,
                b=(4+6.2*g, 4.6*g) if g > .2 else None, h=2*g, u=u)
BODY = [body(g, u) for g in (1, .66, .33, 0) for u in (0, .5, 1)]
def draw(ch, p, B=None):
    im = Img(64,64); sk, hair, top, pants, glove, shoe = (hx(v) for v in ch[:6]); style, k = ch[6], ch[7]
    bare = style in ("corto","mascara") and top == hx("e8e0cf")
    def arm(e, m, dark):
        q = .8 if dark else 1
        s = (p["n"][0]+(-2 if dark else 1), p["n"][1]+2)
        if B and B["u"]: im.disc(s[0], s[1]+1, 3+1.9*B["u"], mul(sk, q*.8)); im.disc(s[0]-.6, s[1]+.3, 2.2+1.7*B["u"], mul(sk, q))
        im.limb(s, e, 2.6*k*(B["a"] if B else 1), mul(sk if bare else top, q)); im.limb(e, m, 2.1*k*(B["f"] if B else 1), mul(sk, q)); im.disc(m[0], m[1], 3.1, mul(glove, q*.75)); im.disc(m[0]-.6, m[1]-.6, 2.3, mul(glove, q))
    def leg(j, f, dark):
        q = .78 if dark else 1
        tk, gk = (B["t"], B["g"]) if B else (1, 1)
        im.limb(p["c"], j, 3.6*k*tk, mul(pants, q), 3*k*tk); im.limb(j, f, 2.5*k*gk, mul(sk if bare else pants, q*(1 if bare else .9)), 2)
        flat = abs(f[0]-j[0]) < 14 or f[1] > 50
        im.limb((f[0]-1,f[1]), (f[0]+(3 if flat else 1), f[1]-(0 if flat else 3)), 1.7, mul(shoe, q))
    arm(p["eb"], p["mb"], True); leg(p["kb"], p["pb"], True)
    n, c = p["n"], p["c"]
    if B:
        im.limb((n[0],n[1]+3), c, B["ch"], top, B["w"])
        im.limb((c[0]-1,c[1]), (c[0]+1,c[1]+1), max(4.2, B["w"]*.9), pants)
        if B["b"]:
            # la panza sale hacia el frente del tronco, también en flexiones o tumbado
            vx, vy = c[0]-n[0], c[1]-n[1]; L = math.hypot(vx, vy); r, d = B["b"]
            q = (n[0]+vx*.68+vy/L*d, n[1]+vy*.68-vx/L*d)
            im.disc(q[0], q[1], r, mul(top,.8)); im.disc(q[0]-.7, q[1]-.8, r*.8, top)
        if B["u"] == 1 and not B["b"]:
            im.limb((n[0]+2,n[1]+7), (n[0]+4,n[1]+7), .5, mul(top,.6))
    else:
        im.limb((n[0],n[1]+3), c, 5.6*k, top, 4.4*k)
        im.limb((c[0]-1,c[1]-1), (c[0]+1,c[1]), 4.2*k, pants)
    leg(p["kf"], p["pf"], False)
    h = p["h"]; im.limb(n, h, 2.2, mul(sk,.85))
    if style == "mascara":
        im.disc(h[0],h[1],6,mul(hair,1)); im.disc(h[0]+1,h[1]+1,4.6,hx("dce6f2"))
        im.rect(h[0]+1,h[1],4,1,hx("62c7ff")); im.rect(h[0]+3,h[1]+3,2,1,hx("8fa3bd"))
    else:
        fat = B["h"] if B else 0
        im.disc(h[0],h[1]+fat*.8,6+fat*.6,mul(sk,.8)); im.disc(h[0]+.4,h[1]+fat*.8,5.2+fat*.6,sk)
        im.rect(h[0]+3,h[1]-1,1,2,hx("1c1620")); im.rect(h[0]+2,h[1]-3,3,1,mul(hair,.8)); im.rect(h[0]+3,h[1]+3,2,1,mul(sk,.6)); im.put(h[0]-1,h[1]+1,mul(sk,.7))
        if style != "calvo":
            for y in range(-7,1):
                for x in range(-7,6):
                    if x*x+y*y <= 44 and (y <= -3 or x <= -3): im.put(h[0]+x,h[1]+y, mul(hair, 1.25 if y < -4 and x > -2 else 1))
        if style == "mono": im.disc(h[0]-7,h[1]-4,2.6,hair)
        if style == "cresta": im.limb((h[0]-6,h[1]-5),(h[0]+2,h[1]-9),2.2,mul(hair,1.4))
        if style == "gorra": im.rect(h[0]-5,h[1]-7,11,4,hx("c8472c")); im.rect(h[0]+4,h[1]-4,6,1,hx("8f2f20"))
        if style == "calvo": im.rect(h[0]-1,h[1]+4,5,2,hair)
        if style == "corto" and bare: im.rect(h[0]-6,h[1]-4,12,1,hx("c8472c"))
    arm(p["ef"], p["mf"], False)
    im.outline(hx("15121c")); return im
sheet = Img(64*len(POSES), 64*(len(CH)+len(BODY)))
for r, ch in enumerate(CH):
    for i, p in enumerate(POSES): sheet.blit(draw(ch,p), i*64, r*64)
for r, B in enumerate(BODY):
    for i, p in enumerate(POSES): sheet.blit(draw(CH[0],p,B), i*64, (len(CH)+r)*64)
sheet.save("fighters.png")

# ---------- Fondos 320x180 ----------
def bricks(im, y0, y1, base):
    for y in range(y0, y1):
        row = y//6
        for x in range(im.w):
            bx = (x + (row%2)*7)//14
            k = .82 + ((bx*37+row*91)%13)/40
            if y%6 == 0 or (x+(row%2)*7)%14 == 0: k = .55
            im.put(x, y, mul(base, k))
def boards(im, y0, base):
    for y in range(y0, im.h):
        for x in range(im.w):
            sx = (x-160)/(1+(y-y0)/60)
            im.put(x, y, mul(base, .6 if int(sx+400)%22 == 0 else .85+((int(sx+400)//22)*29%7)/30))
def window(im, x, y):
    im.rect(x-2,y-2,50,42,hx("2a2230")); im.rect(x,y,46,38,hx("1d3557"))
    for i in range(8):
        h = random.randint(8,26); im.rect(x+i*6,y+38-h,5,h,hx("12243d"))
        for j in range(3): im.put(x+i*6+random.randint(1,3), y+38-random.randint(2,h), hx("7fc4e8"))
    im.rect(x+22,y,2,38,hx("2a2230")); im.rect(x,y+18,46,2,hx("2a2230"))

g = Img(320,180); bricks(g,0,122,hx("8a5444")); g.rect(0,120,320,3,hx("3a2630")); boards(g,123,hx("96643f"))
window(g,130,22); window(g,196,22)
# caldera: la boca (24..64, 82..110) la anima el motor
g.rect(34,0,12,34,hx("4b4a5a")); g.rect(36,0,3,34,hx("777689")); g.rect(46,14,60,7,hx("4b4a5a")); g.rect(46,15,60,2,hx("777689"))
g.rect(14,32,60,92,hx("33323f")); g.rect(17,35,54,86,hx("565567")); g.rect(17,35,8,86,hx("72718a")); g.rect(62,35,9,86,hx("403f4e"))
for y in (40,72,116):
    for x in range(20,70,8): g.rect(x,y,2,2,hx("a3a2b8"))
g.rect(22,80,44,33,hx("26252f")); g.rect(25,83,38,27,hx("120d14")); g.disc(44,56,9,hx("26252f")); g.disc(44,56,7,hx("e8e0cf"))
g.rect(10,122,68,4,hx("26252f"))
# saco
g.rect(274,0,2,34,hx("a3a2b8")); g.rect(264,34,22,60,hx("5e2520")); g.rect(266,34,16,60,hx("a5382b")); g.rect(268,36,4,56,hx("cf5a43")); g.rect(264,50,22,3,hx("e8e0cf")); g.rect(264,76,22,3,hx("e8e0cf"))
# pesas, banco y cartel
g.rect(92,108,40,3,hx("777689"))
for x in (92,98,122,128): g.rect(x,101,4,17,hx("26252f"))
g.rect(236,112,24,4,hx("c8472c")); g.rect(239,116,3,10,hx("26252f")); g.rect(254,116,3,10,hx("26252f"))
g.save("gym.png")

r = Img(320,180,hx("0d0f1c"))
for i in range(150):
    x, y = random.randint(0,319), random.randint(34,92); c = random.choice(["1b2036","232a45","1a1a2c"]); r.disc(x,y,4,hx(c)); r.rect(x-6,y+4,13,8,hx(c))
for lx in (70,160,250):
    for y in range(0,110):
        w = int(6+y*.35)
        for x in range(lx-w,lx+w):
            c = r.get(x,y)
            if c[3]: r.put(x,y,(min(255,c[0]+26),min(255,c[1]+24),min(255,c[2]+30),255))
    r.rect(lx-9,0,18,5,hx("e8e0cf"))
for y in range(118,168):
    e = (y-118)//2
    for x in range(26-e if e<26 else 0, 294+e): r.put(x,y,mul(hx("b9bccb"), .72+(y-118)/200))
r.rect(0,166,320,14,hx("7a2f3b")); r.rect(0,166,320,2,hx("c8472c"))
for y, c in ((78,"c8472c"),(92,"e8e0cf"),(106,"3f7fb5")): r.rect(14,y,292,2,hx(c)); r.rect(14,y+2,292,1,mul(hx(c),.6))
for x in (14,300): r.rect(x,70,7,54,hx("33323f")); r.rect(x+1,70,2,54,hx("777689")); r.rect(x-1,76,9,8,hx("c8472c"))
r.save("ring.png")

s = Img(320,180,hx("0e1a30"))
for y in range(120): s.rect(0,y,320,1,(14+y//8,26+y//6,48+y//3,255))
for i in range(60): s.put(random.randint(0,319),random.randint(0,60),hx("9fc4e0"))
x = 0
while x < 320:
    w, h = random.randint(18,38), random.randint(40,90); s.rect(x,132-h,w,h,hx("0c1424"))
    for a in range(x+3,x+w-3,5):
        for b in range(136-h,128,7):
            if random.random() < .3: s.rect(a,b,2,3,hx(random.choice(["4d86ad","2b4d70","2b4d70"])))
    x += w
s.rect(214,8,34,124,hx("16283f")); s.rect(216,10,30,122,hx("1c3552"))
for b in range(14,128,5): s.rect(219,b,24,2,hx("3a78a3"))
s.disc(231,22,9,hx("0c1424")); s.disc(231,22,7,hx("62c7ff")); s.disc(231,22,4,hx("0c1424"))
s.rect(20,84,96,50,hx("6b4036")); s.rect(20,82,96,3,hx("3a2630")); s.rect(28,90,80,11,hx("26181c"))
s.rect(56,106,22,28,hx("f08a2c")); s.rect(59,109,16,25,hx("ffc65a")); s.rect(28,108,20,14,hx("f08a2c")); s.rect(86,108,20,14,hx("f08a2c"))
s.rect(0,132,320,48,hx("1a2436")); s.rect(0,132,320,3,hx("33425c"))
for i in range(40): a = random.randint(0,310); s.rect(a,random.randint(138,178),random.randint(4,14),1,hx("24324a"))
for i in range(140): s.put(random.randint(0,319),random.randint(0,179),hx("cfe4f5"))
s.save("street.png")

ic = Img(32,32,hx("1b1622")); ic.disc(16,18,11,hx("c8472c")); ic.limb((16,20),(16,6),7,hx("f08a2c"),1); ic.disc(16,21,6,hx("ffc65a")); ic.disc(16,23,3,hx("fff3c8"))
ic.save("icon.png")

# ---------- Fuente 5x7 (columnas, bit bajo arriba) ----------
F = """0000000000 00005F0000 0007000700 147F147F14 242A7F2A12 2313086462 3649562050 0008070300 001C224100 0041221C00 2A1C7F1C2A 08083E0808
0080703000 0808080808 0000606000 2010080402 3E5149453E 00427F4000 7249494946 2141494D33 1814127F10 2745454539 3C4A494931 4121110907
3649494936 464949291E 0000140000 0040340000 0008142241 1414141414 0041221408 0201590906 3E415D594E 7C1211127C 7F49494936 3E41414122
7F4141413E 7F49494941 7F09090901 3E41415173 7F0808087F 00417F4100 2040413F01 7F08142241 7F40404040 7F021C027F 7F0408107F 3E4141413E
7F09090906 3E4151215E 7F09192946 2649494932 03017F0103 3F4040403F 1F2040201F 3F4038403F 6314081463 0304780403 6159494D43 007F414141
0204081020 004141417F 0402010204 4040404040 0003070800 2054547840 7F28444438 3844444428 384444287F 3854545418 00087E0902 18A4A49C78
7F08040478 00447D4000 2040403D00 7F10284400 00417F4000 7C04780478 7C08040478 3844444438 FC18242418 18242418FC 7C08040408 4854545424
04043F4424 3C4040207C 1C2040201C 3C4030403C 4428102844 4C9090907C 4464544C44 0008364100 0000770000 0041360800 0201020402""".split()
glyph = {chr(32+i): [int(F[i][j:j+2],16) for j in range(0,10,2)] for i in range(len(F))}
acute, tilde, diae = {(3,0),(2,1)}, {(1,0),(2,0),(2,1),(3,1),(4,0)}, {(1,0),(3,0)}
def cells(c, shift=2): return {(x,y+shift) for x,col in enumerate(glyph[c]) for y in range(8) if col>>y&1}
G2 = {c: cells(c) for c in glyph}
for a, b in zip("áéíóú","aeiou"):
    base = cells(b) if b != "i" else {(x,y) for x,y in cells("i") if y > 2}
    G2[a] = base | {(x,y+1) for x,y in acute}
for a, b in zip("ÁÉÍÓÚ","AEIOU"): G2[a] = cells(b) | acute
G2["ñ"] = cells("n") | {(x,y+1) for x,y in tilde}; G2["Ñ"] = cells("N") | tilde; G2["ü"] = cells("u") | {(x,y+1) for x,y in diae}
G2["¿"] = {(4-x, 10-y+1) for x,y in cells("?")}; G2["¡"] = {(x,10-y+1) for x,y in cells("!")}
G2["°"] = {(0,3),(1,2),(2,3),(1,4)}; G2["·"] = {(1,5),(1,6),(2,5),(2,6)}
cols = 16; rows = -(-len(G2)//cols); fi = Img(cols*8, rows*12); lines = []
for i, (c, px) in enumerate(G2.items()):
    X, Y = i%cols*8, i//cols*12
    if px:
        m = min(x for x,_ in px); px = {(x-m,y) for x,y in px}; w = max(x for x,_ in px)+1
    else: w = 3
    for x,y in px: fi.put(X+x, Y+y, (255,255,255,255))
    lines.append(f"char id={ord(c)} x={X} y={Y} width={w} height=12 xoffset=0 yoffset=0 xadvance={w+1} page=0 chnl=15")
fi.save("pixel.png")
with open(os.path.join(OUT,"pixel.fnt"),"w",newline="\n") as f:
    f.write(f'info face="Pixel" size=12 bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=0,0\ncommon lineHeight=12 base=9 scaleW={fi.w} scaleH={fi.h} pages=1 packed=0\npage id=0 file="pixel.png"\nchars count={len(lines)}\n'+"\n".join(lines)+"\n")

# ---------- Sonidos ----------
def snd(name, dur, fn, vol=.5):
    R = 22050
    with wave.open(os.path.join(OUT,name),"wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R)
        w.writeframes(b"".join(struct.pack("<h",int(max(-1,min(1,fn(i/R)))*32000*vol)) for i in range(int(R*dur))))
snd("bell.wav",1.4,lambda t: sum(math.sin(2*math.pi*f*t)*a for f,a in ((880,.5),(1318,.3),(2217,.2)))*math.exp(-3*t))
snd("beep.wav",.12,lambda t: (1 if math.sin(2*math.pi*660*t)>0 else -1)*math.exp(-14*t),.25)
snd("hit.wav",.2,lambda t: (random.uniform(-1,1)*.6+math.sin(2*math.pi*(140-300*t)*t))*math.exp(-22*t),.7)
snd("miss.wav",.14,lambda t: random.uniform(-1,1)*math.sin(math.pi*t/.14),.12)
snd("ok.wav",.4,lambda t: (1 if math.sin(2*math.pi*(523 if t<.12 else 784)*t)>0 else -1)*math.exp(-6*t),.22)
