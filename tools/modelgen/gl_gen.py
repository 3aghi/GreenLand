"""GreenLand model generator helpers (Blender/bpy, run with a bpy-capable python, see tools/modelgen/README.md).
Everything is one mesh per model, one material, vertex colours (COLOR_0) -> a single draw call on phones.
Blender axes: Z up, character faces -Y (becomes +Z in glTF/Godot)."""
import bpy, bmesh, math
from mathutils import Vector, Matrix

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def rgba(h):
    """'#rrggbb' -> linear-ish rgba tuple (sRGB values kept as-is so the look matches the swatch in Godot)."""
    h = h.lstrip('#'); r, g, b = (int(h[i:i+2], 16) / 255.0 for i in (0, 2, 4))
    # Godot reads glTF vertex colours as-is (already display-referred): keep the swatch values, no linear conversion.
    return (r, g, b, 1.0)

class Builder:
    """Collects geometry pieces (each with a colour and an optional fixed bone) into a single bmesh."""
    def __init__(self):
        self.bm = bmesh.new()
        self.col = self.bm.loops.layers.color.new("Col")
        self.fixed = {}      # vert index -> bone name (rigid parts: eyes, hair ...)
        self.tags = {}       # vert index -> tag (used by weighting: 'arm_l' ...)

    def _paint(self, faces, color):
        c = rgba(color) if isinstance(color, str) else color
        for f in faces:
            for l in f.loops: l[self.col] = c

    def loft(self, rings, color, cap0=True, cap1=True, fixed=None, n=12, tag=None):
        """rings: list of (center Vector, u Vector, v Vector); each ring is the ellipse c + cos*u + sin*v."""
        bm = self.bm
        grid = []
        for (c, u, v) in rings:
            ring = [bm.verts.new(c + u * math.cos(2 * math.pi * i / n) + v * math.sin(2 * math.pi * i / n)) for i in range(n)]
            grid.append(ring)
        faces = []
        for a, b in zip(grid, grid[1:]):
            for i in range(n):
                j = (i + 1) % n
                faces.append(bm.faces.new((a[i], a[j], b[j], b[i])))
        if cap0:
            cv = bm.verts.new(rings[0][0]); faces += [bm.faces.new((cv, grid[0][(i + 1) % n], grid[0][i])) for i in range(n)]; grid[0].append(cv)
        if cap1:
            cv = bm.verts.new(rings[-1][0]); faces += [bm.faces.new((cv, grid[-1][i], grid[-1][(i + 1) % n])) for i in range(n)]; grid[-1].append(cv)
        self._paint(faces, color)
        verts = [v for r in grid for v in r]
        for v in verts:
            if fixed: self.fixed[v] = fixed
            if tag: self.tags[v] = tag
        return verts

    def tube(self, p0, p1, radii, color, up=Vector((0, 0, 1)), n=12, squash=1.0, **kw):
        """Tapered tube from p0 to p1; radii = list of radius samples along it (round caps via small end rings)."""
        d = (p1 - p0); L = d.length; ax = d.normalized()
        u = ax.cross(up if abs(ax.dot(up)) < 0.95 else Vector((1, 0, 0))).normalized()
        v = ax.cross(u).normalized()
        rings = []
        k = len(radii)
        for i, r in enumerate(radii):
            t = i / (k - 1)
            rings.append((p0 + ax * (L * t), u * r, v * r * squash))
        return self.loft(rings, color, n=n, **kw)

    def ellipsoid(self, c, rx, ry, rz, color, n=12, rings=7, **kw):
        rr = []
        for i in range(rings + 1):
            a = math.pi * i / rings
            z = -math.cos(a) * rz; s = math.sin(a)
            rr.append((c + Vector((0, 0, z)), Vector((rx * s, 0, 0)), Vector((0, ry * s, 0))))
        return self.loft(rr, color, cap0=False, cap1=False, n=n, **kw)

    def add_body_mesh(self, me, color_fn):
        """Append an existing mesh (e.g. the skin-modifier body); color_fn(co: Vector) -> colour for each corner."""
        bm = self.bm
        start = len(bm.verts)
        bm.from_mesh(me)
        bm.verts.ensure_lookup_table()
        for v in bm.verts[start:]:
            c = color_fn(v.co.copy()); c = rgba(c) if isinstance(c, str) else c
            for l in v.link_loops: l[self.col] = c
        return start

    def finish(self, name):
        self.bm.verts.index_update()
        self.fixed = {v.index: n for v, n in self.fixed.items()}      # BMVert -> final vertex index
        self.tags = {v.index: n for v, n in self.tags.items()}
        self.bm.normal_update()
        me = bpy.data.meshes.new(name); self.bm.to_mesh(me); self.bm.free()
        for p in me.polygons: p.use_smooth = True
        ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
        m = bpy.data.materials.new(name + "_mat"); m.use_nodes = True
        nt = m.node_tree; bsdf = nt.nodes["Principled BSDF"]
        bsdf.inputs["Roughness"].default_value = 0.85
        vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
        nt.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
        me.materials.append(m)
        me.color_attributes.active_color = me.color_attributes["Col"]
        me.color_attributes.render_color_index = 0
        return ob

