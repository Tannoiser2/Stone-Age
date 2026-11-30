import json,sys
from PIL import Image
import numpy as np
T='tts/Mods/Images/httpiimgurcom'   # il modulo .ttsmod scompattato nella cartella tts/
O='assets/img/'
b=Image.open(T+'AecXGFXjpg.jpg').convert('RGB')
b.resize((2560,1784),Image.LANCZOS).save(O+'tabellone.jpg',quality=88)
Image.open(T+'R5G6lUYjpg.jpg').convert('RGB').resize((1400,950),Image.LANCZOS).save(O+'plancia.jpg',quality=86)
c=Image.open(T+'eH3D9S1jpg.jpg').convert('RGB')
for i in range(36):
    x,y=(i%10)*600,(i//10)*900
    c.crop((x,y,x+600,y+900)).resize((320,480),Image.LANCZOS).save(O+f'carte/c{i}.jpg',quality=86)
c.crop((5400,5400,6000,6300)).resize((320,480),Image.LANCZOS).save(O+'carte/dorso.jpg',quality=86)
d=json.load(open('tts/Mods/Workshop/581179555.json'))
seen=[]
for o in d['ObjectStates']:
    cm=o.get('CustomMesh')
    if cm and 'j8EmHjsC' in cm['MeshURL']:
        k=cm['DiffuseURL'].split('/')[-1].split('.')[0]
        if k not in seen: seen.append(k)
for i,k in enumerate(seen):
    im=Image.open(T+k+'jpg.jpg').convert('RGB')
    im.crop((8,388,492,1004)).rotate(180).resize((300,382),Image.LANCZOS).save(O+f'edifici/e{i}.jpg',quality=86)
    if i==0: im.crop((510,388,994,1004)).rotate(180).resize((300,382),Image.LANCZOS).save(O+'edifici/dorso.jpg',quality=86)
print(len(seen))
