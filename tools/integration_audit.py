#!/usr/bin/env python3
"""Integration audit: finds content that exists but is not connected to the rest of the game.
Owner directive 2026-11-19: stop adding new systems, connect and complete what exists.
Sections (each prints a count and the ids): unsourced items, unused materials, creatures that never spawn,
creatures without a 3D model file, resource nodes never placed, buildings that cannot be built, orphan loot tables,
recipes with unsourced inputs. `--json` prints machine-readable output. Exit code 0 always (report tool)."""
import json, glob, os, sys, re
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
def load(name):
    d = json.load(open(f'{ROOT}/data/{name}.json'))
    for f in sorted(glob.glob(f'{ROOT}/data/modules/*.json')):
        m = json.load(open(f))
        if isinstance(m.get(name), dict): d.update(m[name])
    return d
items, recipes, creatures, buildings, nodes, shops, quests, loot, crops, biomes = (
    load(n) for n in ('items', 'recipes', 'creatures', 'buildings', 'resource_nodes', 'shops', 'quests', 'loot_tables', 'crops', 'biomes'))
world = json.load(open(f'{ROOT}/data/world.json'))
raw_text = ''
for f in glob.glob(f'{ROOT}/data/**/*.json', recursive=True):
    if '/localization/' not in f: raw_text += open(f).read()
code = ''
for f in glob.glob(f'{ROOT}/src/**/*.gd', recursive=True): code += open(f).read()

def loot_entries(t):
    t = loot.get(t)
    if not t: return []
    return t if isinstance(t, list) else t.get('entries', t.get('drops', []))
sourced = set()
for t in loot:
    for e in loot_entries(t):
        if isinstance(e, dict) and 'item' in e: sourced.add(e['item'])
for r in recipes.values(): sourced |= set(r.get('outputs', {}))
for c in crops.values():
    sourced.add(c.get('crop', ''))
for q in quests.values(): sourced |= set(q.get('rewards', {}).get('items', {}))
for s in shops.values():
    for k, v in s.items():
        if k in ('buys', 'name_key'): continue
        if isinstance(v, dict): sourced |= set(v)
        elif isinstance(v, list): sourced |= {x if isinstance(x, str) else x.get('item', '') for x in v}
for b in buildings.values(): sourced |= set(b.get('kit', {}) if isinstance(b.get('kit'), dict) else [])
def in_code(i): return f'"{i}"' in code
out = {}
out['unsourced_items'] = sorted(i for i in items if i not in sourced and not in_code(i))
used = set()
for r in recipes.values(): used |= set(r.get('inputs', {}))
for b in buildings.values(): used |= set(b.get('cost', {}))
for q in quests.values():
    for o in q.get('objectives', []): used.add(o.get('item', ''))
for s in shops.values(): used |= set(s.get('buys', {}))
out['unused_materials'] = sorted(i for i, d in items.items() if d.get('category') == 'material' and i not in used and not in_code(i)
                                  and not re.search(r'"%s"\s*:\s*\{[^}]*"(food|heal|hunger)' % i, raw_text))
spawn = set()
for b in biomes.values(): spawn |= set(b.get('creatures', {}))
for h in world.get('habitats', []): spawn |= {h.get('creature', '')}
spawn_text = raw_text
out['creatures_never_spawn'] = sorted(c for c in creatures if c not in spawn and spawn_text.count(f'"{c}"') <= 1 and not in_code(c))
procedural = ''
for f in ('creature_models.gd', 'placeholder_factory.gd', 'model_override.gd'):
    procedural += open(f'{ROOT}/src/client/{f}').read()
def has_model(c):
    d = creatures[c]
    cand = [d.get('model', ''), f'assets/models/creatures/{c}.glb']
    base = c.replace('_maiden', '')
    if f'"{c}"' in procedural or f'"{base}"' in procedural: return True
    return any(m and os.path.exists(f'{ROOT}/{m.replace("res://", "")}') for m in cand)
out['creatures_without_model_file'] = sorted(c for c in creatures if not has_model(c) and not in_code(f'{c}_model'))
placed = set()
for b in biomes.values(): placed |= set(b.get('nodes', {}))
for h in world.get('habitats', []): placed |= {h.get('node', '')}
out['nodes_never_placed'] = sorted(n for n in nodes if n not in placed and raw_text.count(f'"{n}"') <= 1 and not in_code(n))
buildable = set()
for r in recipes.values(): buildable |= set(r.get('outputs', {}))
out['buildings_without_way_to_build'] = sorted(b for b, d in buildings.items() if not d.get('cost') and not any(b in i for i in buildable) and not in_code(b))
used_tables = set(re.findall(r'"loot_table"\s*:\s*"([^"]+)"', raw_text)) | set(re.findall(r'"loot"\s*:\s*"([^"]+)"', raw_text))
out['orphan_loot_tables'] = sorted(t for t in loot if t not in used_tables and raw_text.count(f'"{t}"') <= 1 and not in_code(t))
bad = {}
for rid, r in recipes.items():
    miss = [i for i in r.get('inputs', {}) if i not in sourced and i not in ('coin',) and not in_code(i)]
    if miss: bad[rid] = miss
out['recipes_with_unsourced_inputs'] = bad
if '--json' in sys.argv: print(json.dumps(out, indent=1)); sys.exit(0)
for k, v in out.items():
    print(f'== {k}: {len(v)}')
    for x in (list(v.items()) if isinstance(v, dict) else v)[:60]: print('  ', x)
