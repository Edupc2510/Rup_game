# SOMBRA — industrial set-dressing kit, modeled procedurally in Blender (angular, chamfered).
# Run:  blender --background --python tools/blender/build_industrial_kit.py
# Writes one .glb per model to assets/models/industrial/. Material NAMES matter: Godot's
# SombraModelSkin (scripts/library/model_skin.gd) swaps "rust", "dark_metal", "concrete",
# "glow_red" and "glass" for the project's PBR materials. Edit freely in Blender afterwards.
import bpy, bmesh, math, os, random

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "industrial")
os.makedirs(OUT, exist_ok=True)
random.seed(7)

def mat(name, color, rough=0.8, metal=0.0, emit=None):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = 3.0
    return m

RUST = DARK = CONC = GLOW = GLASS = None

def reset():
    global RUST, DARK, CONC, GLOW, GLASS
    bpy.ops.wm.read_factory_settings(use_empty=True)
    RUST = mat("rust", (0.24, 0.12, 0.07), 0.85, 0.4)
    DARK = mat("dark_metal", (0.09, 0.09, 0.1), 0.55, 0.85)
    CONC = mat("concrete", (0.35, 0.34, 0.32), 0.95)
    GLOW = mat("glow_red", (0.6, 0.05, 0.03), 0.4, 0.0, (1.0, 0.1, 0.05))
    GLASS = mat("glass", (0.02, 0.025, 0.03), 0.15, 0.2)

def box(name, size, loc, material, bevel=0.03, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=[math.radians(a) for a in rot])
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if bevel > 0:
        m = o.modifiers.new("chamfer", "BEVEL")
        m.width = bevel
        m.segments = 1
        m.limit_method = "ANGLE"
    o.data.materials.append(material)
    return o

def cyl(name, r, depth, loc, material, rot=(0, 0, 0), sides=10):
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=r, depth=depth, location=loc, rotation=[math.radians(a) for a in rot])
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(material)
    return o

def wedge(name, base_w, height, depth, loc, material, lean=0.0):
    # Triangular prism blade (a spike seen from the front), leaning by `lean` meters.
    bm = bmesh.new()
    h = base_w * 0.5
    d = depth * 0.5
    pts = [(-h, -d, 0), (h, -d, 0), (lean, -d * 0.2, height), (-h, d, 0), (h, d, 0), (lean, d * 0.2, height)]
    v = [bm.verts.new(p) for p in pts]
    for f in [(0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)]:
        bm.faces.new([v[i] for i in f])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    o.location = loc
    o.data.materials.append(material)
    return o

def export(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_apply=True, use_selection=True)
    print("exported", name)

# ---------------------------------------------------------------- models (Y up in Godot = Z up here)
def lever_machine():
    reset()
    box("Housing", (0.9, 0.7, 0.8), (0, 0, 0.4), DARK, 0.04)
    box("TopPlate", (1.0, 0.8, 0.08), (0, 0, 0.84), RUST, 0.02)
    box("SidePanel", (0.04, 0.5, 0.5), (0.47, 0, 0.42), RUST, 0.01)
    for i, z in enumerate((0.2, 0.62)):
        for x in (-0.38, 0.38):
            cyl("Rivet_%d_%d" % (i, x * 10), 0.025, 0.03, (x, -0.36, z), RUST, (90, 0, 0), 6)
    cyl("GearHub", 0.18, 0.08, (-0.47, 0, 0.45), RUST, (0, 90, 0), 8)
    for k in range(8):
        a = k * math.pi / 4
        box("Tooth_%d" % k, (0.06, 0.08, 0.08), (-0.5, math.cos(a) * 0.22, 0.45 + math.sin(a) * 0.22), RUST, 0.0, (math.degrees(a), 0, 0))
    box("Slot", (0.5, 0.12, 0.05), (0, 0, 0.9), DARK, 0.01)
    export("lever_machine")

def spike_strip():
    reset()
    box("Rail", (2.0, 0.25, 0.12), (0, 0, 0.06), DARK, 0.02)
    x = -0.92
    i = 0
    while x < 0.95:
        w = random.uniform(0.12, 0.2)
        wedge("Blade_%d" % i, w, random.uniform(0.35, 0.65), 0.08, (x, 0, 0.1), RUST, random.uniform(-0.08, 0.08))
        x += w * 0.85
        i += 1
    # Barbed wire: an angular zigzag strand with barbs.
    pts = [(-1.0 + k * 0.2, 0.12, 0.42 + (0.08 if k % 2 else -0.04)) for k in range(11)]
    for k in range(10):
        a, b = pts[k], pts[k + 1]
        mid = ((a[0] + b[0]) / 2, a[1], (a[2] + b[2]) / 2)
        length = math.dist(a, b)
        ang = math.degrees(math.atan2(b[2] - a[2], b[0] - a[0]))
        box("Wire_%d" % k, (length, 0.02, 0.02), mid, DARK, 0.0, (0, -ang, 0))
        box("Barb_%d" % k, (0.02, 0.02, 0.12), b, DARK, 0.0, (0, 35, 0))
    export("spike_strip")