def make_armature(bones, name="Armature"):
    """bones: list of (name, parent|None, head Vector, tail Vector)."""
    arm = bpy.data.armatures.new(name); ob = bpy.data.objects.new(name, arm)
    bpy.context.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT')
    eb = {}
    for n, par, h, t in bones:
        b = arm.edit_bones.new(n); b.head = h; b.tail = t; eb[n] = b
        if par: b.parent = eb[par]
    bpy.ops.object.mode_set(mode='OBJECT')
    return ob

def skin_by_distance(mesh_ob, arm_ob, builder, bones, sigma=0.05, top=3):
    """Smooth weights: each vertex follows its nearest bone segments (1/d^4), rigid parts follow one bone."""
    segs = {}
    for n, par, h, t in bones: segs[n] = (h, t)
    def dist(p, h, t):
        d = t - h; L2 = d.length_squared
        s = 0.0 if L2 == 0 else max(0.0, min(1.0, (p - h).dot(d) / L2))
        return (p - (h + d * s)).length
    for n in segs: mesh_ob.vertex_groups.new(name=n)
    me = mesh_ob.data
    for i, v in enumerate(me.vertices):
        if i in builder.fixed:
            mesh_ob.vertex_groups[builder.fixed[i]].add([i], 1.0, 'REPLACE'); continue
        allowed = segs.keys()
        tag = builder.tags.get(i)
        if tag: allowed = [b for b in segs if b in tag_bones(tag)]
        ds = sorted(((dist(v.co, *segs[b]), b) for b in allowed))[:top]
        ws = [1.0 / (d + 0.012) ** 4 for d, b in ds]; tot = sum(ws)
        for (d, b), w in zip(ds, ws): mesh_ob.vertex_groups[b].add([i], w / tot, 'REPLACE')
    mesh_ob.parent = arm_ob
    mod = mesh_ob.modifiers.new("Armature", 'ARMATURE'); mod.object = arm_ob

def tag_bones(tag):
    return TAGS.get(tag, [])
TAGS = {}

def export_glb(path, objects):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objects: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_skins=True,
        export_animations=False, export_apply=False, export_vertex_color='ACTIVE', export_active_vertex_color_when_no_material=True)

def preview(path, yaw_deg=0, size=640, target=(0, 0, 0.9), dist=4.2, lens=50, elev=0.35):
    sc = bpy.context.scene
    for o in list(bpy.data.objects):
        if o.type in ('CAMERA', 'LIGHT'): bpy.data.objects.remove(o)
    bpy.ops.object.light_add(type='SUN'); s = bpy.context.object; s.data.energy = 3.5; s.rotation_euler = (0.8, 0.1, math.radians(35 + yaw_deg))
    bpy.ops.object.light_add(type='SUN'); f = bpy.context.object; f.data.energy = 1.0; f.rotation_euler = (1.2, 0, math.radians(215 + yaw_deg))
    a = math.radians(yaw_deg)
    cam_loc = Vector(target) + Vector((math.sin(a) * dist, -math.cos(a) * dist, elev))
    bpy.ops.object.camera_add(location=cam_loc); cam = bpy.context.object; cam.data.lens = lens
    cam.rotation_euler = (Vector(target) - cam_loc).to_track_quat('-Z', 'Y').to_euler(); sc.camera = cam
    w = bpy.data.worlds.new("w"); w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.78, 0.86, 0.95, 1); sc.world = w
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 16; sc.cycles.device = 'CPU'
    sc.render.resolution_x = size; sc.render.resolution_y = size; sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
