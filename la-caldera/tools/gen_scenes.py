"""Dibuja el escenario de cada capítulo (320x180). Uso: python tools/gen_scenes.py
Suelo desde y=130: los personajes pisan en y=150-161. El cuadro de texto tapa y=10-66."""
import math, os, random, struct, zlib
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
FLOOR = 130

def hx(s): return (int(s[0:2],16), int(s[2:4],16), int(s[4:6],16))
def mul(c, k): return tuple(max(0, min(255, int(v*k))) for v in c)
def mix(a, b, t): return tuple(int(x+(y-x)*t) for x, y in zip(a, b))
FONT = dict(zip("ABCDEFGHIJLMNOPQRSTUVZ0123456789-?¿.%", """757 65656 74447 65556 74647 74644 74557 55755 72227 11157 44447 57755 65555 75557 75744 75571 75765 74717 72222 55557 55552 71247
 75557 26227 71747 71717 55711 74717 74757 71122 75757 75717 00700 71202 20247 00002 51245""".split()))
FONT["A"], FONT["K"], FONT["Y"] = "75755", "55655", "55722"
FONT["-"] = "00700"

class Img:
    def __init__(s, c=(0,0,0)): s.w, s.h, s.p = 320, 180, [c]*(320*180)
    def put(s, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < 320 and 0 <= y < 180: s.p[y*320+x] = c
    def get(s, x, y): return s.p[min(179,max(0,int(y)))*320+min(319,max(0,int(x)))]
    def rect(s, x, y, w, h, c):
        for j in range(int(y), int(y+h)):
            for i in range(int(x), int(x+w)): s.put(i, j, c)
    def box(s, x, y, w, h, c, up=1.3, dn=.65):
        """Caja con luz arriba-izquierda y sombra abajo-derecha."""
        s.rect(x,y,w,h,c); s.rect(x,y,w,1,mul(c,up)); s.rect(x,y,1,h,mul(c,up)); s.rect(x,y+h-1,w,1,mul(c,dn)); s.rect(x+w-1,y,1,h,mul(c,dn))
    def disc(s, x, y, r, c, ry=None):
        ry = ry or r
        for j in range(int(y-ry)-1, int(y+ry)+2):
            for i in range(int(x-r)-1, int(x+r)+2):
                if ((i-x)/r)**2+((j-y)/ry)**2 <= 1.05: s.put(i, j, c)
    def line(s, a, b, c, t=1):
        n = int(max(abs(b[0]-a[0]), abs(b[1]-a[1])))+1
        for i in range(n+1): s.rect(round(a[0]+(b[0]-a[0])*i/n), round(a[1]+(b[1]-a[1])*i/n), t, t, c)
    def sky(s, stops, y1):
        """Degradado en bandas con tramado."""
        for y in range(y1):
            for x in range(320):
                t = y/y1*(len(stops)-1)*4; k = int(t); f = t-k
                k += (1 if f > .5 and (x+y)%2 else 0) or (1 if f > .85 else 0)
                q = min(k, (len(stops)-1)*4)/4; a = min(int(q), len(stops)-2)
                s.put(x, y, mix(stops[a], stops[a+1], q-a))
    def glow(s, x, y, r, c, k=.5, ry=None):
        ry = ry or r
        for j in range(int(y-ry), int(y+ry)+1):
            for i in range(int(x-r), int(x+r)+1):
                d = math.hypot((i-x)/r, (j-y)/ry)
                if d < 1 and 0 <= i < 320 and 0 <= j < 180:
                    v = math.ceil((1-d)*5)/5*k
                    s.put(i, j, tuple(min(255, int(a+b*v)) for a, b in zip(s.get(i, j), c)))
    def tint(s, c, k, x0=0, y0=0, x1=320, y1=180):
        for y in range(y0, y1):
            for x in range(x0, x1): s.put(x, y, mix(s.get(x, y), c, k))
    def write(s, t, x, y, c, z=1, flip=False):
        w = len(t)*4*z
        for n, ch in enumerate(t):
            for j, row in enumerate(FONT.get(ch, "00000")):
                for i in range(3):
                    if int(row)>>(2-i)&1:
                        q = n*4*z+i*z
                        s.rect(x+(w-q-2*z if flip else q), y+j*z, z, z, c)
    def boards(s, base, y0=FLOOR, gap=22):
        for y in range(y0, 180):
            for x in range(320):
                sx = int((x-160)/(1+(y-y0)/60)+440)
                s.put(x, y, mul(base, .6 if sx%gap == 0 else .85+(sx//gap*29%7)/30))
    def tiles(s, a, b, y0=FLOOR):
        for y in range(y0, 180):
            row = int(math.log(1+(y-y0)/9)*4.2)
            for x in range(320):
                sx = int(((x-160)/(1+(y-y0)/45)+440)//20)
                s.put(x, y, mul(a if (sx+row)%2 else b, .85+(y-y0)/300))
    def bricks(s, y0, y1, base, w=14, h=6):
        for y in range(y0, y1):
            r = y//h
            for x in range(320):
                q = x+(r%2)*(w//2); k = .82+((q//w*37+r*91)%13)/40
                s.put(x, y, mul(base, .55 if y%h == 0 or q%w == 0 else k))
    def city(s, y1, c, lit, p=.3, lo=20, hi=60, x0=0, x1=320):
        x = x0
        while x < x1:
            w, h = min(R.randint(14,30), x1-x), R.randint(lo,hi); s.rect(x, y1-h, w, h, c)
            for a in range(x+2, x+w-3, 5):
                for b in range(y1-h+4, y1-3, 6):
                    if R.random() < p: s.rect(a, b, 2, 3, R.choice(lit))
            x += w
    def save(s, name):
        raw = b"".join(b"\0"+b"".join(bytes(c)+b"\xff" for c in s.p[y*320:(y+1)*320]) for y in range(180))
        def ch(t, d): return struct.pack(">I",len(d))+t+d+struct.pack(">I",zlib.crc32(t+d))
        with open(os.path.join(OUT, name), "wb") as f:
            f.write(b"\x89PNG\r\n\x1a\n"+ch(b"IHDR",struct.pack(">IIBBBBB",320,180,8,6,0,0,0))+ch(b"IDAT",zlib.compress(raw,9))+ch(b"IEND",b""))

def load(name):
    """Lee un PNG hecho por gen_assets.py (RGBA, sin filtros)."""
    d = open(os.path.join(OUT, name), "rb").read(); i = d.index(b"IDAT"); n = struct.unpack(">I", d[i-4:i])[0]
    raw = zlib.decompress(d[i+4:i+4+n]); im = Img()
    for y in range(180):
        for x in range(320): o = y*1281+1+x*4; im.p[y*320+x] = tuple(raw[o:o+3])
    return im

INK, STEEL, STEEL2 = hx("1b1622"), hx("4b4a5a"), hx("777689")
BLUE, ICE, EMBER, GOLD, RED = hx("3a78a3"), hx("9fd8f0"), hx("f08a2c"), hx("ffc65a"), hx("c8472c")

def lamp(im, x, y, c=GOLD):
    im.rect(x, y, 2, FLOOR+4-y, hx("26252f")); im.rect(x-8, y, 10, 2, hx("26252f")); im.rect(x-10, y+2, 6, 2, c)
    for j in range(y+4, FLOOR+8):
        w = 3+(j-y)*.28
        for i in range(int(x-7-w), int(x-7+w)): im.put(i, j, mix(im.get(i, j), c, .13))
def chair(im, x, y, c):
    im.rect(x,y-22,2,22,c); im.rect(x,y-22,12,2,c); im.rect(x+10,y-22,2,12,c); im.rect(x,y-11,14,3,mul(c,1.2)); im.rect(x+12,y-9,2,9,c); im.rect(x,y-17,12,1,c)

def c1():  # Primera noche: un trozo de carbón y tu sombra en la pared
    im = load("gym.png"); im.tint(hx("0a1430"), .62)
    sh = hx("0b0d1c")
    im.disc(238,62,9,sh); im.disc(238,92,17,sh,26); im.rect(224,108,11,24,sh); im.rect(241,108,11,24,sh); im.line((224,78),(209,92),sh,6); im.line((209,92),(219,72),sh,6)
    im.disc(44,107,9,hx("5a1c18"),3); im.disc(42,106,5,RED,2); im.disc(41,106,2,GOLD,1)
    im.glow(44,106,120,hx("ff7a28"),.34,70); im.glow(44,112,34,hx("ffb050"),.3,18)
    chair(im,86,140,hx("8a5a3a"))
    for x, y in ((20,138),(300,140),(284,146),(150,150),(62,150)): im.disc(x,y,5,hx("2a2836"),2)
    return im
def c2():  # Tu puerta pintada de morado, bajo la farola
    im = Img(); im.bricks(0,FLOOR,hx("5a4a58")); P = hx("b05ae0")
    im.rect(0,0,320,8,hx("241c2c")); im.rect(0,8,320,2,hx("3c3046"))
    im.box(138,70,44,60,hx("4a3028")); im.rect(142,74,17,52,hx("6e4a34")); im.rect(161,74,17,52,hx("6e4a34")); im.rect(156,98,2,8,GOLD); im.rect(134,66,52,4,hx("2c1f22"))
    im.write("¿DONDE", 22, 74, P, 3); im.write("ESTA", 22, 94, P, 3); im.write("INES?", 74, 94, P, 3); im.line((49,72),(52,70),P,2); im.line((61,92),(64,90),P,2); im.line((101,92),(104,90),P,2)
    for x, h in ((24,9),(52,14),(83,7),(108,12),(94,10)): im.rect(x, 109, 1, h, P)
    im.box(214,26,40,30,hx("2a2230")); im.rect(217,29,34,24,hx("e09a3c")); im.rect(233,29,2,24,hx("2a2230")); im.rect(222,40,6,13,hx("7a4a2a"))
    im.box(262,98,22,32,hx("3a4a44")); im.rect(260,95,26,4,hx("50645c")); im.box(286,106,20,24,hx("4a3a5a"))
    im.disc(272,94,5,hx("26222e"),3); im.line((210,0),(210,FLOOR),hx("34303e"),3)
    im.tiles(hx("3a3648"),hx("343042")); im.rect(0,FLOOR,320,4,hx("6a6678")); im.rect(0,FLOOR+4,320,2,hx("242030"))
    lamp(im,206,30); im.disc(120,166,30,hx("4a4a6a"),3); im.rect(110,165,14,1,hx("8a7a9a"))
    return im
def c3():  # Parque al atardecer
    im = Img(); im.sky([hx("3a2a5c"),hx("a84a68"),hx("f09a5a"),hx("ffd89a")],112); im.disc(246,84,15,hx("fff0c0")); im.glow(246,84,60,hx("ffb060"),.35)
    im.city(112,hx("5a3a5c"),[hx("ffd08a")],.25,14,44)
    for x in range(320): im.rect(x,106-3*math.sin(x/9)-2*math.sin(x/4),1,30,hx("3a4438"))
    for x, r in ((28,26),(300,24),(66,17)):
        im.rect(x-3,84,6,48,hx("3c2a2c")); im.rect(x-3,84,2,48,hx("5a3e3a"))
        for dx, dy, k in ((0,0,1),(-14,8,.7),(14,7,.72),(-5,-11,.7),(8,-9,.6)): im.disc(x+dx,76+dy,r*k,hx("2c4436"),r*k*.8)
        for dx, dy, k in ((-5,-6,.6),(-15,3,.4),(9,-8,.4)): im.disc(x+dx,76+dy,r*k,hx("4a6a44"),r*k*.7)
    for y in range(FLOOR-6,180):
        for x in range(320): im.put(x,y,mul(hx("55703f"),.75+((x*7+y*13)%9)/30))
    for y in range(FLOOR+6,180):
        w = 90+(y-FLOOR)*2.6
        for x in range(max(0,int(160-w)),min(320,int(160+w))): im.put(x,y,mul(hx("c09468"),.84+((x*5+y*11)%7)/40))
    M = hx("8a90a8")  # barras
    for x in (104,142,218): im.rect(x,80,3,54,M); im.rect(x,80,1,54,hx("c0c6d8"))
    im.rect(104,80,41,3,M); im.rect(142,90,78,3,M); im.rect(104,80,41,1,hx("d8dce8"))
    im.box(262,122,34,4,hx("8a5a3a")); im.box(262,113,34,4,hx("8a5a3a")); im.rect(265,126,2,8,INK); im.rect(291,126,2,8,INK)
    return im
def c4():  # Clínica blanca
    im = Img(hx("cfdde4"))
    for y in range(0,FLOOR,16): im.rect(0,y,320,1,hx("b4c6d0"))
    for x in range(0,320,20): im.rect(x,0,1,FLOOR,hx("b4c6d0"))
    im.rect(0,0,320,8,hx("8aa0ae"))
    for x in (50,140,230): im.rect(x,4,46,5,hx("ffffff")); im.glow(x+23,8,60,hx("ffffff"),.15,40)
    im.rect(0,112,320,18,hx("9cc4cc")); im.rect(0,112,320,2,hx("5a9aa8"))
    im.box(16,70,66,46,hx("e8f2f4")); G = [hx("5ac8e8"),hx("8ae0b0"),hx("e87aa8"),hx("f0d060")]
    for r in range(3):
        im.rect(18,83+r*15,62,2,hx("8aa0ae"))
        for i in range(9): im.rect(20+i*7,76+r*15,4,7,G[(i*3+r)%4]); im.rect(21+i*7,74+r*15,2,2,hx("fafdff"))
    im.box(100,72,96,26,hx("1c5a78")); im.write("RESULTADOS",109,76,hx("ffffff"),2); im.write("SIN ESFUERZO",124,89,hx("8ae8ff"))
    im.box(216,70,30,30,hx("ffffff")); im.rect(227,74,8,22,hx("30b0a0")); im.rect(220,81,22,8,hx("30b0a0"))
    im.box(256,110,56,6,hx("ffffff")); im.box(256,104,14,6,hx("a8d0dc")); im.rect(259,116,3,18,hx("7a8e9c")); im.rect(305,116,3,18,hx("7a8e9c"))
    im.rect(300,68,2,48,hx("7a8e9c")); im.rect(294,68,8,2,hx("7a8e9c")); im.box(291,70,8,13,hx("8ae8ff"))
    im.tiles(hx("dbe6ea"),hx("b8ccd6")); im.rect(0,FLOOR-3,320,3,hx("6a8694"))
    im.tint(hx("5a7a98"),.2)
    return im
def c5():  # Oficina: las cuentas en rojo
    im = Img(hx("4a5248")); im.rect(0,0,320,FLOOR,hx("56604f"))
    for x in range(0,320,16): im.rect(x,0,8,FLOOR,hx("505a4a"))
    im.rect(0,100,320,30,hx("5a3e30")); im.rect(0,99,320,2,hx("80583e"))
    for x in range(0,320,24): im.rect(x,102,1,28,hx("452e26"))
    im.box(110,68,88,44,hx("e8e0cf")); im.rect(114,72,80,36,hx("f4eedd"))
    for i in range(1,6): im.rect(114,72+i*6,80,1,hx("d0c8b4"))
    pts = [(116,76),(128,82),(138,79),(150,90),(162,88),(176,100),(190,105)]
    for a, b in zip(pts, pts[1:]): im.line(a,b,RED,2)
    im.line((190,105),(184,105),RED,2); im.line((190,105),(190,99),RED,2)
    for x in (14,40):
        im.box(x,74,24,58,hx("6a7480"))
        for i in range(4): im.box(x+2,77+i*13,20,11,hx("7e8a98")); im.rect(x+9,81+i*13,6,2,hx("3a4048"))
    for i in range(6): im.rect(16+i%2,71-i*3,20,2,hx("e8e0cf") if i%2 else hx("c8bfa8"))
    im.box(230,110,80,6,hx("8a5a3a")); im.box(234,116,20,18,hx("6e452c")); im.rect(302,116,4,18,hx("6e452c"))
    for i in range(9): im.rect(240+i%3,107-i*3,22,2,hx("f4eedd") if i%2 else hx("d8cfba"))
    im.rect(284,88,2,22,hx("26252f")); im.disc(280,88,9,hx("2f7a4a"),4); im.rect(270,89,20,2,GOLD); im.glow(280,100,46,hx("ffd070"),.4,30)
    im.box(214,70,26,16,hx("f4eedd")); im.write("ULTIMO",215,72,RED); im.write("AVISO",217,79,RED)
    im.box(292,102,12,8,hx("33323f")); im.rect(294,103,8,2,hx("8ae0b0"))
    im.boards(hx("7a5238"))
    for x, y in ((72,140),(222,146),(92,168),(256,170),(30,160)): im.rect(x,y,9,4,hx("e8e0cf")); im.rect(x+1,y+1,6,1,RED)
    im.tint(hx("1a1c30"),.2); return im
def c6():  # Al pie de la Torre Cero
    im = Img(); im.sky([hx("081020"),hx("10243e"),hx("1e4260")],FLOOR); im.city(FLOOR,hx("0a1424"),[hx("2b4d70")],.2,20,66,0,64); im.city(FLOOR,hx("0a1424"),[hx("2b4d70")],.2,20,66,256,320)
    im.rect(60,0,200,FLOOR,hx("1c3048")); im.rect(60,0,4,FLOOR,hx("3a5878")); im.rect(256,0,4,FLOOR,hx("101e30"))
    for x in range(72,250,14):
        for y in range(2,64,8): im.rect(x,y,9,4,hx("2a5272") if (x*y)%5 else hx("62c7ff"))
    im.rect(60,64,200,3,hx("3a5878")); im.box(110,68,100,62,hx("0e1826")); D = hx("52677c")
    im.box(115,72,44,58,D); im.box(161,72,44,58,D)
    for x in (119,165):
        for y in (76,96,114): im.box(x,y,36,14 if y > 90 else 16,hx("465a6e"))
    for x in (116,156,163,202):
        for y in range(75,128,8): im.rect(x,y,1,1,hx("a8c4d8"))
    im.disc(160,98,13,hx("0e1826")); im.disc(160,98,11,hx("62c7ff")); im.disc(160,98,7,hx("0e1826")); im.glow(160,98,46,hx("4ab0ff"),.3)
    for x in (86,234): im.rect(x-4,84,8,3,hx("e8f6ff")); im.glow(x,92,34,hx("6ac0ff"),.45,44)
    im.box(72,98,14,8,hx("0e1826")); im.write("0",77,99,hx("ff5a4a"))
    im.tiles(hx("3a5068"),hx("31455c")); im.rect(0,FLOOR,320,3,hx("8ab0c8"))
    for x in range(0,320,3): im.rect(x,FLOOR-1-R.randint(0,3) if x < 60 or x > 260 else FLOOR,3,3,hx("cfe4f5"))
    for i in range(34): im.rect(R.randint(0,310),R.randint(138,178),R.randint(4,16),1,hx("9cc0d8"))
    return im
def c7():  # Planta -3: miles de tubos con nombre y fecha
    im = Img(hx("141a24")); im.rect(0,0,320,FLOOR,hx("18222e"))
    for y in (6,16,30): im.rect(0,y,320,6,hx("33424e")); im.rect(0,y+1,320,1,hx("5a7080"))
    for i in range(13):
        x = 4+i*25
        if 5 <= i <= 6: continue
        im.rect(x,40,18,90,hx("22303c")); heat = (i*7+3)%5; im.rect(x+2,44,14,74,hx("0e1620"))
        top = 58+heat*10
        for y in range(top,118):
            t = (y-top)/max(1,118-top); im.rect(x+3,y,12,1,mix(hx("7a2a20"),GOLD,t*t))
        im.rect(x+4,46,2,70,hx("6a8494")); im.box(x,38,18,5,STEEL); im.box(x,117,18,5,STEEL); im.rect(x+2,123,14,6,hx("e8e0cf")); im.rect(x+4,125,8,1,INK); im.rect(x+4,127,5,1,RED)
        im.glow(x+9,112,20,hx("ff8030"),.3,30)
    im.box(126,60,54,70,hx("2a3844")); im.rect(130,66,46,64,hx("06080e")); im.box(136,69,34,15,hx("7a2f3b")); im.write("-3",145,71,GOLD,2)
    for i in range(5): im.rect(134+i*3,FLOOR-3-i*5,38-i*6,2,mix(hx("0a0e16"),hx("3a4a58"),1-i/5))
    im.tiles(hx("2c3a46"),hx("26323e"))
    for y in range(FLOOR,180):
        for x in range(0,320,3 if y%2 else 6): im.put(x,y,mul(im.get(x,y),.8))
    im.glow(60,140,70,hx("ff7a28"),.2,16); im.glow(260,140,70,hx("ff7a28"),.2,16)
    return im
def c8():  # Puerto al amanecer, en invierno
    im = Img(); im.sky([hx("2a3a66"),hx("6a6a9a"),hx("d08a9a"),hx("ffc8a0")],96); im.disc(170,92,13,hx("fff2d0")); im.glow(170,92,70,hx("ffb080"),.3)
    im.rect(0,94,320,40,hx("3a6484"))
    for y in range(95,FLOOR):
        for i in range(9): w = R.randint(4,16); im.rect(R.randint(-4,318),y,w,1,R.choice([hx("4a7896"),hx("305874"),hx("5a88a4")]))
        w = R.randint(4,12)+(y-94)//3; im.rect(170-w//2+R.randint(-4,4),y,w,1,hx("ffd8b0") if y%2 else hx("e0a89a"))
    im.rect(0,90,70,6,hx("3a4258")); im.rect(36,58,8,34,hx("e8e0cf")); im.rect(36,66,8,6,RED); im.rect(36,78,8,6,RED); im.rect(34,54,12,5,INK); im.rect(37,51,6,4,GOLD); im.disc(40,50,4,INK,2)
    C = hx("8a3a38"); im.rect(276,54,5,46,C); im.rect(294,54,5,46,C); im.rect(222,54,98,4,C); im.rect(284,40,4,16,C); im.line((286,41),(226,54),C); im.line((286,41),(318,54),C); im.rect(236,58,1,20,INK); im.box(230,78,14,9,hx("d8963c"))
    for i in range(4): im.line((277,58+i*10),(296,66+i*10),mul(C,.8))
    im.box(262,88,58,14,hx("44546a"),1.2)
    for i, c in enumerate(("3f7fb5","c8472c","57ad5c")): im.box(266+i*17,80,15,9,hx(c))
    im.disc(112,110,6,RED,4); im.rect(110,99,4,9,hx("e8e0cf")); im.rect(111,97,2,2,GOLD)
    im.boards(hx("8a7a72"),FLOOR,18); im.rect(0,FLOOR,320,3,hx("c0b0a4")); im.rect(0,FLOOR+3,320,2,hx("4a4048"))
    for x in (18,296): im.box(x,112,10,24,hx("5a4a48")); im.rect(x-1,110,12,4,hx("e8f0f5")); im.rect(x-1,120,12,3,hx("d0b080"))
    for x in range(29,296,3): im.rect(x,121+8*math.sin((x-29)/267*math.pi),3,1,hx("d0b080"))
    return im
def c9():  # Estadio lleno
    im = Img(hx("14142c"))
    for r in range(8):
        y = 34+r*11; im.rect(0,y+6,320,5,mix(hx("1a1c3a"),hx("343868"),r/8))
        for x in range(-4+(r%2)*5,324,10):
            c = R.choice(["4a4a78","5a4470","3c5a80","6a5060"]); k = .6+r*.07; im.disc(x,y+1,3,mul(hx("b88a78"),k)); im.rect(x-4,y+4,8,7,mul(hx(c),k))
    for x in (30,290):
        im.box(x-20,14,40,18,hx("33323f"))
        for i in range(4):
            for j in range(2): im.disc(x-14+i*9,19+j*8,3,hx("fffbe0"))
        im.glow(x,24,110,hx("fff0c0"),.22,100)
    im.box(98,64,124,24,hx("0c0e1c")); im.write("GRATIS HOY",112,69,hx("ff7a5a")); im.write("DOMINGO",112,76,GOLD,2); im.disc(204,75,8,hx("7a2f3b")); im.write("1",203,73,GOLD)
    im.rect(0,118,320,13,hx("7a2f3b")); im.rect(0,118,320,2,RED)
    for x in range(8,320,44): im.write("CERO",x,123,hx("e8b0a0"))
    im.disc(52,111,5,hx("f4f4fa"),6); im.rect(49,109,2,2,INK); im.rect(54,109,2,2,INK); im.rect(45,117,15,2,INK)  # la máscara, primera fila
    im.boards(hx("b88a58"),FLOOR,26); im.disc(160,160,96,hx("d8b078"),15); im.disc(160,160,92,hx("b07c4c"),13); im.disc(160,160,22,hx("7a2f3b"),5)
    return im
def c10():  # El despacho de Vera, planta doce
    im = Img(); im.sky([hx("0a1830"),hx("1c4066"),hx("5a94b4")],FLOOR); im.city(FLOOR,hx("14263c"),[hx("4d86ad"),hx("ffc65a")],.3,8,40)
    for x in range(0,321,64): im.rect(x-2,0,5,FLOOR,hx("33465a")); im.rect(x-2,0,1,FLOOR,hx("8ab0c8"))
    im.rect(0,0,320,6,hx("22303f")); im.rect(0,66,320,3,hx("33465a"))
    for x in range(0,320,2):  # escarcha en los cristales
        h = 5+6*abs(math.sin(x/7))+R.randint(0,5)
        if (x+2)%64 > 4:
            for y in range(int(h)):
                if (x//2+y)%2: im.put(x,69+y,hx("d8f0fa")); im.put(x,FLOOR-1-y,hx("d8f0fa"))
    D = hx("26323f"); im.box(116,106,92,8,hx("46586a")); im.box(122,114,80,20,D); im.disc(162,124,7,hx("62c7ff")); im.disc(162,124,4,D)
    im.box(148,78,28,28,hx("1a222c")); im.rect(151,81,22,22,hx("2c3846")); im.box(128,100,18,6,hx("e8e0cf")); im.rect(186,97,3,9,GOLD); im.rect(182,96,11,2,GOLD)
    for i in range(14):  # catorce gimnasios comprados, en miniatura
        x, y = (10+i%4*12, 88+i//4*12) if i < 7 else (262+(i-7)%4*13, 88+(i-7)//4*12)
        im.box(x,y,9,7,hx("6b4036")); im.rect(x+3,y+3,2,4,hx("2a3a4a"))
    for x in (6,258): im.rect(x,95,54,2,hx("8ab0c8")); im.rect(x,107,54,2,hx("8ab0c8")); im.rect(x,84,2,48,hx("33465a")); im.rect(x+52,84,2,48,hx("33465a"))
    im.tiles(hx("7a98ac"),hx("6a869c")); im.rect(0,FLOOR,320,2,hx("c8e4f0"))
    for y in range(FLOOR+4,170):
        for x in range(112,212):
            im.put(x,y,mix(im.get(x,y),hx("1c3c5c"),.75 if x in (112,211) or y in (FLOOR+4,169) else .5))
    return im
def c11():  # La puerta que Inés sujeta
    im = Img(); im.bricks(0,FLOOR,hx("4a4e62"),26,13)
    for x in (30,82,226,278):
        im.box(x,0,14,FLOOR,hx("5c6078")); im.box(x-3,FLOOR-8,20,8,hx("6e728c"))
    im.disc(160,96,46,hx("20222e"),48); im.rect(114,96,92,34,hx("20222e")); C = hx("6a4a34")
    im.disc(160,98,40,C,42); im.rect(120,98,80,32,C)
    for x in range(120,200,10): im.rect(x,58,1,72,hx("3e2a22"))
    im.rect(158,56,4,74,hx("bff0ff")); im.rect(159,56,2,74,hx("ffffff")); im.glow(160,96,56,hx("60c8ff"),.5,64)
    for y in (76,112): im.rect(118,y,84,4,hx("33323f")); im.rect(118,y,84,1,STEEL2)
    for a, b in (((112,68),(208,122)),((112,122),(208,68))):
        for i in range(25):
            x, y = a[0]+(b[0]-a[0])*i/24, a[1]+(b[1]-a[1])*i/24; im.rect(x,y,4 if i%2 else 2,2 if i%2 else 4,hx("a3a2b8") if i%2 else STEEL2)
    im.box(154,89,13,13,GOLD); im.rect(159,93,3,5,INK)
    for x in (60,260):
        im.rect(x-1,76,3,14,hx("3a2a24")); im.disc(x,72,4,EMBER,6); im.disc(x,74,2,hx("fff0b0"),3); im.glow(x,74,36,hx("ff9040"),.5)
    im.rect(20,132,18,3,hx("8a5a3a")); im.rect(22,118,12,14,hx("e8e0cf")); im.rect(24,121,8,1,RED); im.rect(24,124,6,1,INK)
    im.tiles(hx("4a4c60"),hx("424458"))
    for y in range(FLOOR,176):
        w = 3+(y-FLOOR)*.9
        for x in range(int(160-w),int(160+w)): im.put(x,y,mix(im.get(x,y),hx("a0e4ff"),.35))
    return im
def c12():  # Tu gimnasio, al revés y sin fuego
    g = load("gym.png"); im = Img()
    for y in range(180):
        for x in range(320):
            c = g.get(319-x,y); v = (c[0]*3+c[1]*4+c[2])//8; im.put(x,y,mix((v*5//10,v*8//10,min(255,v*11//10+8)),hx("0a1428"),.25))
    im.box(196,68,52,34,hx("20304a")); im.write("LA",212,72,hx("8ab8d8"),2,True); im.write("CALDERA",198,86,hx("8ab8d8"),1,True)
    K = hx("c8ecff")  # grietas en el aire frío
    for pts in (((150,60),(158,74),(152,88),(163,104),(158,122)),((158,74),(172,80),(180,76)),((152,88),(140,96)),((163,104),(176,112))):
        for a, b in zip(pts, pts[1:]): im.line(a,b,K)
    im.glow(158,92,50,hx("4a90d0"),.35,52)
    for x in range(0,320,5): im.rect(x,0,2,3+R.randint(0,9),hx("a8d8f0"))
    for x in range(0,320,7): im.rect(x,FLOOR-6,5,2,hx("a8d0e4")) if R.random() < .6 else None
    chair(im,226,138,hx("4a6888"))
    return im

if __name__ == "__main__":
    for i, f in enumerate((c1,c2,c3,c4,c5,c6,c7,c8,c9,c10,c11,c12)):
        R = random.Random(100+i); f().save("cap%02d.png" % (i+1))
