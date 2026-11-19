import json,struct,os
from PIL import Image
S='/tmp/sheets'
rows=[l.rstrip('\n').split('\t') for l in open(S+'/index.tsv')]
# actual path per (sheet,slot)
paths={}
for f in os.listdir(S):
    if f.startswith('list_'):
        n=int(f[5:8])
        for k,l in enumerate(open(f'{S}/{f}').read().split('\n')):
            if l: paths[(n,k)]=l
def draco(p):
    try:
        with open(p,'rb') as f:
            h=f.read(20); ln=struct.unpack('<I',h[12:16])[0]
            return b'KHR_draco_mesh_compression' in f.read(ln)
    except Exception: return None
man=[];nd=0
for s,k,src,rel,b in rows:
    s=int(s);k=int(k);d=draco(paths[(s,k)]);nd+=bool(d)
    parts=rel.split('/')
    cat=parts[2] if parts[0]=='source_assets' else parts[1]
    if cat=='packs' : cat=parts[2]
    man.append([s,k,src,rel,int(b),1 if d else 0])
json.dump(man,open('manifest.json','w'),separators=(',',':'))
print(len(man),'draco',nd)
for n in range(96):
    im=Image.open(f'{S}/s_{n:03d}.png').convert('RGB').crop((166,162,1430,842))
    im.save(f'sheet_{n:03d}.jpg',quality=70,optimize=True)
