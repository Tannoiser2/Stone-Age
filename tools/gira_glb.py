# Gira un GLB statico attorno alla verticale di un angolo in gradi (stesso verso della rotazione Y di Godot) e lo riscrive.
# Serve a raddrizzare i modelli che dentro il file sono girati (per il rig il personaggio deve guardare +Z).
# Uso: python3 gira_glb.py ingresso.glb uscita.glb gradi
import sys, math, numpy as np
sys.path.append('/usr/local/lib/python3.13/site-packages')
from pygltflib import GLTF2
g=GLTF2().load(sys.argv[1]); blob=bytearray(g.binary_blob())
t=math.radians(float(sys.argv[3]) if len(sys.argv)>3 else -90.0); c,s=math.cos(t),math.sin(t)
fatti=set()
for m in g.meshes:
    for p in m.primitives:
        for ai in (p.attributes.POSITION, p.attributes.NORMAL):
            if ai is None or ai in fatti: continue
            fatti.add(ai)
            a=g.accessors[ai]; bv=g.bufferViews[a.bufferView]
            off=(bv.byteOffset or 0)+(a.byteOffset or 0)
            assert (bv.byteStride or 12)==12
            v=np.frombuffer(bytes(blob[off:off+a.count*12]),dtype='<f4').reshape(-1,3).copy()
            x=v[:,0].copy(); z=v[:,2].copy(); v[:,0]=x*c+z*s; v[:,2]=-x*s+z*c
            blob[off:off+a.count*12]=v.astype('<f4').tobytes()
            if a.min: a.min=[float(q) for q in v.min(0)]; a.max=[float(q) for q in v.max(0)]
            if ai==p.attributes.POSITION: print('misure', np.round(v.min(0),2), np.round(v.max(0),2))
g.set_binary_blob(bytes(blob)); g.save(sys.argv[2]); print('girato', sys.argv[2])