def machine_press():
    reset()
    box("Base", (2.2, 1.6, 0.4), (0, 0, 0.2), DARK, 0.04)
    box("Body", (1.8, 1.3, 1.8), (0, 0, 1.3), RUST, 0.05)
    box("Head", (2.3, 1.5, 0.7), (0, 0, 2.6), DARK, 0.05)
    box("Ram", (0.5, 0.5, 0.9), (0, -0.4, 1.9), DARK, 0.02)
    for x in (-0.95, 0.95):
        box("Column_%d" % (x * 10), (0.18, 0.18, 2.4), (x, -0.55, 1.4), DARK, 0.02)
    box("Panel", (0.6, 0.05, 0.45), (0.5, -0.67, 1.5), DARK, 0.01)
    cyl("Gauge", 0.11, 0.04, (0.5, -0.71, 1.62), GLASS, (90, 0, 0), 12)
    box("Lamp", (0.12, 0.08, 0.12), (0.72, -0.7, 1.35), GLOW, 0.0)
    cyl("Pipe_A", 0.08, 2.6, (-1.05, 0.4, 1.6), RUST, (0, 0, 0), 8)
    cyl("Pipe_B", 0.08, 1.4, (-0.4, 0.4, 3.0), RUST, (0, 90, 0), 8)
    export("machine_press")

def control_cabinet():
    reset()
    box("Cabinet", (1.2, 0.6, 2.0), (0, 0, 1.0), DARK, 0.03)
    for x in (-0.3, 0.3):
        box("Door_%d" % (x * 10), (0.56, 0.03, 1.8), (x, -0.31, 1.0), RUST, 0.01)
        for k in range(5):
            box("Vent_%d_%d" % (x * 10, k), (0.36, 0.02, 0.03), (x, -0.33, 1.6 + k * 0.06), DARK, 0.0)
    for k in range(3):
        box("Indicator_%d" % k, (0.06, 0.04, 0.06), (-0.4 + k * 0.12, -0.33, 1.85), GLOW if k == 0 else GLASS, 0.0)
    box("Conduit", (0.12, 0.12, 1.5), (0.4, 0.15, 2.7), DARK, 0.01)
    export("control_cabinet")

def pipe_rack():
    reset()
    for k, z in enumerate((0.0, 0.35, 0.7)):
        cyl("Pipe_%d" % k, 0.13 - k * 0.02, 4.0, (0, 0.2 + k * 0.05, z), RUST, (0, 90, 0), 8)
    for x in (-1.5, 0.0, 1.5):
        box("Bracket_%d" % (x * 10), (0.12, 0.45, 1.0), (x, 0.15, 0.35), DARK, 0.01)
    cyl("Valve", 0.16, 0.05, (0.75, -0.05, 0.35), DARK, (90, 0, 0), 6)
    box("Flange", (0.08, 0.32, 0.32), (-0.75, 0.25, 0.0), DARK, 0.0)
    export("pipe_rack")

def catwalk():
    reset()
    box("Deck", (4.0, 1.2, 0.08), (0, 0, 2.5), DARK, 0.0)
    for k in range(20):
        box("Grate_%d" % k, (0.03, 1.15, 0.1), (-1.9 + k * 0.2, 0, 2.5), RUST, 0.0)
    for y in (-0.6, 0.6):
        box("Rail_%d" % (y * 10), (4.0, 0.05, 0.05), (0, y, 3.5), RUST, 0.0)
        for k in range(5):
            box("Post_%d_%d" % (y * 10, k), (0.05, 0.05, 1.0), (-2.0 + k, y, 3.0), RUST, 0.0)
    for x in (-1.8, 1.8):
        box("Leg_%d" % (x * 10), (0.14, 0.14, 2.5), (x, 0, 1.25), DARK, 0.01)
        box("Brace_%d" % (x * 10), (0.06, 0.06, 1.6), (x * 0.8, 0, 1.6), DARK, 0.0, (0, 35 if x < 0 else -35, 0))
    export("catwalk")

