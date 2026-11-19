#!/usr/bin/env python3
"""Local server: python3 tools/model_viewer/serve.py  then open http://<ip>:8000/tools/model_viewer/"""
import http.server, os, subprocess, sys
root = subprocess.check_output(["git", "rev-parse", "--show-toplevel"], text=True).strip()
os.chdir(root)
subprocess.check_call([sys.executable, "tools/model_viewer/build_manifest.py", "--out", "tools/model_viewer/manifest.json"])
class H(http.server.SimpleHTTPRequestHandler):
    extensions_map = {**http.server.SimpleHTTPRequestHandler.extensions_map, ".glb": "model/gltf-binary", ".vrm": "model/gltf-binary"}
http.server.ThreadingHTTPServer(("0.0.0.0", 8000), H).serve_forever()
