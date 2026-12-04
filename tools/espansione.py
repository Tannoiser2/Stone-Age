# Materiali dell'espansione «Alla Meta con Stile» e delle tessere Spielbox, dai file di Stefano:
#   RegoleEspansione.pdf, Tessere Espansione.pdf (pag. 1-2 mappa sovrapposta in due metà, pag. 3 carte, pag. 4 tessere),
#   Tessere Spielbox.png.
# Produce: assets/img/tabellone_esp.jpg (tabellone con la mappa sovrapposta), assets/rilievo_esp.bin (rilievo spianato
# sotto la mappa), assets/alberi_esp.json, assets/img/carte/c36..c44.jpg, assets/img/edifici/e22..e34.jpg.
# Uso: python3 tools/espansione.py "<cartella con i file>"
import sys, os, json, subprocess, tempfile
import numpy as np, cv2

src = sys.argv[1]
tmp = tempfile.mkdtemp()
pdf = os.path.join(src, 'Tessere Espansione.pdf')
subprocess.run(['pdftoppm', '-r', '200', '-f', '1', '-l', '2', '-png', pdf, os.path.join(tmp, 'M')], check=True)
subprocess.run(['pdftoppm', '-r', '250', '-f', '3', '-l', '4', '-png', pdf, os.path.join(tmp, 'H')], check=True)
def leggi(n):
    for k in [n, n.replace('-', '-0')]:
        p = os.path.join(tmp, k)
        if os.path.exists(p):
            return cv2.imread(p)
    raise FileNotFoundError(n)

# ---------------------------------------------------------------- mappa sovrapposta: le due metà si sovrappongono
a = leggi('M-1.png')
b = cv2.rotate(leggi('M-2.png'), cv2.ROTATE_180)
# posizione relativa delle due metà (una traslazione pura, trovata sui disegni comuni)
p = a[1150:1350, 1150:1350]
r = cv2.matchTemplate(b, p, cv2.TM_CCOEFF_NORMED)
_, _, _, ml = cv2.minMaxLoc(r)
dx, dy = 1150 - ml[0], ml[1] - 1150          # b sta a destra di dx e in alto di dy rispetto ad a
def maschera(im):
    g = cv2.cvtColor(im, cv2.COLOR_BGR2HSV)
    m = ((g[:, :, 1] > 40) | (g[:, :, 2] < 200)).astype(np.uint8) * 255
    m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((25, 25), np.uint8))
    return cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((15, 15), np.uint8))
H = a.shape[0] + dy
W = a.shape[1] + dx
C = np.full((H, W, 3), 255, np.uint8)
M = np.zeros((H, W), np.uint8)
mb = maschera(b)
C[0:b.shape[0], dx:dx + b.shape[1]][mb > 0] = b[mb > 0]
M[0:b.shape[0], dx:dx + b.shape[1]] |= mb
ma = maschera(a)
ma[:, 1300:] = 0
C[dy:dy + a.shape[0], 0:a.shape[1]][ma > 0] = a[ma > 0]
M[dy:dy + a.shape[0], 0:a.shape[1]] |= ma

# ---------------------------------------------------------------- sul tabellone (2560x1784): il contatore del cibo coincide
B = cv2.imread('assets/img/tabellone.jpg')
s = 0.570                                     # 84,1 px per casella sul tabellone, 147,5 sulla scansione
x0 = int(round(148 - 160 * s))
y0 = int(round(705 - (dy + 162) * s))
Cs = cv2.resize(C, None, fx=s, fy=s, interpolation=cv2.INTER_AREA)
Ms = cv2.resize(M, None, fx=s, fy=s, interpolation=cv2.INTER_AREA)
h2 = min(Ms.shape[0], B.shape[0] - y0)
w2 = min(Ms.shape[1], B.shape[1] - x0)
Ms = Ms[:h2, :w2].astype(np.float32) / 255
Cs = Cs[:h2, :w2]
# la mappa sta dentro il segnapunti: non copre la colonna a sinistra né la riga in basso
yy, xx = np.mgrid[0:h2, 0:w2]
Ms *= np.clip(((xx + x0) - 92) / 6.0, 0, 1) * np.clip((1688 - (yy + y0)) / 6.0, 0, 1)
Ms = cv2.GaussianBlur(Ms, (0, 0), 2.5)
# colori della scansione portati verso quelli del tabellone (media e contrasto sulla zona coperta)
zona = B[y0:y0 + h2, x0:x0 + w2].astype(np.float32)
pesi = Ms[..., None]
for ch in range(3):
    mc = (Cs[..., ch] * Ms).sum() / Ms.sum()
    mz = (zona[..., ch] * Ms).sum() / Ms.sum()
    Cs = Cs.astype(np.float32)
    Cs[..., ch] = np.clip((Cs[..., ch] - mc) * 1.05 + mz, 0, 255)
