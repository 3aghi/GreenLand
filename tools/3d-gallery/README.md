# GreenLand 3D Gallery

A mobile-friendly browser viewer for the repository's 3D asset library.

## Open it

GitHub HTML preview:
https://htmlpreview.github.io/?https://github.com/3aghi/GreenLand/blob/quill/3d-gallery-viewer-20261119/tools/3d-gallery/index.html

If the preview host is unavailable, serve this folder over HTTP (not `file://`) or publish it with GitHub Pages.

## Features

- An embedded catalog generated from verified repository paths (currently 871 GLB/GLTF models); the catalog does not call the GitHub Tree API or fetch a separate JSON manifest at runtime.
- Touch/mouse orbit, pinch/wheel zoom, pan, recenter, fullscreen and wireframe.
- Plays embedded GLTF animations when present.
- Search and category filters.
- Local GLB/GLTF file picker and drag-and-drop.
- Displays model file size, mesh count and animation count.

## Requirements / limitations

- Modern browser with WebGL and internet access.
- Three.js modules load from jsDelivr. Repository models load from raw.githubusercontent.com when selected.
- The viewer lists GLB/GLTF only. VRM and FBX need additional format-specific handling.
- A GLTF that references external textures/buffers may fail if those files are not hosted alongside it. Prefer single-file GLB for local uploads.
- This is a viewer, not an importer or editor; it does not modify game assets.
