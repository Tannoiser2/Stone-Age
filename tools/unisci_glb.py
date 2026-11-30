# Unisce il modello riggato di Meshy e le sue animazioni in un solo GLB leggero (texture JPEG 1024).
import sys, io, struct
sys.path.append('/usr/local/lib/python3.13/site-packages')
from pygltflib import GLTF2, BufferView, Accessor, Animation, Buffer
from PIL import Image
D=sys.argv[1]; OUT=sys.argv[2]; CLIP=sys.argv[3:]      # nome=file.glb ...
g=GLTF2().load(D+'/rigged.glb'); blob=g.binary_blob()
nuovo=bytearray(); viste=[]
def aggiungi(dati,target=None,stride=None):
    while len(nuovo)%4: nuovo.append(0)
    v=BufferView(buffer=0,byteOffset=len(nuovo),byteLength=len(dati),target=target,byteStride=stride)
    nuovo.extend(dati); viste.append(v); return len(viste)-1
img_views={i.bufferView for i in g.images}
mappa={}
for k,v in enumerate(g.bufferViews):
    if k in img_views: continue
    mappa[k]=aggiungi(blob[(v.byteOffset or 0):(v.byteOffset or 0)+v.byteLength],v.target,v.byteStride)
for a in g.accessors: a.bufferView=mappa[a.bufferView]
# texture del colore: JPEG 1024
mat=g.materials[0]
src=g.textures[mat.pbrMetallicRoughness.baseColorTexture.index].source
iv=g.bufferViews[g.images[src].bufferView]
im=Image.open(io.BytesIO(blob[(iv.byteOffset or 0):(iv.byteOffset or 0)+iv.byteLength])).convert('RGB').resize((1024,1024),Image.LANCZOS)
b=io.BytesIO(); im.save(b,'JPEG',quality=88)
g.images=[g.images[src]]; g.images[0].bufferView=aggiungi(b.getvalue()); g.images[0].mimeType='image/jpeg'
g.textures=[g.textures[mat.pbrMetallicRoughness.baseColorTexture.index]]; g.textures[0].source=0
mat.pbrMetallicRoughness.baseColorTexture.index=0
mat.pbrMetallicRoughness.metallicRoughnessTexture=None; mat.pbrMetallicRoughness.metallicFactor=0.0; mat.pbrMetallicRoughness.roughnessFactor=0.9
mat.normalTexture=None; mat.emissiveTexture=None; mat.occlusionTexture=None; mat.emissiveFactor=[0,0,0]
g.animations=[]
nomi=[n.name for n in g.nodes]
SZ={'SCALAR':1,'VEC3':3,'VEC4':4}
for c in CLIP:
    nome,f=c.split('=')
    h=GLTF2().load(D+'/'+f); hb=h.binary_blob()
    assert [n.name for n in h.nodes]==nomi, 'ossa diverse in '+f
    an=h.animations[0]; an.name=nome; rem={}
    for s in an.samplers:
        for attr in ('input','output'):
            ai=getattr(s,attr)
            if ai not in rem:
                acc=h.accessors[ai]; bv=h.bufferViews[acc.bufferView]
                n=acc.count*SZ[acc.type]*4
                off=(bv.byteOffset or 0)+(acc.byteOffset or 0)
                acc.bufferView=aggiungi(hb[off:off+n]); acc.byteOffset=0
                g.accessors.append(acc); rem[ai]=len(g.accessors)-1
            setattr(s,attr,rem[ai])
    g.animations.append(an)
    print(nome, 'durata', g.accessors[an.samplers[0].input].max, 'canali', len(an.channels))
g.bufferViews=viste; g.buffers=[Buffer(byteLength=len(nuovo))]
g.set_binary_blob(bytes(nuovo)); g.save(OUT)
import os; print(OUT, os.path.getsize(OUT))
