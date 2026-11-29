# SOMBRA — cave kit: the monumental Star Gate and rock formations for the discovery cave.
# Run:  blender --background --python tools/blender/build_cave_kit.py
# Writes .glb files to assets/models/cave/. Material NAMES matter (SombraModelSkin):
#   "stone" (rock), "concrete", "rust", "dark_metal", "glow_star" (warm star light),
#   "glow_star_dim" (the missing fragments' empty sockets). Edit freely in Blender afterwards.
# Axes: Blender Z up = Godot Y up; Blender -Y = Godot +Z (the face that looks at the camera).
import bpy, bmesh, math, os, random

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "cave")
os.makedirs(OUT, exist_ok=True)

def mat(name, color, rough=0.85, metal=0.0, emit=None, strength=3.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = strength
    return m

M = {}

def reset(seed=3):
    random.seed(seed)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    M["stone"] = mat("stone", (0.3, 0.29, 0.27), 0.95)
    M["concrete"] = mat("concrete", (0.35, 0.34, 0.32), 0.95)
    M["rust"] = mat("rust", (0.24, 0.12, 0.07), 0.85, 0.4)
    M["dark"] = mat("dark_metal", (0.09, 0.09, 0.1), 0.55, 0.85)
    M["star"] = mat("glow_star", (1.0, 0.78, 0.42), 0.4, 0.0, (1.0, 0.72, 0.35), 4.0)
    M["dim"] = mat("glow_star_dim", (0.12, 0.09, 0.06), 0.6, 0.3, (0.35, 0.16, 0.05), 0.6)

def finish(o, material, bevel=0.0):
    o.data.materials.append(material)
    if bevel > 0:
        m = o.modifiers.new("chamfer", "BEVEL")
        m.width = bevel
        m.segments = 1
        m.limit_method = "ANGLE"
    return o

def box(name, size, loc, material, bevel=0.04, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=[math.radians(a) for a in rot])
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(o, material, bevel)

def cyl(name, r, depth, loc, material, rot=(0, 0, 0), sides=24, bevel=0.0):
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=r, depth=depth, location=loc, rotation=[math.radians(a) for a in rot])
    o = bpy.context.active_object
    o.name = name
    return finish(o, material, bevel)

def prism(name, outline, depth, y, material, bevel=0.0):
    """Extrudes a polygon drawn in the X/Z plane (the face) by `depth` toward -Y from y."""
    bm = bmesh.new()
    verts = [bm.verts.new((x, y, z)) for (x, z) in outline]
    face = bm.faces.new(verts)
    res = bmesh.ops.extrude_face_region(bm, geom=[face])
    for v in res["geom"]:
        if isinstance(v, bmesh.types.BMVert): v.co.y -= depth
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    return finish(o, material, bevel)

def export(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_apply=True, use_selection=True)
    print("exported", name)