B[y0:y0 + h2, x0:x0 + w2] = (Cs * pesi + zona * (1 - pesi)).astype(np.uint8)
cv2.imwrite('assets/img/tabellone_esp.jpg', B, [cv2.IMWRITE_JPEG_QUALITY, 88])

# ---------------------------------------------------------------- rilievo: la mappa è un cartone piatto
q = np.fromfile('assets/rilievo.bin', dtype='<f4').reshape(201, 288)
piena = np.zeros(B.shape[:2], np.float32)
piena[y0:y0 + h2, x0:x0 + w2] = Ms
mq = cv2.resize(piena, (288, 201), interpolation=cv2.INTER_AREA)
mq = np.clip(cv2.GaussianBlur(mq, (0, 0), 1.2) * 1.3, 0, 1)
q2 = (q * (1 - mq) + 0.03 * mq).astype('<f4')
q2.tofile('assets/rilievo_esp.bin')
# alberi: via quelli sopra la mappa
alberi = json.load(open('assets/alberi.json'))
fuori = [t for t in alberi if mq[min(200, int(t[1] / 8)), min(287, int(t[0] / 8))] < 0.2]
json.dump(fuori, open('assets/alberi_esp.json', 'w'))

# ---------------------------------------------------------------- carte e tessere
def taglia(c):
    hsv = cv2.cvtColor(c, cv2.COLOR_BGR2HSV)
    m = (hsv[:, :, 1] > 50) | (hsv[:, :, 2] < 170)
    ys, xs = np.where(m)
    return c[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
im = leggi('H-3.png')
k = 36
for (ya, yb) in [(0, 895), (895, 1800), (1800, 2700)]:
    for (xa, xb) in [(0, 578), (578, 1162), (1162, 1745)]:
        c = cv2.resize(taglia(im[ya:yb, xa:xb]), (320, 480), interpolation=cv2.INTER_AREA)
        cv2.imwrite('assets/img/carte/c%d.jpg' % k, c, [cv2.IMWRITE_JPEG_QUALITY, 88])
        k += 1
im = leggi('H-4.png')
tess = []
for (ya, yb) in [(0, 532), (532, 1068), (1068, 1610)]:
    for (xa, xb) in [(0, 437), (437, 870), (870, 1320)]:
        tess.append(cv2.resize(taglia(im[ya:yb, xa:xb]), (300, 382), interpolation=cv2.INTER_AREA))
# e22 denti, e23 carta, e24 bottega dell'oro, e25 capanno, e26 bottega del legno (8), e27 bottega del legno (10), e28 dadi
for idx, t in zip(range(22, 29), [0, 1, 2, 3, 5, 7, 8]):
    cv2.imwrite('assets/img/edifici/e%d.jpg' % idx, tess[t], [cv2.IMWRITE_JPEG_QUALITY, 88])
sb = cv2.imread(os.path.join(src, 'Tessere Spielbox.png'))
riq = [(30, 30, 265, 320), (295, 30, 535, 320), (565, 30, 805, 320), (835, 30, 1075, 320), (460, 330, 750, 600), (785, 330, 1075, 600)]
for i, (xa, ya, xb, yb) in enumerate(riq):
    c = sb[ya:yb, xa:xb]
    if i == 4:
        c = cv2.rotate(c, cv2.ROTATE_90_CLOCKWISE)
    if i == 5:
        c = cv2.rotate(c, cv2.ROTATE_90_COUNTERCLOCKWISE)
    cv2.imwrite('assets/img/edifici/e%d.jpg' % (29 + i), cv2.resize(c, (300, 382), interpolation=cv2.INTER_AREA), [cv2.IMWRITE_JPEG_QUALITY, 88])
print('mappa in', x0, y0, 'grande', w2, h2, '- alberi', len(alberi), '->', len(fuori))
