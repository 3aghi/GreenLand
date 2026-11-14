#!/usr/bin/env python3
"""Static checks for GDScript files when Godot itself is not available.

Catches the mistakes AI authors make most often: Godot 3 syntax, mixed indentation, unbalanced
brackets, duplicate class_name, missing preload targets, missing/invalid headers, DONE files that
still contain TODO(AI). Exit code 1 when any error is found.

Usage: python tools/lint_gd.py [--quiet]
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCAN_DIRS = ["src", "tests"]
AUTOLOADS = {"Game", "EventBus"}
# Godot built-in class names that must not be reused as class_name.
RESERVED = {
    "Logger", "Time", "Input", "Image", "Camera3D", "Environment", "Timer", "Tween", "Mesh", "Node",
    "Resource", "Object", "Control", "Window", "Viewport", "Skeleton3D", "Navigation", "Curve",
    "Gradient", "Material", "Shader", "Sky", "Light3D", "Area3D", "Label", "Button", "Panel",
    "Container", "AudioStreamPlayer", "Animation", "Theme", "Font", "Texture", "Sprite2D",
    "Marker3D", "Path3D", "Transform3D", "Vector3", "Color", "Rect2", "Plane", "Basis", "Quaternion",
    "Callable", "Signal", "Dictionary", "Array", "String", "Engine", "OS", "Performance",
    "WorkerThreadPool", "Thread", "Mutex", "Semaphore", "Crypto", "HTTPRequest", "UDPServer",
    "PacketPeerUDP", "ENetConnection", "ENetMultiplayerPeer", "WebSocketPeer", "TextServer",
}

GODOT3_PATTERNS = [
    (r"^\s*onready\s+var", "Godot 3 'onready var' -> use '@onready var'"),
    (r"^\s*export\s*(\(|var)", "Godot 3 'export' -> use '@export'"),
    (r"^\s*tool\s*$", "Godot 3 'tool' -> use '@tool'"),
    (r"\byield\s*\(", "Godot 3 'yield(' -> use 'await'"),
    (r"\.connect\(\s*\"", "Godot 3 connect(\"signal\", obj, \"method\") -> use signal.connect(callable)"),
    (r"\bsetget\b", "Godot 3 'setget' -> use property setters (set/get blocks)"),
    (r"\bPool(String|Int|Real|Byte|Vector2|Vector3|Color)Array\b", "Godot 3 Pool*Array -> Packed*Array"),
    (r"\b(KinematicBody|Spatial|RigidBody|StaticBody)\b(?!2D|3D)", "Godot 3 node name -> use the *3D class (CharacterBody3D, Node3D...)"),
    (r"\brand_range\s*\(", "Godot 3 rand_range -> randf_range / randi_range"),
    (r"\bOS\.get_ticks_msec\s*\(", "Godot 3 OS.get_ticks_msec -> Time.get_ticks_msec"),
    (r"\.instance\s*\(\s*\)", "Godot 3 .instance() -> .instantiate()"),
    (r"\bfuncref\s*\(", "Godot 3 funcref -> Callable"),
    (r"\.empty\s*\(\s*\)", "Godot 3 .empty() -> .is_empty()"),
    (r"\b(remote|puppet|master|remotesync|mastersync|puppetsync)\s+func\b", "Godot 3 networking keyword -> use @rpc"),
    (r"\bFile\.new\s*\(|\bDirectory\.new\s*\(", "Godot 3 File/Directory -> FileAccess/DirAccess"),
    (r"\bdeg2rad\b|\brad2deg\b", "Godot 3 deg2rad/rad2deg -> deg_to_rad/rad_to_deg"),
    (r"\bstr2var\b|\bvar2str\b", "Godot 3 str2var/var2str -> str_to_var/var_to_str"),
    (r"\bget_tree\(\)\.change_scene\s*\(", "Godot 3 change_scene -> change_scene_to_file"),
    (r"\bOS\.window_size\b|\bOS\.window_fullscreen\b", "Godot 3 OS.window_* -> DisplayServer / get_window()"),
    (r"\brange_lerp\b", "Godot 3 range_lerp -> remap"),
    (r"^\s*var\s+\w+\s*:=\s*(?!.*\sas\s)[A-Za-z_][\w\.]*\.get\(", "Variant inference: 'var x := dict.get(...)' fails in Godot 4 -> write 'var x: Type = ...'"),
    (r"^\s*var\s+\w+\s*:=\s*[A-Z][A-Z_0-9]*\[", "Variant inference: 'var x := CONST_ARRAY[i]' fails in Godot 4 -> write 'var x: Type = ...'"),
]

HEADER_STATUS = re.compile(r"^#\s*STATUS:\s*(EMPTY|PARTIAL|DONE)\s*$")
errors = []
warnings = []


def err(path, line, msg):
    errors.append(f"{path.relative_to(ROOT)}:{line}: {msg}")


def warn(path, line, msg):
    warnings.append(f"{path.relative_to(ROOT)}:{line}: {msg}")


def strip_strings_and_comments(text):
    """Returns text with string contents and comments blanked (keeps line structure)."""
    out = []
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c == "#":
            while i < n and text[i] != "\n":
                out.append(" ")
                i += 1
            continue
        if text.startswith('"""', i) or text.startswith("'''", i):
            q = text[i:i + 3]
            out.append("   ")
            i += 3
            while i < n and not text.startswith(q, i):
                out.append("\n" if text[i] == "\n" else " ")
                i += 1
            out.append("   ")
            i += 3
            continue
        if c in "\"'":
            q = c
            out.append(" ")
            i += 1
            while i < n and text[i] != q and text[i] != "\n":
                if text[i] == "\\":
                    out.append("  ")
                    i += 2
                    continue
                out.append(" ")
                i += 1
            out.append(" ")
            i += 1
            continue
        out.append(c)
        i += 1
    return "".join(out)


