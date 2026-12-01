# Rilievo del tabellone: creste e colline tracciate sul disegno, dettaglio preso dalla luce dell'immagine, zone di gioco piatte.
import numpy as np, json
from PIL import Image, ImageFilter, ImageDraw
SRC='tts/Mods/Images/httpiimgurcomAecXGFXjpg.jpg'
W,H=574,400          # un campione ogni 4 unità della scala 2296x1600
im=Image.open(SRC).convert('RGB').resize((W,H),Image.LANCZOS)
a=np.asarray(im).astype(np.float32)/255
lum=a.mean(-1)
def strato(disegna,sfoc):
    L=Image.new('L',(W,H),0);d=ImageDraw.Draw(L);disegna(d)
    return np.asarray(L.filter(ImageFilter.GaussianBlur(sfoc))).astype(np.float32)/255
def linea(p,larg):
    return lambda d:d.line([(x/4,y/4) for x,y in p],fill=255,width=int(larg/4),joint='curve')
def poli(p):
    return lambda d:d.polygon([(x/4,y/4) for x,y in p],fill=255)
h=np.zeros((H,W),np.float32)
def su(s,alt):
    global h
    h=np.maximum(h,s*alt)
# catena centrale e sponde della cascata
su(strato(linea([(1130,575),(1300,530),(1500,570)],130),10),2.3)
# verso il fiume dell'oro la catena scende
su(strato(linea([(1500,570),(1700,480),(1900,590),(2100,630)],130),10),1.55)
su(strato(linea([(1470,620),(1540,860),(1600,1010)],120),10),1.05)
su(strato(linea([(2010,900),(2080,1000),(2170,1040)],110),9),0.95)
# cime della cava di pietra
su(strato(linea([(1700,190),(1850,150),(2010,190),(2170,170)],120),10),3.3)
su(strato(linea([(1680,330),(1790,270),(1880,330)],90),9),2.2)
su(strato(linea([(2150,300),(2170,560)],70),8),2.0)
su(strato(poli([(1900,330),(2130,330),(2140,560),(1960,560)]),10),0.75)
# argilla: altopiano con la parete, piazzale di lavoro più basso
su(strato(poli([(1080,130),(1700,130),(1640,330),(1470,350),(1110,330)]),9),0.95)
su(strato(poli([(1090,350),(1440,350),(1440,470),(1090,470)]),8),0.3)
# foresta in collina
su(strato(poli([(420,130),(1090,130),(1110,700),(900,760),(640,640),(560,400)]),22),0.55)
# rocce nel prato e montagne in basso a sinistra
su(strato(linea([(590,470),(700,560)],70),7),0.9)
su(strato(linea([(230,740),(330,830)],90),8),1.1)
su(strato(linea([(250,1140),(430,1110),(600,1185)],110),9),1.0)
su(strato(linea([(980,1215),(1100,1190)],80),8),0.8)
# altopiano del fiume (l'oro) prima della cascata
su(strato(poli([(1630,640),(2200,620),(2200,900),(1850,940),(1640,840)]),10),0.5)
# dettaglio: le pennellate chiare/scure diventano spigoli solo dove c'è già rilievo
det=lum-np.asarray(Image.fromarray((lum*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3))).astype(np.float32)/255
h+=np.clip(det,-0.15,0.15)*2.2*np.clip(h,0,1.2)
# prato appena mosso
yy,xx=np.mgrid[0:H,0:W]
h+=0.05*(np.sin(xx/17.0)+np.cos(yy/13.0)+1.5)*((xx*4<700)&(yy*4<1000))
# letto del fiume più basso dell'altopiano
r,g,b=a[...,0],a[...,1],a[...,2]
acqua=((b>r*1.08)&(b>g*0.97)).astype(np.float32)
acqua=np.asarray(Image.fromarray((acqua*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3))).astype(np.float32)/255
h-=acqua*0.18*((xx*4>1600)&(yy*4<1000))
# il sentiero giallo fra le due montagne: dall'argilla alla cava di pietra e giù fino al fiume, incassato fra le creste
sent=strato(linea([(1600,335),(1700,355),(1800,385),(1870,420),(1905,480),(1935,545),(2000,590),(2080,625),(2140,660)],75),7)
sent=np.clip(sent*1.6,0,1)
h=h*(1-sent)+0.32*sent
# il piazzale della cava (gli anelli) e quello dell'oro restano piani
for pol,q in [([(1915,335),(2130,335),(2140,560),(1960,560)],0.5),([(1650,670),(1900,665),(1900,830),(1700,840),(1640,760)],0.42)]:
    pz=np.clip(strato(poli(pol),6)*1.5,0,1)
    h=h*(1-pz)+q*pz
piatto=Image.new('L',(W,H),255);d=ImageDraw.Draw(piatto)
def R(x0,y0,x1,y1): d.rectangle((x0/4,y0/4,x1/4,y1/4),fill=0)
R(0,0,2296,104);R(0,1496,2296,1600);R(0,0,100,1600);R(2190,0,2296,1600)
R(80,585,210,1500);R(1170,1050,2190,1500);R(215,1235,1120,1500);R(1105,870,1420,1000);R(440,760,1420,1180);R(1150,620,1420,900)
m=np.asarray(piatto.filter(ImageFilter.GaussianBlur(6))).astype(np.float32)/255
m=np.clip((m-0.4)/0.6,0,1)
h=np.clip(h*m,-0.1,3.8)
Image.fromarray((h/4.0*60000+2000).astype(np.uint16)).save('assets/img/rilievo.png')
# alberi: nel poligono della foresta, sui pixel verdi scuri, lontani dagli anelli
rng=np.random.default_rng(3)
verde=((g>r*1.0)&(g>b*1.12)&(lum<0.55))
dentro=np.asarray(Image.new('L',(W,H),0)).copy()
Lf=Image.new('L',(W,H),0);ImageDraw.Draw(Lf).polygon([(x/4,y/4) for x,y in [(400,120),(1120,120),(1130,720),(900,780),(620,650),(540,400)]],fill=255)
cand=np.argwhere((np.asarray(Lf)>0)&verde);rng.shuffle(cand)
anelli=[[805,378],[868,400],[815,438],[880,448],[795,490],[858,492],[895,538]]
pts=[]
for y,x in cand:
    px,py=x*4.0,y*4.0
    if any((px-q[0])**2+(py-q[1])**2<36**2 for q in pts): continue
    if any((px-q[0])**2+(py-q[1])**2<95**2 for q in anelli): continue
    if 700<px<1000 and 330<py<800: continue     # la radura resta visibile dalla parte dei giocatori
    pts.append([float(px),float(py),round(float(0.8+rng.random()*0.5),2)])
    if len(pts)>=160: break
json.dump(pts,open('assets/alberi.json','w'))
print(len(pts),h.min(),h.max())
gy,gx=np.gradient(h*40)
sh=np.clip(0.75-gx*0.03-gy*0.03,0.2,1.3)
Image.fromarray((a*sh[...,None]*255).clip(0,255).astype(np.uint8)).resize((1148,800)).save('/tmp/rilievo.jpg')
# griglia per il gioco: 288x201 valori float32 (uno ogni 8 unità)
hp=np.asarray(Image.fromarray(h).resize((288,201),Image.BILINEAR)).astype('<f4')
hp.tofile('assets/rilievo.bin'); print(hp.shape,hp.max())