# ---------------------------------------------------------------- the Star Gate
def star_gate():
    """A monument carved into the rock: stepped plinth, two great pillars, a ribbed arch of
    voussoirs and two iron leaves sealed by a five-pointed star. Three rays burn; two are dark
    sockets (the fragments the player must bring back). About 12 m wide and 13 m tall."""
    reset(11)
    S, C, R, D = M["stone"], M["concrete"], M["rust"], M["dark"]
    # Plinth: three worn steps.
    for i, (w, d) in enumerate([(14.0, 4.2), (12.2, 3.4), (10.6, 2.6)]):
        box("Step_%d" % i, (w, d, 0.32), (0, -d * 0.5 + 0.9, 0.16 + i * 0.32), C, 0.06)
    base = 0.96
    # Great pillars with plinths and capitals.
    for side in (-1, 1):
        x = side * 5.6
        box("PillarFoot_%d" % side, (2.3, 2.0, 1.0), (x, 0.2, base + 0.5), S, 0.08)
        box("Pillar_%d" % side, (1.8, 1.6, 7.6), (x, 0.2, base + 1.0 + 3.8), S, 0.05)
        for k in range(5):   # flutes: dark grooves down the front
            box("Flute_%d_%d" % (side, k), (0.12, 0.1, 6.8), (x - 0.64 + k * 0.32, -0.62, base + 4.8), D, 0.0)
        box("Capital_%d" % side, (2.4, 2.0, 0.7), (x, 0.2, base + 9.0), S, 0.08)
        box("CapitalBand_%d" % side, (2.5, 2.1, 0.18), (x, 0.2, base + 8.6), R, 0.02)
    # The arch: voussoirs on a half circle springing from the capitals.
    spring = base + 9.35
    radius = 5.6
    n = 15
    for i in range(n):
        a = math.pi * (i + 0.5) / n
        cx, cz = math.cos(a) * radius, spring + math.sin(a) * radius
        o = box("Voussoir_%02d" % i, (1.0, 1.9, 1.7), (cx, 0.2, cz), S if i != n // 2 else C, 0.06)
        o.rotation_euler = (0, -(a - math.pi * 0.5), 0)
        # A rusted rib between stones.
        if i < n - 1:
            b = math.pi * (i + 1) / n
            rib = box("Rib_%02d" % i, (0.12, 2.0, 1.9), (math.cos(b) * radius, 0.15, spring + math.sin(b) * radius), R, 0.0)
            rib.rotation_euler = (0, -(b - math.pi * 0.5), 0)
    # Tympanum: a dark rock disc filling the arch, behind the leaves.
    cyl("Tympanum", radius - 0.55, 0.6, (0, 0.75, spring), S, rot=(90, 0, 0), sides=48)
    # Iron leaves (sealed): two slabs with riveted bands and a seam.
    leaf_h = spring + 2.0 - base
    for side in (-1, 1):
        x = side * 2.25
        box("Leaf_%d" % side, (4.4, 0.5, leaf_h), (x, 0.35, base + leaf_h * 0.5), D, 0.03)
        for k in range(6):
            z = base + 0.8 + k * (leaf_h - 1.4) / 5.0
            box("Band_%d_%d" % (side, k), (4.3, 0.12, 0.22), (x, 0.05, z), R, 0.02)
            for r in range(7):
                cyl("Rivet_%d_%d_%d" % (side, k, r), 0.07, 0.12, (x - 1.9 + r * 0.63, -0.02, z), R, rot=(90, 0, 0), sides=8)
    box("Seam", (0.1, 0.2, leaf_h), (0, 0.06, base + leaf_h * 0.5), M["dim"], 0.0)
    # The star: five rays around a burning core, raised on a round boss.
    sz = base + 5.6
    cyl("StarBoss", 2.9, 0.5, (0, -0.1, sz), C, rot=(90, 0, 0), sides=48, bevel=0.05)
    cyl("StarRing", 3.05, 0.2, (0, -0.32, sz), R, rot=(90, 0, 0), sides=48)
    outer, inner = 2.55, 0.95
    lit = {0, 2, 3}          # rays 1 and 4 are the empty sockets
    for k in range(5):
        a = math.pi * 0.5 + k * 2 * math.pi / 5
        left = a + math.pi / 5
        right = a - math.pi / 5
        outline = [(0.0, sz),
                   (math.cos(right) * inner, sz + math.sin(right) * inner),
                   (math.cos(a) * outer, sz + math.sin(a) * outer),
                   (math.cos(left) * inner, sz + math.sin(left) * inner)]
        if k in lit:
            prism("StarRay_%d" % k, outline, 0.3, -0.38, M["star"], 0.02)
        else:
            prism("StarSocket_%d" % k, outline, 0.08, -0.38, M["dim"], 0.0)
    cyl("StarCore", 0.55, 0.42, (0, -0.55, sz), M["star"], rot=(90, 0, 0), sides=24)
    # Old machinery bolted to the monument: two half gears behind the pillars and pipes.
    for side in (-1, 1):
        g = cyl("Gear_%d" % side, 2.2, 0.4, (side * 7.4, 0.9, base + 6.5), R, rot=(90, 0, 0), sides=32)
        for t in range(12):
            a = t * math.pi / 6
            box("Tooth_%d_%d" % (side, t), (0.45, 0.4, 0.5), (side * 7.4 + math.cos(a) * 2.35, 0.9, base + 6.5 + math.sin(a) * 2.35), R, 0.02).rotation_euler = (0, -a, 0)
        cyl("Pipe_%d" % side, 0.22, 9.0, (side * 6.9, -0.3, base + 4.5), R, sides=12)
    export("star_gate")

# ---------------------------------------------------------------- rocks
def rock(name, size, loc=(0, 0, 0), seed=1, rough=0.35, sub=3):
    random.seed(seed)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=1.0, location=loc)
    o = bpy.context.active_object
    o.name = name
    tex = bpy.data.textures.new(name + "_noise", "VORONOI")
    tex.noise_scale = 0.55 + random.random() * 0.3
    d = o.modifiers.new("shape", "DISPLACE")
    d.texture = tex
    d.strength = rough
    d.texture_coords = "LOCAL"
    o.scale = size
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier="shape")
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    # Flatten the bottom and lift the rock so its base sits on its origin (the floor).
    floor = -size[2] * 0.55
    for v in o.data.vertices:
        if v.co.z < floor: v.co.z = floor
        v.co.z -= floor
    o.location.z = 0.0
    o.data.materials.append(M["stone"])
    return o

def rock_wall():
    """A broad, faceted slab of cave rock (about 8 x 3 x 10 m) to dress side walls."""
    reset(21)
    o = rock("RockWall", (4.2, 1.6, 5.4), (0, 0, 5.0), seed=21, rough=0.55, sub=4)
    export("cave_rock_wall")

def stalagmite():
    reset(31)
    bpy.ops.mesh.primitive_cone_add(vertices=9, radius1=0.9, radius2=0.08, depth=4.2, location=(0, 0, 2.1))
    o = bpy.context.active_object
    o.name = "Stalagmite"
    tex = bpy.data.textures.new("st_noise", "VORONOI")
    tex.noise_scale = 0.4
    d = o.modifiers.new("shape", "DISPLACE")
    d.texture = tex
    d.strength = 0.25
    s = o.modifiers.new("sub", "SUBSURF")
    s.levels = 1
    bpy.ops.object.modifier_apply(modifier="sub")
    bpy.ops.object.modifier_apply(modifier="shape")
    o.data.materials.append(M["stone"])
    export("cave_stalagmite")

def boulders():
    reset(41)
    rock("BoulderA", (1.5, 1.2, 1.0), (0, 0, 0.75), seed=41, rough=0.4)
    rock("BoulderB", (0.9, 0.8, 0.7), (1.8, 0.6, 0.5), seed=42, rough=0.35)
    rock("BoulderC", (0.6, 0.6, 0.45), (-1.4, -0.5, 0.3), seed=43, rough=0.3)
    export("cave_boulders")

for build in (star_gate, rock_wall, stalagmite, boulders):
    build()