def check_brackets(path, clean):
    stack = []
    pairs = {")": "(", "]": "[", "}": "{"}
    line = 1
    for ch in clean:
        if ch == "\n":
            line += 1
        elif ch in "([{":
            stack.append((ch, line))
        elif ch in ")]}":
            if not stack or stack[-1][0] != pairs[ch]:
                err(path, line, f"unbalanced '{ch}'")
                return
            stack.pop()
    if stack:
        err(path, stack[-1][1], f"unclosed '{stack[-1][0]}'")


def main():
    quiet = "--quiet" in sys.argv
    files = []
    for d in SCAN_DIRS:
        files += sorted((ROOT / d).rglob("*.gd"))
    class_names = {}
    for path in files:
        text = path.read_text(encoding="utf-8")
        lines = text.split("\n")
        in_src = path.relative_to(ROOT).parts[0] == "src"
        # header
        if in_src:
            status = None
            for ln in lines[:40]:
                m = HEADER_STATUS.match(ln)
                if m:
                    status = m.group(1)
                    break
            if status is None:
                err(path, 1, "missing header line '# STATUS: EMPTY|PARTIAL|DONE'")
            if status == "DONE" and "TODO(AI)" in text:
                err(path, 1, "STATUS is DONE but file still contains TODO(AI)")
            if status == "EMPTY" and len([l for l in lines if l.strip() and not l.strip().startswith("#")]) > 6:
                warn(path, 1, "STATUS is EMPTY but file has real code; use PARTIAL or DONE")
        # indentation
        for i, ln in enumerate(lines, 1):
            lead = re.match(r"^[ \t]*", ln).group(0)
            if " " in lead and ln.strip() and not ln.strip().startswith("#"):
                err(path, i, "indent with spaces; GDScript files here use TABS (run tools/fix_indent.py --write)")
                break
            if "\t" in lead and " " in lead:
                err(path, i, "mixed tabs and spaces in indentation")
                break
        # godot 3 patterns on comment/string-stripped text
        clean = strip_strings_and_comments(text)
        clean_lines = clean.split("\n")
        for pat, msg in GODOT3_PATTERNS:
            rx = re.compile(pat)
            for i, ln in enumerate(clean_lines, 1):
                if rx.search(ln):
                    err(path, i, msg)
                    break
        check_brackets(path, clean)
        # extends / class_name
        has_extends = any(re.match(r"^extends\s+\S+", l) for l in lines)
        if not has_extends:
            err(path, 1, "missing 'extends'")
        for i, ln in enumerate(lines, 1):
            m = re.match(r"^class_name\s+(\w+)", ln)
            if m:
                name = m.group(1)
                if name in class_names:
                    err(path, i, f"duplicate class_name {name} (also in {class_names[name]})")
                class_names[name] = str(path.relative_to(ROOT))
                if name in AUTOLOADS:
                    err(path, i, f"class_name {name} hides autoload singleton")
                if name in RESERVED:
                    err(path, i, f"class_name {name} collides with a built-in Godot class")
        # preload / load paths
        for i, ln in enumerate(lines, 1):
            for m in re.finditer(r"(?:preload|load)\(\s*\"(res://[^\"]+)\"", ln):
                target = ROOT / m.group(1)[len("res://"):]
                if not target.exists():
                    err(path, i, f"referenced resource does not exist: {m.group(1)}")
        # Persian/Arabic literals in code (should be localization keys)
        for i, ln in enumerate(clean_lines, 1):
            pass
        for i, ln in enumerate(lines, 1):
            if in_src and not ln.strip().startswith("#") and re.search(r"[؀-ۿ]", ln):
                warn(path, i, "Persian text in code; use a localization key (data/localization/fa.json)")
                break
    for w in warnings:
        if not quiet:
            print("WARN ", w)
    for e in errors:
        print("ERROR", e)
    print(f"lint_gd: {len(files)} files, {len(errors)} errors, {len(warnings)} warnings")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
