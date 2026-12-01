# Alleggerisce un GLB statico: tiene la sola texture del colore, in JPEG 1024.
# Uso: python3 alleggerisci_glb.py ingresso.glb uscita.glb
import sys, io
sys.path.append('/usr/local/lib/python3.13/site-packages')
from pygltflib import GLTF2, BufferView, Buffer
from PIL import Image
g=GLTF2().load(sys.argv[1]); blob=g.binary_blob()
nuovo=bytearray(); viste=[]
def aggiungi(dati,target=None,stride=None):
    while len(nuovo)%4: nuovo.append(0)
    viste.append(BufferView(buffer=0,byteOffset=len(nuovo),byteLength=len(dati),target=target,byteStride=stride))
    nuovo.extend(dati); return len(viste)-1
img_views={i.bufferView for i in g.images}
mappa={}
for k,v in enumerate(g.bufferViews):
    if k in img_views: continue
    mappa[k]=aggiungi(blob[(v.byteOffset or 0):(v.byteOffset or 0)+v.byteLength],v.target,v.byteStride)
for a in g.accessors: a.bufferView=mappa[a.bufferView]
mat=g.materials[0]; tx=mat.pbrMetallicRoughness.baseColorTexture.index
src=g.textures[tx].source
iv=g.bufferViews[g.images[src].bufferView]
im=Image.open(io.BytesIO(blob[(iv.byteOffset or 0):(iv.byteOffset or 0)+iv.byteLength])).convert('RGB').resize((1024,1024),Image.LANCZOS)
b=io.BytesIO(); im.save(b,'JPEG',quality=86)
g.images=[g.images[src]]; g.images[0].bufferView=aggiungi(b.getvalue()); g.images[0].mimeType='image/jpeg'; g.images[0].uri=None
g.textures=[g.textures[tx]]; g.textures[0].source=0
mat.pbrMetallicRoughness.baseColorTexture.index=0
mat.pbrMetallicRoughness.metallicRoughnessTexture=None; mat.pbrMetallicRoughness.metallicFactor=0.0; mat.pbrMetallicRoughness.roughnessFactor=1.0
mat.normalTexture=None; mat.emissiveTexture=None; mat.occlusionTexture=None; mat.emissiveFactor=[0,0,0]
g.materials=[mat]
g.bufferViews=viste; g.buffers=[Buffer(byteLength=len(nuovo))]
g.set_binary_blob(bytes(nuovo)); g.save(sys.argv[2])
import os
p=g.meshes[0].primitives[0]
print(sys.argv[2], os.path.getsize(sys.argv[2]), 'tri', g.accessors[p.indices].count//3, 'min', g.accessors[p.attributes.POSITION].min, 'max', g.accessors[p.attributes.POSITION].max, 'nodi', [(n.name,n.scale,n.rotation,n.translation) for n in g.nodes])
