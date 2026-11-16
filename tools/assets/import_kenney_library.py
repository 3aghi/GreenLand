#!/usr/bin/env python3
"""Import the pinned Kenney CC0 GLB library into source_assets (never runtime assets)."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
from pathlib import Path


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", required=True, type=Path)
    parser.add_argument("--destination", required=True, type=Path)
    parser.add_argument("--expected", required=True, type=int)
    args = parser.parse_args()

    source = args.source.resolve()
    destination = args.destination.resolve()
    packs_root = source / "packs"
    license_path = source / "LICENSE"
    catalog_path = source / "catalog.json"
    if not packs_root.is_dir() or not license_path.is_file() or not catalog_path.is_file():
        raise SystemExit("Source checkout is missing packs/, LICENSE, or catalog.json")

    license_text = license_path.read_text(encoding="utf-8")
    if "Creative Commons Zero" not in license_text or "CC0 1.0" not in license_text:
        raise SystemExit("Source license did not positively identify CC0 1.0")

    catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
    models = sorted(packs_root.rglob("*.glb"))
    catalog_models = [
        model
        for pack in catalog.get("packs", [])
        for model in pack.get("models", [])
    ]
    if len(models) != args.expected or len(catalog_models) != args.expected:
        raise SystemExit(
            f"Expected {args.expected} GLBs/catalog entries; found "
            f"{len(models)} files and {len(catalog_models)} catalog entries"
        )

    catalog_paths = {model["file"] for model in catalog_models}
    disk_paths = {path.relative_to(source).as_posix() for path in models}
    if catalog_paths != disk_paths:
        missing = sorted(catalog_paths - disk_paths)[:5]
        extra = sorted(disk_paths - catalog_paths)[:5]
        raise SystemExit(f"Catalog/file mismatch; missing={missing}, extra={extra}")

    if destination.exists():
        shutil.rmtree(destination)
    destination.mkdir(parents=True)
    total_bytes = 0
    manifest_files = []
    for source_file in models:
        relative = source_file.relative_to(source)
        target_file = destination / relative
        target_file.parent.mkdir(parents=True, exist_ok=True)
        source_bytes = source_file.read_bytes()
        if len(source_bytes) < 20 or source_bytes[:4] != b"glTF":
            raise SystemExit(f"Invalid GLB header: {relative.as_posix()}")
        shutil.copy2(source_file, target_file)
        size = len(source_bytes)
        digest = hashlib.sha256(source_bytes).hexdigest()
        total_bytes += size
        manifest_files.append({
            "file": relative.as_posix(),
            "bytes": size,
            "sha256": digest,
            "source": f"https://github.com/Hidencod/tge-assets/blob/{os.environ.get('KENNEY_SOURCE_COMMIT', 'not-recorded')}/{relative.as_posix()}",
        })

    # The original catalog points to optional WebP preview files. Remove those
    # fields because this library intentionally stores only the self-contained GLBs.
    for pack in catalog["packs"]:
        for model in pack["models"]:
            model.pop("thumb", None)
    (destination / "catalog.json").write_text(
        json.dumps(catalog, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    (destination / "LICENSE.txt").write_text(license_text.rstrip() + "\n", encoding="utf-8")
    manifest = {
        "library": "Kenney CC0 3D model library",
        "creator": "Kenney",
        "license": "CC0-1.0",
        "source_repository": "https://github.com/Hidencod/tge-assets",
        "source_commit": os.environ.get("KENNEY_SOURCE_COMMIT", "not-recorded"),
        "model_count": len(manifest_files),
        "total_model_bytes": total_bytes,
        "files": manifest_files,
    }
    (destination / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + chr(10), encoding="utf-8"
    )

    pack_rows = []
    for pack in catalog["packs"]:
        pack_models = pack.get("models", [])
        pack_rows.append(
            f"| {pack.get('name', pack.get('id', 'Unknown'))} | {len(pack_models)} |"
        )
    source_commit = os.environ.get("KENNEY_SOURCE_COMMIT", "not-recorded")
    readme = [
        "# Kenney CC0 3D model library",
        "",
        f"- **Models:** {len(models):,} self-contained GLB files",
        f"- **Packs:** {len(catalog['packs'])}",
        f"- **Total model bytes:** {total_bytes:,} ({total_bytes / 1048576:.2f} MiB)",
        "- **Creator:** Kenney (kenney.nl)",
        "- **License:** CC0 1.0 Universal; see [LICENSE.txt](LICENSE.txt)",
        f"- **Source mirror commit:** `Hidencod/tge-assets@{source_commit}`",
        "- **Source:** https://github.com/Hidencod/tge-assets",
        "- **Original creator/site:** https://kenney.nl/assets",
        "",
        "## Contents",
        "",
        "| Pack | GLB models |",
        "|---|---:|",
        *pack_rows,
        "",
        "## Use in GreenLand",
        "",
        "This is a source library only. It is under `source_assets/`, which is excluded from Godot imports by `.gdignore`. Nothing here is automatically loaded into gameplay. Before promoting a model into `assets/models/`, check its visual style, orientation, scale, material setup, triangle count and mobile cost; then import it in Godot, verify it in a rendered scene, and record the game-id mapping in `docs/THIRD_PARTY.md`.",
        "",
        "The files are converted GLB copies with textures embedded by the source mirror. Optional WebP thumbnails were intentionally omitted to keep the repository compact. The source `catalog.json` is retained with thumbnail references removed.",
        "",
    ]
    (destination / "README.md").write_text("\n".join(readme), encoding="utf-8")

    print(
        f"KENNEY_CC0_IMPORT_OK models={len(models)} packs={len(catalog['packs'])} "
        f"bytes={total_bytes} source_commit={source_commit}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
