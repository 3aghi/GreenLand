#!/usr/bin/env python3
"""Where does every item come from? item -> islands, from biome node tables, habitats, creature drops and dungeon/boss loot.
Prints recipes whose inputs need several islands, and items obtainable on only one island. Used by the owner directive
docs/team/OWNER_INTERCONNECTED_WORLD.md. `--json` prints the machine-readable result."""
import json, glob, sys, os
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
def load(name):
    d = json.load(open(f'{ROOT}/data/{name}.json'))
    for f in sorted(glob.glob(f'{ROOT}/data/modules/*.json')):
        m = json.load(open(f))
        if isinstance(m.get(name), dict): d.update(m[name])
    return d
def loot_items(tbl, tables, seen=None):
    out = set(); t = tables.get(tbl)
    if not t: return out
    for e in (t if isinstance(t, list) else t.get('entries', t.get('drops', []))):
        if isinstance(e, dict):
            if 'item' in e: out.add(e['item'])
            if 'table' in e: out |= loot_items(e['table'], tables)
    return out
def analyse():
    nodes, cre, rec, bio, tables = (load(n) for n in ('resource_nodes', 'creatures', 'recipes', 'biomes', 'loot_tables'))
    w = json.load(open(f'{ROOT}/data/world.json'))
    src = {}   # item -> {island: set(source)}
    def add(item, isl, why): src.setdefault(item, {}).setdefault(isl, set()).add(why)
    def node_items(n):
        d = nodes.get(n, {}); return loot_items(d.get('loot_table', ''), tables)
    def cre_items(c):
        d = cre.get(c, {}); return loot_items(d.get('loot_table', ''), tables)
    for r in w['regions']:
        b = bio.get(r['biome'], {})
        for n in b.get('nodes', {}):
            for it in node_items(n): add(it, r['island'], f'node:{n}')
        for c in b.get('creatures', {}):
            for it in cre_items(c): add(it, r['island'], f'creature:{c}')
    reg_island = {r['id']: r['island'] for r in w['regions']}
    for h in w['habitats']:
        isl = reg_island.get(h['region'])
        if 'node' in h:
            for it in node_items(h['node']): add(it, isl, f"habitat:{h['node']}")
        if 'creature' in h:
            for it in cre_items(h['creature']): add(it, isl, f"habitat:{h['creature']}")
    return src, rec, w
if __name__ == '__main__':
    src, rec, w = analyse()
    multi = {}
    for rid, r in rec.items():
        out = set(r.get('outputs', {}))
        isl = set()
        for it in r.get('inputs', {}):
            s = src.get(it)
            if s: isl |= set(s)
        multi[rid] = sorted(isl)
    if '--json' in sys.argv: print(json.dumps({'sources': {k: {i: sorted(v) for i, v in d.items()} for k, d in src.items()}})); sys.exit()
    only = {k: list(v)[0] for k, v in src.items() if len(v) == 1}
    print('items:', len(src), ' single-island items:', len(only))
    print({i: [k for k, v in only.items() if v == i][:12] for i in sorted(set(only.values()))})