def observation_window():
    # A deep window in a thick wall: concrete surround, dark recess, bars. The monster looks out.
    reset()
    box("SurroundTop", (2.4, 0.6, 0.35), (0, 0, 1.75), CONC, 0.03)
    box("SurroundBottom", (2.4, 0.6, 0.3), (0, 0, -0.15), CONC, 0.03)
    for x in (-1.1, 1.1):
        box("Jamb_%d" % (x * 10), (0.3, 0.6, 1.6), (x, 0, 0.8), CONC, 0.03)
    box("Recess", (1.9, 0.1, 1.6), (0, 0.28, 0.8), GLASS, 0.0)
    for k in range(4):
        box("Bar_%d" % k, (0.06, 0.06, 1.6), (-0.6 + k * 0.4, -0.1, 0.8), DARK, 0.0)
    box("CrossBar", (1.9, 0.06, 0.06), (0, -0.1, 1.0), DARK, 0.0)
    box("Sill", (2.6, 0.75, 0.08), (0, -0.05, 0.0), CONC, 0.02)
    export("observation_window")

def boiler_tank():
    reset()
    cyl("Tank", 0.9, 2.6, (0, 0, 1.6), RUST, (0, 0, 0), 12)
    for z in (0.6, 1.6, 2.6):
        cyl("Band_%d" % (z * 10), 0.95, 0.1, (0, 0, z), DARK, (0, 0, 0), 12)
    box("Hatch", (0.6, 0.12, 0.7), (0, -0.9, 1.4), DARK, 0.02)
    for x in (-0.6, 0.6):
        box("Foot_%d" % (x * 10), (0.25, 1.4, 0.3), (x, 0, 0.15), DARK, 0.02)
    cyl("Outlet", 0.15, 1.4, (0.6, 0, 3.2), RUST, (0, 0, 0), 8)
    box("Gauge", (0.18, 0.08, 0.18), (0.5, -0.82, 2.2), GLASS, 0.01)
    export("boiler_tank")

def girder_truss():
    reset()
    for z in (0.0, 0.8):
        box("Chord_%d" % (z * 10), (4.0, 0.15, 0.12), (0, 0, z), RUST, 0.01)
    for k in range(8):
        x = -1.75 + k * 0.5
        box("Web_%d" % k, (0.06, 0.1, 0.95), (x, 0, 0.4), RUST, 0.0, (0, 32 if k % 2 else -32, 0))
    export("girder_truss")

def lever_tower():
    # A free-standing steel tower that lifts a lever machine to 3 m, far from any wall: four
    # angle-iron legs, cross-braced on every face in three bays, a riveted deck and a ladder.
    reset()
    h = 3.0
    w = 0.52
    for sx in (-1, 1):
        for sy in (-1, 1):
            box("Leg_%d_%d" % (sx, sy), (0.1, 0.1, h), (sx * w, sy * w, h * 0.5), DARK, 0.01)
            box("Foot_%d_%d" % (sx, sy), (0.26, 0.26, 0.05), (sx * w, sy * w, 0.025), RUST, 0.01)
    bays = 3
    step = (h - 0.2) / bays
    for b in range(bays + 1):
        z = 0.12 + b * step
        for side in (-1, 1):
            box("RingX_%d_%d" % (b, side), (2 * w, 0.06, 0.07), (0, side * w, z), RUST, 0.005)
            box("RingY_%d_%d" % (b, side), (0.06, 2 * w, 0.07), (side * w, 0, z), RUST, 0.005)
    length = math.hypot(2 * w, step)
    ang = math.degrees(math.atan2(step, 2 * w))
    for b in range(bays):
        zm = 0.12 + (b + 0.5) * step
        for side in (-1, 1):
            for sgn in (-1, 1):
                box("BraceX_%d_%d_%d" % (b, side, sgn), (length, 0.035, 0.05), (0, side * w, zm), DARK, 0.0, (0, sgn * ang, 0))
                box("BraceY_%d_%d_%d" % (b, side, sgn), (0.035, length, 0.05), (side * w, 0, zm), DARK, 0.0, (sgn * ang, 0, 0))
    box("Deck", (1.25, 1.15, 0.1), (0, 0, h - 0.05), RUST, 0.02)
    box("DeckLip", (1.3, 0.06, 0.16), (0, -0.58, h - 0.04), DARK, 0.01)
    for x in (-0.55, 0.55):
        for y in (-0.5, 0.5):
            cyl("DeckRivet_%d_%d" % (x * 10, y * 10), 0.03, 0.03, (x, y, h + 0.01), RUST, (0, 0, 0), 6)
    for x in (-0.18, 0.18):
        box("LadderRail_%d" % (x * 10), (0.04, 0.04, h), (x, -w - 0.2, h * 0.5), RUST, 0.0)
    for k in range(9):
        box("Rung_%d" % k, (0.36, 0.03, 0.03), (0, -w - 0.2, 0.3 + k * 0.3), DARK, 0.0)
    export("lever_tower")

for build in (lever_machine, spike_strip, machine_press, control_cabinet, pipe_rack, catwalk, observation_window, boiler_tank, girder_truss, lever_tower):
    build()
