#!/usr/bin/env python3
"""Import a pinned, licence-audited selection of Quaternius CC0 GLBs."""
from __future__ import annotations
import argparse, hashlib, json, shutil, subprocess
from pathlib import Path

SOURCE_REPO = "https://github.com/trebeljahr/quaternius-showcase"
SOURCE_COMMIT = "0128ca510d653bb04d6d1e4885bd8890b5050b4f"
PACKS = [
    ("crops_pack", "crops_pack", "Ultimate Crops Pack", "farming / harvest stages", 102),
    ("dinosaurs_pack", "dinosaurs_pack", "Animated Dinosaur Pack", "creatures / dinosaurs", 6),
    ("easy_enemies_pack", "easy_enemies_pack", "Easy Enemy Pack", "creatures / enemies", 6),
    ("house_interior_pack", "house_interior_pack", "Ultimate House Interior Pack", "interiors / furniture", 123),
    ("medieval_village_pack", "medieval_village_pack", "Medieval Village Pack", "buildings / village", 44),
    ("medieval_weapons_pack", "medieval_weapons_pack", "Modular Weapons Pack", "weapons / equipment", 24),
    ("modular_dungeon_pack_1", "modular_dungeon_1", "Modular Dungeons Pack", "dungeon / modular pieces", 48),
    ("modular_dungeon_pack_2", "modular_dungeon_pack", "Modular Dungeon Pack", "dungeon / modular pieces", 41),
    ("nature_pack", "nature_pack", "Ultimate Nature Pack", "nature / foliage / rocks", 150),
    ("rpg_items_pack", "rpg_items_pack", "Ultimate RPG Pack", "RPG / equipment / items", 106),
    ("ships_pack", "ships_pack", "Ships Pack", "transport / ships", 6),
    ("street_pack", "street_pack", "Modular Streets Pack", "roads / street modules", 25),
    ("survival_pack", "survival_pack", "Survival Pack", "survival / tools / camp props", 53),
    ("single_knight_pack", "single_knight_pack", "Animated Knight Pack", "character / knight", 9),
    ("cyberpunk_pack", "cyberpunk_pack", "Cyberpunk Game Kit", "sci-fi / cyberpunk", 71),
    ("modular_sci_fi_pack", "modular_sci_fi", "Ultimate Modular Sci-Fi Pack", "sci-fi / modular environment", 91),
    ("modular_sci_fi_guns_pack", "modular_sci_fi_guns_pack", "Sci-Fi Modular Gun Pack", "sci-fi / weapons", 78),
    ("ultimate_space_pack", "ultimate_space_pack", "Ultimate Space Kit", "space / props / enemies", 92),
]

