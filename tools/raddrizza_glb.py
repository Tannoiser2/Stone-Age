# Raddrizza un modello dalla pianta sbilenca (a parallelogramma) in un rettangolo con i lati lungo X e Z.
# Trova le due direzioni dei lati sul contorno della pianta e le porta ad angolo retto, senza cambiare le lunghezze.
# Uso: python3 raddrizza_glb.py ingresso.glb uscita.glb
import sys, numpy as np
sys.path.append('/usr/local/lib/python3.13/site-packages')
from pygltflib import GLTF2
from scipy.spatial import ConvexHull
g=GLTF2().load(sys.argv[1]); blob=bytearray(g.binary_blob())
p=g.meshes[0].primitives[0]; a=g.accessors[p.attributes.POSITION]; bv=g.bufferViews[a.bufferView]
off=(bv.byteOffset or 0)+(a.byteOffset or 0)
v=np.frombuffer(bytes(blob[off:off+a.count*12]),dtype='<f4').reshape(-1,3).copy()
xz=v[:,[0,2]].astype(float)
h=ConvexHull(xz); pts=xz[h.vertices]
e=np.roll(pts,-1,0)-pts; lung=np.hypot(e[:,0],e[:,1]); ang=np.degrees(np.arctan2(e[:,1],e[:,0]))%180
ist=np.zeros(180)
for an,l in zip(ang,lung): ist[int(an)%180]+=l
liscio=sum(np.roll(ist,k) for k in range(-4,5))
a1=int(np.argmax(liscio))
maschera=np.array([min(abs(i-a1),180-abs(i-a1))>30 for i in range(180)])
a2=int(np.argmax(liscio*maschera))
def media(a0):
    sel=[(an,l) for an,l in zip(ang,lung) if min(abs(an-a0),180-abs(an-a0))<8]
    return np.radians(sum(((an-a0+90)%180-90+a0)*l for an,l in sel)/sum(l for _,l in sel))
t1,t2=media(a1),media(a2)
d1=np.array([np.cos(t1),np.sin(t1)]); d2=np.array([np.cos(t2),np.sin(t2)])
print('direzioni dei lati',round(np.degrees(t1),1),round(np.degrees(t2),1))
M=np.linalg.inv(np.column_stack([d1,d2]))      # d1 -> X, d2 -> Z
n=xz@M.T
v[:,0]=n[:,0]; v[:,2]=n[:,1]
if np.linalg.det(M)<0: v[:,2]=-v[:,2]
v[:,0]-=(v[:,0].min()+v[:,0].max())/2; v[:,2]-=(v[:,2].min()+v[:,2].max())/2
blob[off:off+a.count*12]=v.astype('<f4').tobytes()
a.min=[float(q) for q in v.min(0)]; a.max=[float(q) for q in v.max(0)]
g.set_binary_blob(bytes(blob)); g.save(sys.argv[2]); print('misure',np.round(v.min(0),2),np.round(v.max(0),2))
