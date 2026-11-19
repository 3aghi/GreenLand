# GreenLand 3D Gallery

A mobile-friendly, browser-based viewer for the repository's 3D asset library.

## Open it

After the branch is published, open:

- GitHub HTML preview: https://htmlpreview.github.io/?https://github.com/3aghi/GreenLand/blob/quill/3d-gallery-viewer-20261119/tools/3d-gallery/index.html

If the preview host is unavailable, serve this folder over HTTP (not `file://`) or enable GitHub Pages for the repository and publish this folder.

## Features

- Discovers `.glb` and `.gltf` files in `assets/models/`, `assets/characters/`, and `source_assets/model_library/` from the GitHub tree API.
- Touch/mouse orbit, pinch/wheel zoom, pan, recenter, fullscreen and wireframe.
- Plays embedded GLTF animations when present.
- Search and category filters.
- Local `.glb` file picker / drag and drop for files on a phone or computer.
- Displays model file size, mesh count and animation count.

## Requirements / limitations

- Modern browser with WebGL and internet access.
- Three.js modules are loaded from jsDelivr; model discovery uses the GitHub API and assets load from raw.githubusercontent.com.
- The viewer intentionally lists GLB/GLTF only. VRM and FBX need additional format-specific handling.
- A GLTF that references external textures/buffers may fail if the referenced files are not hosted alongside it. Prefer single-file GLB for local uploads.
- This is a viewer, not an importer or editor; it does not modify game assets.