def parse_license_table(text):
    rows, tick = {}, chr(96)
    for line in text.splitlines():
        if not line.lstrip().startswith("|"):
            continue
        parts = [part.strip() for part in line.strip().strip("|").split("|")]
        if len(parts) >= 4 and parts[0].startswith(tick):
            rows[parts[0].strip(tick)] = (parts[1], parts[2], parts[3])
    return rows

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--destination", type=Path, required=True)
    args = parser.parse_args()
    source, destination = args.source.resolve(), args.destination.resolve()
    license_path = source / "LICENSES.md"
    if not license_path.is_file():
        raise SystemExit("Missing upstream LICENSES.md")
    actual_commit = subprocess.run(
        ["git", "-C", str(source), "rev-parse", "HEAD"],
        check=True, capture_output=True, text=True
    ).stdout.strip()
    if actual_commit != SOURCE_COMMIT:
        raise SystemExit("Unexpected upstream commit: " + actual_commit)
    licenses = parse_license_table(license_path.read_text(encoding="utf-8"))

    if destination.exists():
        manifest_path = destination / "MANIFEST.json"
        if manifest_path.is_file():
            old = json.loads(manifest_path.read_text(encoding="utf-8"))
            if old.get("source_commit") == SOURCE_COMMIT:
                print(json.dumps({"status": "already-imported", "models": old.get("total_models"),
                                  "bytes": old.get("total_bytes")}, indent=2))
                return
        raise SystemExit("Destination exists and is not this pinned import: " + str(destination))

    staging = destination.with_name(destination.name + ".staging")
    if staging.exists():
        shutil.rmtree(staging)
    staging.mkdir(parents=True)
    packs_out, files_out, total_bytes, total_models = [], [], 0, 0
    try:
        for license_id, directory, pack_name, category, expected_count in PACKS:
            row = licenses.get(license_id)
            if row is None:
                raise SystemExit("Pack missing from upstream licence table: " + license_id)
            upstream_name, license_name, source_url = row
            if license_name != "CC0-1.0" or upstream_name != pack_name:
                raise SystemExit("Licence/name mismatch for " + license_id + ": " + str(row))
            source_dir = source / "public" / "glb" / directory
            if not source_dir.is_dir():
                raise SystemExit("Missing source directory: " + str(source_dir))
            models = sorted(source_dir.rglob("*.glb"))
            if len(models) != expected_count:
                raise SystemExit(f"{license_id}: expected {expected_count}, found {len(models)}")
            pack_bytes = 0
            for model in models:
                data = model.read_bytes()
                if len(data) < 12 or data[:4] != b"glTF":
                    raise SystemExit("Invalid GLB header: " + str(model))
                relative = model.relative_to(source_dir)
                target = staging / directory / relative
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(model, target)
                size = len(data)
                pack_bytes += size
                total_bytes += size
                total_models += 1
                files_out.append({"path": (Path(directory) / relative).as_posix(),
                                  "bytes": size, "sha256": hashlib.sha256(data).hexdigest()})
            packs_out.append({"id": license_id, "directory": directory, "name": pack_name,
                              "category": category, "license": license_name,
                              "source_url": source_url, "models": len(models), "bytes": pack_bytes})

        if total_models != 1075 or total_models != sum(p[4] for p in PACKS):
            raise SystemExit("Unexpected total GLB count: " + str(total_models))
        shutil.copy2(license_path, staging / "UPSTREAM_LICENSES.md")
        manifest = {"source_repository": SOURCE_REPO, "source_commit": SOURCE_COMMIT,
                    "license": "CC0-1.0", "total_models": total_models,
                    "total_bytes": total_bytes, "packs": packs_out, "files": files_out}
        (staging / "MANIFEST.json").write_text(
            json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        lines = ["# Quaternius CC0 model library expansion", "",
                 "Source repository: " + SOURCE_REPO,
                 "Pinned source commit: " + SOURCE_COMMIT,
                 "Licence: CC0-1.0 for every included pack; see UPSTREAM_LICENSES.md.",
                 f"Imported models: {total_models:,} GLB files ({total_bytes / 1048576:.1f} MiB).",
                 "Archive only: source_assets/ is excluded from Godot imports and APK exports.",
                 "Do not bulk-copy these models into assets/models/. Select candidates and check scale, orientation, animation, triangles and textures before runtime use.",
                 "", "| Pack | Models | MiB | Category | Official source |",
                 "|---|---:|---:|---|---|"]
        for pack in packs_out:
            lines.append(f"| {pack['name']} | {pack['models']} | {pack['bytes'] / 1048576:.2f} | {pack['category']} | {pack['source_url']} |")
        lines += ["", "MANIFEST.json records every file's byte size and SHA-256.",
                  "Only CC0 model files and the upstream pack licence table are copied; no showcase code or shaders.", ""]
        (staging / "README.md").write_text("\n".join(lines), encoding="utf-8")
        destination.parent.mkdir(parents=True, exist_ok=True)
        staging.rename(destination)
    except Exception:
        if staging.exists():
            shutil.rmtree(staging)
        raise
    print(json.dumps({"status": "imported", "source_commit": SOURCE_COMMIT,
                      "packs": len(packs_out), "models": total_models,
                      "bytes": total_bytes, "mib": round(total_bytes / 1048576, 2),
                      "destination": str(destination)}, indent=2))

if __name__ == "__main__":
    main()
