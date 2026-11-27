#!/usr/bin/env python3
"""Language audit: English strings must contain no Persian, Persian strings no stray English words.
Allowed Latin in Persian: brand/units/keys listed in ALLOW. Exit 1 on problems."""
import json,glob,re,sys
ALLOW={'PvP','AI','HUD','FPS','GL1','IP','UDP','HTTPS','Wi','Fi','X','Z','ms','XP','HP','3AGHI','OK','ID','NPC','PIN','Chaos','IPs','kg','km','TNT','GPS','GB','MB','AGHI','PORT'}
def load(kind):
    d=json.load(open(f'data/localization/{kind}.json'))
    for f in glob.glob(f'data/localization/modules/*.{kind}.json'): d.update(json.load(open(f)))
    return d
def flat(d):
    for k,v in d.items():
        if isinstance(v,str): yield k,v
        elif isinstance(v,dict):
            for k2,v2 in flat(v): yield f'{k}.{k2}',v2
en,fa=load('en'),load('fa')
per=re.compile('[؀-ۿ]'); lat=re.compile(r'[A-Za-z][A-Za-z_]{2,}')
bad=[]
for k,v in flat(en):
    if per.search(v): bad.append(('en-has-persian',k,v))
for k,v in flat(fa):
    w=[x for x in lat.findall(re.sub(r'\{\d\}|%[sd]','',v)) if x not in ALLOW]
    if w: bad.append(('fa-has-english',k,v[:110]))
for k in en:
    if k not in fa: bad.append(('missing-fa',k,''))
for k in fa:
    if k not in en: bad.append(('missing-en',k,''))
for b in bad[:int(sys.argv[1]) if len(sys.argv)>1 else 40]: print(*b)
print('language problems:',len(bad))
sys.exit(1 if bad else 0)
