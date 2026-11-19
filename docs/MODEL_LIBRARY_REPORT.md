# Model library review (Atlas)

Total 3832 models: main 874, pr8 (Quaternius expansion) 1075, pr9 (Kenney) 1883.
Broken: 92 Kenney models use KHR_draco_mesh_compression, which Godot 4.7 cannot import (flagged `draco` in library_manifest.json).
Heavy: the 3 VRM characters in assets/characters/vrm (10-15 MB each). Everything else is small.
Licences: Quaternius and Kenney packs CC0. source_assets/model_library/flora_cc_by (7 models) is CC-BY, needs attribution. Nothing from pr8/pr9 is merged into main; import only starred models with `git show <branch>:<path>`.
Gallery: tools/model_viewer/build_gallery.py + sheet_shot.tscn build contact sheets and a manifest (picks export format `greenland-model-picks-v1`).
