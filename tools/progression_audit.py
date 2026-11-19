#!/usr/bin/env python3
"""Progression audit: which items/recipes/creatures can a fresh player actually reach?
Sources: starter kit, resource-node loot (nodes that exist), creature loot, shop sells (needs coin), crop harvests/seeds,
quest rewards, building costs, recipe outputs (fixpoint). Prints holes; exit 1 when --strict and holes exist."""
import json, glob, sys, os
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data')
def load(n):
    d = json.load(open(os.path.join(R, n + '.json')))
    for f in sorted(glob.glob(os.path.join(R, 'modules', '*.json'))):
        m = json.load(open(f))
        if isinstance(m.get(n), dict): d.update(m[n])
    return d
items, recipes, creatures, nodes, loot, shops, crops, quests, buildings, prog = (load(n) for n in
    ['items', 'recipes', 'creatures', 'resource_nodes', 'loot_tables', 'shops', 'crops', 'quests', 'buildings', 'progression'])
def table_items(name_or_dict):
    t = loot.get(name_or_dict, {}) if isinstance(name_or_dict, str) else name_or_dict
    found = set()
    def walk(x):
        if isinstance(x, dict):
            if isinstance(x.get('item'), str): found.add(x['item'])
            for k, v in x.items(): walk(v)
        elif isinstance(x, list):
            for v in x: walk(v)
    walk(t)
    if isinstance(t, dict) and 'entries' not in t and 'item' not in t: found |= {k for k, v in t.items() if isinstance(v, (int, float, dict))}
    return found
have = set(prog['starter']['kit'])
sources = {}
def add(it, why):
    if it not in have: sources.setdefault(it, why)
for n, d in nodes.items():
    for it in table_items(d.get('loot_table', '')): add(it, 'node:' + n)
for c, d in creatures.items():
    for it in table_items(d.get('loot_table', '') or d.get('loot', {})): add(it, 'creature:' + c)
for q, d in quests.items():
    for it in (d.get('rewards', {}).get('items', {}) or {}): add(it, 'quest:' + q)
for s, d in shops.items():
    for it in d.get('sells', {}): add(it, 'shop:' + s)
for seed, d in crops.items():
    add(d['crop'], 'crop:' + seed)
    add(seed, 'crop-seed:' + seed)
# granted by code (cooking failure, enchanting, world activities, treasure hunts)
for it in ('example_berry_jam', 'burnt_food', 'enchant_stone', 'expedition_token', 'treasure_map'): add(it, 'code')
# fishing yields (hard-coded in the fishing system)
import re
fs = open(os.path.join(R, '..', 'src', 'sim', 'systems', 'fishing_system.gd')).read()
for it in set(re.findall(r'"([a-z_]+)"', fs)):
    if it in items: add(it, 'fishing')
# drinking at a shore bottles fresh water
add('fresh_water', 'drink')
# pets produce items (PetManagementSystem PRODUCE table)
pf = open(os.path.join(R, '..', 'src', 'sim', 'modules', 'petui_management_system.gd')).read()
for it in re.findall(r'"item": "([a-z_]+)"', pf): add(it, 'pet')
# every loot table is some kind of source (dungeon chests, fishing, ...): count them as "other"
for t, d in loot.items():
    for it in table_items(t): add(it, 'loot_table:' + t)
reach = set(have) | set(sources)
crafted = {}
changed = True
while changed:
    changed = False
    for r, d in recipes.items():
        if all(i in reach for i in d['inputs']):
            for o in d['outputs']:
                if o not in reach: reach.add(o); crafted[o] = 'recipe:' + r; changed = True
problems = []
for it in items:
    if it not in reach: problems.append(f'UNREACHABLE item {it}')
for r, d in recipes.items():
    miss = [i for i in d['inputs'] if i not in reach]
    if miss: problems.append(f'recipe {r}: inputs unreachable {miss}')
    for o in d['outputs']:
        if o not in items: problems.append(f'recipe {r}: output {o} is not an item')
    st = d.get('station', 'none')
    if st != 'none' and not any(b.get('station') == st for b in buildings.values()): problems.append(f'recipe {r}: no building provides station {st}')
for b, d in buildings.items():
    miss = [i for i in d.get('cost', {}) if i not in reach]
    if miss: problems.append(f'building {b}: cost unreachable {miss}')
for sh, d in shops.items():
    for it in list(d.get('sells', {})) + list(d.get('buys', {})):
        if it not in items: problems.append(f'shop {sh}: unknown item {it}')
# items nothing ever uses and no one can obtain except by loot are fine; items that are craft-only but never craftable were caught above.
print(f'items {len(items)} reachable {len(reach & set(items))}  recipes {len(recipes)}  problems {len(problems)}')
for p in sorted(problems): print(' ', p)
if '--strict' in sys.argv and problems: sys.exit(1)
