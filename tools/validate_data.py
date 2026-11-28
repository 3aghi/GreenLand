#!/usr/bin/env python3
"""Validates data/*.json: structure, cross references and localization coverage.

Usage: python tools/validate_data.py
Exit code 1 when any error is found.
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data"
# Keep in sync with GameData.TABLES in src/core/game_data.gd
TABLES = ["items", "recipes", "resource_nodes", "creatures", "buildings",
          "biomes", "rarity", "skills", "loot_tables", "quests", "shops", "progression",
          "crops", "abilities", "realms", "maps", "world_contracts"]
errors = []


def err(msg):
    errors.append(msg)


def load(name):
    p = DATA / f"{name}.json"
    if not p.exists():
        err(f"missing data/{name}.json")
        return {}
    try:
        d = json.loads(p.read_text(encoding="utf-8"))
    except json.JSONDecodeError as e:
        err(f"data/{name}.json invalid JSON: {e}")
        return {}
    if not isinstance(d, dict):
        err(f"data/{name}.json must be a JSON object keyed by id")
        return {}
    return d


def merge_modules(t):
    mdir = DATA / "modules"
    if not mdir.exists():
        return
    for f in sorted(mdir.glob("*.json")):
        try:
            d = json.loads(f.read_text(encoding="utf-8"))
        except json.JSONDecodeError as e:
            err(f"data/modules/{f.name} invalid JSON: {e}")
            continue
        for table, entries in d.items():
            t.setdefault(table, {})
            for eid, edef in entries.items():
                if eid in t[table]:
                    err(f"data/modules/{f.name}: duplicate id {table}.{eid}")
                else:
                    t[table][eid] = edef


def main():
    t = {n: load(n) for n in TABLES}
    merge_modules(t)
    loc = {}
    for lang in ("en", "fa"):
        p = DATA / "localization" / f"{lang}.json"
        if not p.exists():
            err(f"missing data/localization/{lang}.json")
            loc[lang] = {}
        else:
            loc[lang] = json.loads(p.read_text(encoding="utf-8"))
        for mf in sorted((DATA / "localization" / "modules").glob(f"*.{lang}.json")) if (DATA / "localization" / "modules").exists() else []:
            for k, v in json.loads(mf.read_text(encoding="utf-8")).items():
                loc[lang].setdefault(k, v)

    # name_key / desc_key coverage
    # recipes and loot_tables have no player-visible name of their own
    NAMELESS = {"recipes", "loot_tables", "progression", "crops", "world_event_config", "codex_config", "daily_config", "realms"}
    for table, entries in t.items():
        if table == "world_contracts":
            continue  # this table is a versioned catalogue envelope; validated below
        for eid, e in entries.items():
            if not isinstance(e, dict):
                err(f"{table}.{eid}: entry must be an object")
                continue
            for key_field in ("name_key", "desc_key"):
                k = e.get(key_field)
                if key_field == "name_key" and not k and table not in NAMELESS:
                    err(f"{table}.{eid}: missing name_key")
                if k:
                    for lang in ("en", "fa"):
                        if k not in loc[lang]:
                            err(f"{table}.{eid}: localization key '{k}' missing in {lang}.json")
    # keys present in only one language
    for k in set(loc["en"]) ^ set(loc["fa"]):
        err(f"localization key '{k}' exists in only one of en.json / fa.json")

    # Every selectable realm is a shard of the same canonical geography.
    canonical_worlds = {r.get("canonical_world_id") for r in t["realms"].values()}
    if "" in canonical_worlds or None in canonical_worlds:
        err("realms: every realm must declare canonical_world_id")
    if len(canonical_worlds) > 1:
        err("realms: all selectable realms must share one canonical_world_id")
    for rid, realm in t["realms"].items():
        if int(realm.get("capacity", 0)) < 1:
            err(f"realms.{rid}: capacity must be positive")
        if not isinstance(realm.get("enabled", True), bool):
            err(f"realms.{rid}: enabled must be boolean")

    items, rarity = t["items"], t["rarity"]
    for iid, it in items.items():
        if it.get("rarity") not in rarity:
            err(f"items.{iid}: unknown rarity {it.get('rarity')}")
    building_ids = set(t["buildings"]) | {b.get("station") for b in t["buildings"].values() if b.get("station")}
    for rid, r in t["recipes"].items():
        st = r.get("station", "none")
        if st != "none" and st not in building_ids:
            err(f"recipes.{rid}: unknown station {st}")
        for side in ("inputs", "outputs"):
            for iid in r.get(side, {}):
                if iid not in items:
                    err(f"recipes.{rid}.{side}: unknown item {iid}")
        if r.get("skill") and r["skill"] not in t["skills"]:
            err(f"recipes.{rid}: unknown skill {r['skill']}")
    for lid, lt in t["loot_tables"].items():
        for e in lt.get("entries", []):
            if e.get("item") not in items:
                err(f"loot_tables.{lid}: unknown item {e.get('item')}")
    for nid, n in t["resource_nodes"].items():
        if n.get("loot_table") not in t["loot_tables"]:
            err(f"resource_nodes.{nid}: unknown loot_table {n.get('loot_table')}")
    for cid, c in t["creatures"].items():
        if "loot" in c:  # inline drop table {item: count}, used by CombatSystem when loot_table is absent
            for iid in c["loot"]:
                if iid not in items: err(f"creatures.{cid}.loot: unknown item {iid}")
        elif c.get("loot_table") not in t["loot_tables"]:
            err(f"creatures.{cid}: unknown loot_table {c.get('loot_table')}")
        for f in c.get("taming", {}).get("foods", []):
            if f not in items:
                err(f"creatures.{cid}.taming: unknown food {f}")
    for bid, b in t["buildings"].items():
        for iid in b.get("cost", {}):
            if iid not in items:
                err(f"buildings.{bid}.cost: unknown item {iid}")
    for bid, b in t["biomes"].items():
        for nid in b.get("nodes", {}):
            if nid not in t["resource_nodes"]:
                err(f"biomes.{bid}.nodes: unknown resource node {nid}")
        for cid in b.get("creatures", {}):
            if cid not in t["creatures"]:
                err(f"biomes.{bid}.creatures: unknown creature {cid}")
    for sid, s in t["shops"].items():
        for side in ("buys", "sells"):
            for iid in s.get(side, {}):
                if iid not in items:
                    err(f"shops.{sid}.{side}: unknown item {iid}")
    for seed_id, c in t["crops"].items():
        if seed_id not in items: err(f"crops.{seed_id}: seed is not an item")
        if c.get("crop") not in items: err(f"crops.{seed_id}: unknown crop item {c.get('crop')}")
    for contract_id, contract in t["world_contracts"].get("contracts", {}).items():
        if contract.get("map_id") not in t["maps"] and str(contract.get("map_id")) not in t["maps"]:
            err(f"world_contracts.{contract_id}: unknown map_id {contract.get('map_id')}")
        for objective in contract.get("objectives", []):
            kind = objective.get("type")
            ref = {"gather": ("item", items), "harvest": ("item", items),
                   "craft": ("recipe", t["recipes"]), "kill": ("creature", t["creatures"]),
                   "tame": ("creature", t["creatures"]), "build": ("building", t["buildings"])}.get(kind)
            if kind in ("map", "dungeon_clear"):
                if kind == "map" and str(objective.get("map_id")) not in t["maps"]:
                    err(f"world_contracts.{contract_id}: unknown objective map {objective.get('map_id')}")
            elif ref is None:
                err(f"world_contracts.{contract_id}: unknown objective type {kind}")
            elif objective.get(ref[0]) not in ref[1]:
                err(f"world_contracts.{contract_id}: unknown {ref[0]} {objective.get(ref[0])}")
        for iid in contract.get("rewards", {}).get("items", {}):
            if iid not in items:
                err(f"world_contracts.{contract_id}: unknown reward item {iid}")
        for key_field in ("name_key", "desc_key"):
            key = contract.get(key_field)
            if not key:
                err(f"world_contracts.{contract_id}: missing {key_field}")
            else:
                for lang in ("en", "fa"):
                    if key not in loc[lang]:
                        err(f"world_contracts.{contract_id}: localization key {key} missing in {lang}.json")
        if int(contract.get("min_level", 1)) < 1:
            err(f"world_contracts.{contract_id}: min_level must be at least 1")
        site = contract.get("site", {})
        if not isinstance(site, dict) or not isinstance(site.get("x"), (int, float)) or not isinstance(site.get("z"), (int, float)):
            err(f"world_contracts.{contract_id}: site must have numeric x and z")
        else:
            if float(site.get("radius", 0)) <= 0:
                err(f"world_contracts.{contract_id}: site radius must be positive")
            site_key = site.get("name_key")
            if not site_key:
                err(f"world_contracts.{contract_id}: site is missing name_key")
            else:
                for lang in ("en", "fa"):
                    if site_key not in loc[lang]:
                        err(f"world_contracts.{contract_id}: site localization key {site_key} missing in {lang}.json")
        for objective in contract.get("objectives", []):
            if int(objective.get("count", 1)) < 1:
                err(f"world_contracts.{contract_id}: objective count must be positive")

    for qid, q in t["quests"].items():
        for o in q.get("objectives", []):
            kind = o.get("type")
            if kind in ("map", "dungeon_clear"): continue
            if kind == "build" and "ids" in o:
                for bid in o["ids"]:
                    if bid not in t["buildings"]: err(f"quests.{qid}: objective references unknown building {bid}")
                continue
            if kind == "kill" and "types" in o:
                for cid in o["types"]:
                    if cid not in t["creatures"]: err(f"quests.{qid}: objective references unknown creature {cid}")
                continue
            if kind == "tame" and "creature" not in o: continue
            if kind == "level": continue
            if kind == "codex":
                cat, _, cid = str(o.get("key", "")).partition(":")
                world_regions = {r["id"] for r in json.load(open(ROOT / "data" / "world.json"))["regions"]}
                landform_kinds = {"peak", "mesa", "valley", "crater", "terrace", "river", "pond", "summit", "ridge", "cave", "cave_cleared"}
                pool = {"materials": items, "creatures": t["creatures"], "biomes": t["biomes"], "regions": world_regions, "landforms": landform_kinds}.get(cat)
                if cat not in ("materials", "creatures", "biomes", "places", "dungeons", "regions", "landforms") or not cid:
                    err(f"quests.{qid}: bad codex key {o.get('key')}")
                elif pool is not None and cid not in pool:
                    err(f"quests.{qid}: codex key references unknown {cat} id {cid}")
                continue
            ref = {"gather": ("item", items), "craft": ("recipe", t["recipes"]),
                   "build": ("building", t["buildings"]), "kill": ("creature", t["creatures"]),
                   "tame": ("creature", t["creatures"]), "harvest": ("item", items)}.get(kind)
            if ref is None:
                err(f"quests.{qid}: unknown objective type {kind}")
            elif o.get(ref[0]) not in ref[1]:
                err(f"quests.{qid}: objective references unknown {ref[0]} {o.get(ref[0])}")
        for iid in q.get("rewards", {}).get("items", {}):
            if iid not in items:
                err(f"quests.{qid}.rewards: unknown item {iid}")

    for e in errors:
        print("ERROR", e)
    counts = ", ".join(f"{n}={len(t[n])}" for n in TABLES)
    print(f"validate_data: {len(errors)} errors ({counts}; localization keys en={len(loc['en'])}, fa={len(loc['fa'])})")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
