# SOMBRA — wasteland kit: remains of the old railway that once crossed the underground world.
# They are the open world's way-finding: broken track the player follows into the fog.
# Run:  blender --background --python tools/blender/build_wasteland_kit.py
# Writes .glb files to assets/models/wasteland/. Material names for SombraModelSkin:
#   "rust" (rails, wheels), "dark_metal", "wood" (sleepers, planks), "stone" (ballast, rubble).
# Axes: Blender Z up = Godot Y up; the track runs along Blender Y (= Godot -Z).
import bpy, bmesh, math, os, random

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "wasteland")
os.makedirs(OUT, exist_ok=True)
M = {}

def mat(name, color, rough=0.85, metal=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return m

def reset(seed):
    random.seed(seed)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    M["rust"] = mat("rust", (0.24, 0.12, 0.07), 0.85, 0.4)
    M["dark"] = mat("dark_metal", (0.09, 0.09, 0.1), 0.55, 0.85)
    M["wood"] = mat("wood", (0.2, 0.14, 0.09), 0.9)
    M["stone"] = mat("stone", (0.3, 0.29, 0.27), 0.95)

def box(name, size, loc, material, rot=(0, 0, 0), bevel=0.01):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=[math.radians(a) for a in rot])
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0:
        b = o.modifiers.new("chamfer", "BEVEL")
        b.width = bevel
        b.segments = 1
    o.data.materials.append(material)
    return o

def cyl(name, r, depth, loc, material, rot=(0, 0, 0), sides=16):
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=r, depth=depth, location=loc, rotation=[math.radians(a) for a in rot])
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(material)
    return o

def rail(name, length, x, z=0.16, bend=0.0, y0=0.0):
    """A rail of `length` along Y, optionally bent upward at its far end by `bend` meters."""
    bm = bmesh.new()
    segs = 8
    prof = [(-0.035, 0.0), (0.035, 0.0), (0.035, 0.09), (0.05, 0.09), (0.05, 0.13), (-0.05, 0.13), (-0.05, 0.09), (-0.035, 0.09)]
    rings = []
    for i in range(segs + 1):
        t = i / segs
        y = y0 + t * length
        lift = bend * (t ** 2.2)
        rings.append([bm.verts.new((x + px, y, z + py + lift)) for (px, py) in prof])
    for i in range(segs):
        a, b = rings[i], rings[i + 1]
        for k in range(len(prof)):
            k2 = (k + 1) % len(prof)
            bm.faces.new((a[k], a[k2], b[k2], b[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    o.data.materials.append(M["rust"])
    return o

def ballast(name, length, width=2.4):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, length * 0.5, 0.02))
    o = bpy.context.active_object
    o.name = name
    o.scale = (width, length, 0.12)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=6, use_grid_fill=True)
    for v in bm.verts:
        if v.co.z > 0: v.co.z += random.uniform(-0.05, 0.06)
        v.co.x += random.uniform(-0.08, 0.08)
    bm.to_mesh(o.data)
    o.data.materials.append(M["stone"])
    return o

def sleepers(prefix, length, missing=(), jitter=6.0):
    n = int(length / 0.75)
    for i in range(n):
        if i in missing: continue
        rot = (random.uniform(-3, 3), 0, random.uniform(-jitter, jitter))
        box("%s_%02d" % (prefix, i), (2.1, 0.24, 0.12), (random.uniform(-0.08, 0.08), 0.37 + i * 0.75, 0.08), M["wood"], rot, 0.015)

def export(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_apply=True, use_selection=True)
    print("exported", name)

# ---------------------------------------------------------------- pieces
def track_straight():
    """6 m of track, half sunk in gravel: the readable piece."""
    reset(1)
    ballast("Ballast", 6.0)
    sleepers("Sleeper", 6.0, missing=(3,))
    rail("RailL", 6.0, -0.72)
    rail("RailR", 6.0, 0.72)
    export("rail_track")

def track_broken():
    """A torn end: one rail bent up and away, the other snapped short, sleepers scattered."""
    reset(2)
    ballast("Ballast", 4.0)
    sleepers("Sleeper", 3.2, missing=(1,))
    rail("RailL", 4.6, -0.72, bend=0.9)
    rail("RailR", 2.4, 0.72)
    for i in range(3):
        box("Loose_%d" % i, (2.1, 0.24, 0.12), (random.uniform(-1.6, 1.6), 4.4 + i * 0.6, 0.08), M["wood"], (0, random.uniform(-8, 8), random.uniform(20, 70)))
    export("rail_broken")

def sleepers_scatter():
    """Only sleepers left, the rails gone: the faintest trace of the line."""
    reset(3)
    for i in range(7):
        y = i * 0.8 + random.uniform(-0.1, 0.1)
        if i in (2, 5): continue
        box("Sleeper_%d" % i, (2.1, 0.24, 0.12), (random.uniform(-0.2, 0.2), y, 0.04), M["wood"], (0, 0, random.uniform(-14, 14)))
    rail("RailStub", 1.4, 0.72, y0=0.2)
    export("rail_sleepers")

def wagon_wreck():
    """A derailed ore wagon on its side: chassis, broken plank walls, two wheelsets."""
    reset(4)
    root = []
    root.append(box("Chassis", (2.2, 5.2, 0.35), (0, 0, 0.0), M["dark"]))
    for side in (-1, 1):
        root.append(box("Beam_%d" % side, (0.18, 5.4, 0.3), (side * 1.0, 0, -0.25), M["rust"]))
    # Plank walls (the open side faces up after the tip-over).
    for k in range(5):
        if k == 2: continue
        root.append(box("PlankL_%d" % k, (0.12, 5.0, 0.32), (-1.05, 0, 0.3 + k * 0.36), M["wood"], (0, random.uniform(-3, 3), 0)))
    for k in range(3):
        root.append(box("PlankR_%d" % k, (0.12, 5.0 - k * 1.2, 0.32), (1.05, -k * 0.5, 0.3 + k * 0.36), M["wood"]))
    root.append(box("End_F", (2.2, 0.14, 1.9), (0, -2.6, 0.8), M["rust"]))
    for k, y in enumerate((-1.6, 1.6)):
        root.append(cyl("Axle_%d" % k, 0.07, 2.3, (0, y, -0.55), M["rust"], (0, 90, 0)))
        for side in (-1, 1):
            root.append(cyl("Wheel_%d_%d" % (k, side), 0.42, 0.12, (side * 0.95, y, -0.55), M["rust"], (0, 90, 0), 18))
    # Tip it over on its side and sink it a little.
    for o in root:
        o.select_set(True)
    bpy.context.view_layer.objects.active = root[0]
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.transform.rotate(value=math.radians(78), orient_axis="Y", center_override=(0, 0, 0))
    bpy.ops.transform.translate(value=(0, 0, 1.0))
    export("wagon_wreck")

def buffer_stop():
    """The end of the line: a rusted buffer stop, half buried, at a crater's lip."""
    reset(5)
    ballast("Ballast", 2.4)
    rail("RailL", 2.4, -0.72)
    rail("RailR", 2.4, 0.72)
    for side in (-1, 1):
        box("Post_%d" % side, (0.22, 0.22, 1.3), (side * 0.72, 2.2, 0.65), M["rust"], (-14, 0, 0))
        cyl("Buffer_%d" % side, 0.18, 0.4, (side * 0.72, 1.95, 1.0), M["dark"], (90, 0, 0))
    box("Beam", (2.2, 0.32, 0.4), (0, 2.25, 1.05), M["wood"])
    export("buffer_stop")

for build in (track_straight, track_broken, sleepers_scatter, wagon_wreck, buffer_stop):
    build()
