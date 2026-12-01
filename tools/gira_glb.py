# Gira un GLB statico di 90 gradi attorno alla verticale (ciò che guardava +X guarda +Z): serve prima del rig,
# che vuole il personaggio rivolto in avanti. Uso: python3 gira_glb.py ingresso.glb uscita.glb
import sys, numpy as np
sys.path.append('/usr/local/lib/python3.13/site-packages')
from pygltflib import GLTF2
g=GLTF2().load(sys.argv[1]); blob=bytearray(g.binary_blob())
fatti=set()
for m in g.meshes:
    for p in m.primitives:
        for ai in (p.attributes.POSITION, p.attributes.NORMAL):
            if ai is None or ai in fatti: continue
            fatti.add(ai)
            a=g.accessors[ai]; bv=g.bufferViews[a.bufferView]
            off=(bv.byteOffset or 0)+(a.byteOffset or 0); st=bv.byteStride or 12
            assert st==12
            v=np.frombuffer(bytes(blob[off:off+a.count*12]),dtype='<f4').reshape(-1,3).copy()
            x=v[:,0].copy(); v[:,0]=-v[:,2]; v[:,2]=x
            blob[off:off+a.count*12]=v.astype('<f4').tobytes()
            if a.min: a.min=[float(t) for t in v.min(0)]; a.max=[float(t) for t in v.max(0)]
g.set_binary_blob(bytes(blob)); g.save(sys.argv[2]); print('girato', sys.argv[2])
