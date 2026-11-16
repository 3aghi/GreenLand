#!/usr/bin/env python3
"""Import a pinned, CC0-licensed subset of Kenney GLB models into the source library."""
from __future__ import annotations

import hashlib
import io
import json
import shutil
import urllib.request
import zipfile
from collections import Counter
from pathlib import Path

SOURCE_REPO = "Hidencod/tge-assets"
SOURCE_COMMIT = "3ddcc695adbba9fb918cf31b7c139b3f95b76910"
ARCHIVE_URL = f"https://codeload.github.com/{SOURCE_REPO}/zip/{SOURCE_COMMIT}"
TARGET = Path("source_assets/model_library/kenney_cc0_2026")

PACKS = {
    "cube-pets": [
        "animal-beaver.glb", "animal-bee.glb", "animal-bunny.glb", "animal-cat.glb",
        "animal-caterpillar.glb", "animal-chick.glb", "animal-cow.glb", "animal-crab.glb",
        "animal-deer.glb", "animal-dog.glb", "animal-elephant.glb", "animal-fish.glb",
        "animal-fox.glb", "animal-giraffe.glb", "animal-hog.glb", "animal-koala.glb",
        "animal-lion.glb", "animal-monkey.glb", "animal-panda.glb", "animal-parrot.glb",
        "animal-penguin.glb", "animal-pig.glb", "animal-polar.glb", "animal-tiger.glb",
    ],
    "nature-kit": [
        "cactus-short.glb", "cactus-tall.glb", "campfire-logs.glb", "campfire-stones.glb",
        "cliff-cave-rock.glb", "cliff-rock.glb", "flower-purplea.glb", "flower-reda.glb",
        "flower-yellowa.glb", "grass-large.glb", "grass-leafs.glb", "grass.glb",
        "ground-riverstraight.glb", "hanging-moss.glb", "log-large.glb", "log-stack.glb",
        "mushroom-red.glb", "mushroom-redgroup.glb", "mushroom-tan.glb", "path-stone.glb",
        "plant-bush.glb", "plant-bushdetailed.glb", "plant-bushlarge.glb", "plant-flatshort.glb",
        "plant-flattall.glb", "rock-largea.glb", "rock-larged.glb", "rock-smalla.glb",
        "rock-smallb.glb", "rock-talla.glb", "rock-tallb.glb", "stone-largea.glb",
        "stone-smalla.glb", "stump-old.glb", "stump-round.glb", "tent-smallclosed.glb",
        "tent-smallopen.glb", "tree-blocks.glb", "tree-cone.glb", "tree-default.glb",
        "tree-detailed.glb", "tree-fat.glb", "tree-oak.glb", "tree-palm.glb",
        "tree-palmdetailedtall.glb", "tree-pinerounda.glb", "tree-pinesmalla.glb",
        "tree-pinetalla.glb", "tree-pinetallb.glb", "tree-plateau.glb", "tree-simple.glb",
        "tree-small.glb", "tree-tall.glb", "tree-thin.glb",
    ],
    "graveyard-kit": [
        "character-ghost.glb", "character-keeper.glb", "character-skeleton.glb",
        "character-vampire.glb", "character-zombie.glb", "coffin.glb", "crypt-a.glb",
        "crypt-b.glb", "crypt-door.glb", "crypt-large.glb", "fence-damaged.glb",
        "fence-gate.glb", "fire-basket.glb", "grave.glb", "gravestone-broken.glb",
        "gravestone-cross.glb", "gravestone-decorative.glb", "gravestone-round.glb",
        "lantern-glass.glb", "pine-crooked.glb", "pumpkin-carved.glb", "rocks.glb",
    ],
    "castle-kit": [
        "bridge-draw.glb", "bridge-straight.glb", "door.glb", "flag-banner-long.glb",
        "flag-pennant.glb", "gate.glb", "metal-gate.glb", "siege-ballista.glb",
        "siege-catapult.glb", "siege-trebuchet.glb", "stairs-stone.glb", "tower-base.glb",
        "tower-hexagon-base.glb", "tower-square-base.glb", "tower-square-mid.glb",
        "tower-square-roof.glb", "tree-large.glb", "wall-corner.glb", "wall-doorway.glb",
        "wall-pillar.glb", "wall.glb",
    ],
    "pirate-kit": [
        "barrel.glb", "boat-row-large.glb", "boat-row-small.glb", "cannon-mobile.glb",
        "cannon.glb", "chest.glb", "crate.glb", "palm-detailed-straight.glb",
        "ship-ghost.glb", "ship-large.glb", "ship-pirate-large.glb",
        "ship-pirate-small.glb", "ship-wreck.glb", "structure-platform-dock.glb",
        "tool-paddle.glb",
    ],
    "mini-characters": [
        "character-female-a.glb", "character-female-b.glb", "character-female-c.glb",
        "character-female-d.glb", "character-female-e.glb", "character-female-f.glb",
        "character-male-a.glb", "character-male-b.glb", "character-male-c.glb",
        "character-male-d.glb", "character-male-e.glb", "character-male-f.glb",
    ],
    "food-kit": [
        "apple.glb", "banana.glb", "carrot.glb", "corn.glb", "fish.glb", "mushroom.glb",
        "orange.glb", "pear.glb", "pumpkin.glb", "strawberry.glb", "tomato.glb",
        "watermelon.glb",
    ],
}


def main() -> None:
    expected_count = sum(map(len, PACKS.values()))
    request = urllib.request.Request(
        ARCHIVE_URL, headers={"User-Agent": "GreenLand-CC0-Asset-Importer/1.0"}
    )
    with urllib.request.urlopen(request, timeout=120) as response:
        archive_bytes = response.read()

    with zipfile.ZipFile(io.BytesIO(archive_bytes)) as archive:
        bad_member = archive.testzip()
        if bad_member:
            raise RuntimeError(f"Corrupt source archive member: {bad_member}")
        names = archive.namelist()

        def root_file(filename: str) -> bytes:
            matches = [name for name in names if name.endswith("/" + filename)
                       and name.count("/") == 1]
            if len(matches) != 1:
                raise RuntimeError(f"Expected one root {filename}, found {len(matches)}")
            return archive.read(matches[0])

        license_text = root_file("LICENSE")
        readme_text = root_file("README.md")
        if b"CC0 1.0 Universal" not in license_text or b"Kenney" not in license_text:
            raise RuntimeError("Pinned source LICENSE does not confirm Kenney CC0 1.0")

        if TARGET.exists():
            shutil.rmtree(TARGET)
        TARGET.mkdir(parents=True)

        manifest_files = []
        pack_counts = Counter()
        total_bytes = 0
        for pack, filenames in PACKS.items():
            for filename in filenames:
                relative = f"packs/{pack}/{filename}"
                matches = [name for name in names if name.endswith("/" + relative)]
                if len(matches) != 1:
                    raise RuntimeError(f"Expected one source file for {relative}, found {len(matches)}")
                data = archive.read(matches[0])
                if len(data) < 20 or data[:4] != b"glTF":
                    raise RuntimeError(f"Invalid GLB header: {relative}")
                destination = TARGET / pack / filename
                destination.parent.mkdir(parents=True, exist_ok=True)
                destination.write_bytes(data)
                digest = hashlib.sha256(data).hexdigest()
                manifest_files.append({
                    "pack": pack,
                    "file": f"{pack}/{filename}",
                    "source": f"{SOURCE_REPO}/blob/{SOURCE_COMMIT}/{relative}",
                    "bytes": len(data),
                    "sha256": digest,
                })
                pack_counts[pack] += 1
                total_bytes += len(data)

        if len(manifest_files) != expected_count:
            raise RuntimeError(f"Expected {expected_count} models, wrote {len(manifest_files)}")

        (TARGET / "LICENSE.txt").write_bytes(license_text)
        (TARGET / "UPSTREAM_README.md").write_bytes(readme_text)
        manifest = {
            "library": "Kenney CC0 curated GLB library",
            "license": "CC0-1.0",
            "creator": "Kenney",
            "source_repository": f"https://github.com/{SOURCE_REPO}",
            "source_commit": SOURCE_COMMIT,
            "source_archive": ARCHIVE_URL,
            "model_count": len(manifest_files),
            "total_model_bytes": total_bytes,
            "pack_counts": dict(sorted(pack_counts.items())),
            "files": manifest_files,
        }
        (TARGET / "manifest.json").write_text(
            json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
        )

        readme = [
            "# Kenney CC0 model library",
            "",
            f"- Models: **{len(manifest_files)} self-contained GLB files**",
            f"- Packs: {len(PACKS)}",
            f"- Total GLB bytes: {total_bytes:,}",
            "- Creator: Kenney",
            "- License: CC0 1.0 Universal (see LICENSE.txt)",
            f"- Pinned source: {SOURCE_REPO} at {SOURCE_COMMIT}",
            "",
            "This is a curated, library-only subset. It is intentionally outside assets/models/ and is not loaded by the game.",
            "Before runtime use, Lyra should review scale, forward direction, animation clips, materials, triangle count and mobile memory cost.",
            "Each file's exact source path, byte size and SHA-256 are recorded in manifest.json.",
            "",
            "## Packs",
            "",
        ]
        for pack, count in sorted(pack_counts.items()):
            readme.append(f"- {pack}: {count} models")
        (TARGET / "README.md").write_text("\n".join(readme) + "\n", encoding="utf-8")

    print(f"KENNEY_CC0_IMPORT_OK models={expected_count} bytes={total_bytes} packs={len(PACKS)}")
    for pack, count in sorted(pack_counts.items()):
        print(f"PACK {pack} {count}")


if __name__ == "__main__":
    main()
