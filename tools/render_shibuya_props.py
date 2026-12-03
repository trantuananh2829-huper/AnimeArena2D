import bpy, bmesh, math, os

RAW_DIR = r"C:\Users\Admin\Documents\GodotGames\2d-anime-arena\tools\blender_renders"
os.makedirs(RAW_DIR, exist_ok=True)
BLEND_PATH = r"C:\Users\Admin\Documents\GodotGames\2d-anime-arena\tools\shibuya_props.blend"

scene = bpy.context.scene
# Remove default objects cleanly (never call read_factory_settings)
for obj in list(bpy.data.objects):
    bpy.data.objects.remove(obj, do_unlink=True)
for col in list(bpy.data.collections):
    bpy.data.collections.remove(col)

scene.render.engine = 'BLENDER_EEVEE'
scene.render.film_transparent = True
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGBA'
scene.view_settings.view_transform = 'Standard'
scene.render.filter_size = 0.01

world = bpy.data.worlds.new("ShibuyaNight")
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
if bg:
    bg.inputs[0].default_value = (0.09, 0.10, 0.20, 1.0)
    bg.inputs[1].default_value = 0.85

def make_mat(name, color, rough=0.65, metallic=0.0, emission=None, emit_strength=2.5):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial')
    if emission is not None:
        em = nt.nodes.new('ShaderNodeEmission')
        em.inputs[0].default_value = (*emission, 1.0)
        em.inputs[1].default_value = emit_strength
        nt.links.new(em.outputs[0], out.inputs[0])
    else:
        bsdf = nt.nodes.new('ShaderNodeBsdfPrincipled')
        bsdf.inputs['Base Color'].default_value = (*color, 1.0)
        bsdf.inputs['Roughness'].default_value = rough
        bsdf.inputs['Metallic'].default_value = metallic
        nt.links.new(bsdf.outputs[0], out.inputs[0])
    return mat

M_DARK_STEEL = make_mat("DarkSteel", (0.12, 0.13, 0.21), rough=0.45, metallic=0.5)
M_LIGHT_STEEL = make_mat("LightSteel", (0.58, 0.62, 0.72), rough=0.35, metallic=0.4)
M_WHITE_PAINT = make_mat("WhitePaint", (0.86, 0.88, 0.94), rough=0.5)
M_VENDING_BODY = make_mat("VendingBody", (0.19, 0.22, 0.34), rough=0.4)
M_VENDING_TRIM = make_mat("VendingTrim", (0.78, 0.82, 0.90), rough=0.35)
M_TAXI_BODY = make_mat("TaxiBody", (0.09, 0.10, 0.17), rough=0.25, metallic=0.4)
M_TAXI_STRIPE = make_mat("TaxiStripe", (0.95, 0.75, 0.12), rough=0.4)
M_GLASS_DARK = make_mat("GlassDark", (0.14, 0.22, 0.36), rough=0.1, metallic=0.3)
M_TIRE = make_mat("Tire", (0.04, 0.04, 0.06), rough=0.9)
M_CONE_RED = make_mat("ConeRed", (0.95, 0.22, 0.12), rough=0.45)
M_YELLOW = make_mat("HazardYellow", (0.98, 0.78, 0.08), rough=0.45)
M_BLACK = make_mat("HazardBlack", (0.06, 0.06, 0.09), rough=0.6)
M_CONCRETE = make_mat("Concrete", (0.28, 0.30, 0.38), rough=0.85)
M_BLDG_WALL = make_mat("BldgWall", (0.16, 0.17, 0.26), rough=0.75)
M_SUBWAY_GREEN = make_mat("SubwayGreen", (0.08, 0.48, 0.36), rough=0.4)

M_NEON_CYAN = make_mat("NeonCyan", (0.2, 0.9, 1.0), emission=(0.18, 0.88, 1.0), emit_strength=2.2)
M_NEON_PINK = make_mat("NeonPink", (1.0, 0.2, 0.65), emission=(1.0, 0.16, 0.58), emit_strength=2.2)
M_NEON_WARM = make_mat("NeonWarm", (1.0, 0.92, 0.72), emission=(1.0, 0.90, 0.68), emit_strength=2.0)
M_NEON_RED = make_mat("NeonRed", (1.0, 0.15, 0.15), emission=(1.0, 0.15, 0.12), emit_strength=2.4)
M_NEON_AMBER = make_mat("NeonAmber", (1.0, 0.68, 0.12), emission=(1.0, 0.68, 0.10), emit_strength=2.2)
M_NEON_GREEN = make_mat("NeonGreen", (0.18, 0.95, 0.60), emission=(0.15, 0.95, 0.58), emit_strength=2.0)
M_DRINK_PANEL = make_mat("DrinkPanel", (0.75, 0.95, 1.0), emission=(0.70, 0.94, 1.0), emit_strength=1.6)
M_DRINK_RED = make_mat("DrinkRed", (1.0, 0.2, 0.25), emission=(0.95, 0.22, 0.28), emit_strength=1.3)
M_DRINK_BLUE = make_mat("DrinkBlue", (0.2, 0.6, 1.0), emission=(0.20, 0.65, 1.0), emit_strength=1.3)
M_DRINK_YEL = make_mat("DrinkYel", (1.0, 0.82, 0.2), emission=(1.0, 0.82, 0.18), emit_strength=1.3)
M_LIMITLESS_CORE = make_mat("LimitlessCore", (0.7, 0.97, 1.0), emission=(0.75, 0.98, 1.0), emit_strength=3.5)
M_LIMITLESS_RING = make_mat("LimitlessRing", (0.15, 0.65, 1.0), emission=(0.12, 0.62, 1.0), emit_strength=2.6)

def setup_lights():
    l1 = bpy.data.lights.new("KeyMoon", type='SUN')
    l1.energy = 3.2
    l1.color = (0.82, 0.88, 1.0)
    o1 = bpy.data.objects.new("KeyMoon", l1)
    scene.collection.objects.link(o1)
    o1.rotation_euler = (math.radians(42), math.radians(-22), math.radians(28))

    l2 = bpy.data.lights.new("RimNeon", type='SUN')
    l2.energy = 1.4
    l2.color = (0.95, 0.45, 0.85)
    o2 = bpy.data.objects.new("RimNeon", l2)
    scene.collection.objects.link(o2)
    o2.rotation_euler = (math.radians(65), math.radians(25), math.radians(-145))

    l3 = bpy.data.lights.new("FillCyan", type='SUN')
    l3.energy = 0.9
    l3.color = (0.35, 0.82, 1.0)
    o3 = bpy.data.objects.new("FillCyan", l3)
    scene.collection.objects.link(o3)
    o3.rotation_euler = (math.radians(55), 0, math.radians(-65))

setup_lights()

cam_data = bpy.data.cameras.new("PixelCam")
cam_data.type = 'ORTHO'
cam_obj = bpy.data.objects.new("PixelCam", cam_data)
scene.collection.objects.link(cam_obj)
scene.camera = cam_obj

def set_camera(target_xyz, ortho_scale, tilt_deg=52.0, yaw_deg=0.0):
    tx, ty, tz = target_xyz
    tilt = math.radians(tilt_deg)
    yaw = math.radians(yaw_deg)
    dist = 15.0
    dx = math.sin(yaw) * math.sin(tilt) * dist
    dy = -math.cos(yaw) * math.sin(tilt) * dist
    dz = math.cos(tilt) * dist
    cam_obj.location = (tx + dx, ty + dy, tz + dz)
    cam_obj.rotation_euler = (tilt, 0.0, yaw)
    cam_data.ortho_scale = ortho_scale

def add_box(col, name, loc, size, mat, rot=(0,0,0)):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.rotation_euler = rot
    obj.data.materials.append(mat)
    col.objects.link(obj)
    return obj

def add_cyl(col, name, loc, radius, depth, mat, segs=12, rot=(0,0,0), r2=None):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segs,
        radius1=radius,
        radius2=radius if r2 is None else r2,
        depth=depth,
    )
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.rotation_euler = rot
    obj.data.materials.append(mat)
    col.objects.link(obj)
    return obj

def add_torus_ring(col, name, loc, major_r, minor_r, mat, segs=24, minor_segs=10, rot=(0,0,0)):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    rings = []
    for i in range(segs):
        theta = 2.0 * math.pi * i / segs
        ct, st = math.cos(theta), math.sin(theta)
        ring = []
        for j in range(minor_segs):
            phi = 2.0 * math.pi * j / minor_segs
            cp, sp = math.cos(phi), math.sin(phi)
            r = major_r + minor_r * cp
            v = bm.verts.new((r * ct, r * st, minor_r * sp))
            ring.append(v)
        rings.append(ring)
    for i in range(segs):
        r0 = rings[i]
        r1 = rings[(i + 1) % segs]
        for j in range(minor_segs):
            jn = (j + 1) % minor_segs
            bm.faces.new((r0[j], r1[j], r1[jn], r0[jn]))
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.rotation_euler = rot
    obj.data.materials.append(mat)
    col.objects.link(obj)
    return obj

def new_prop_collection(name):
    c = bpy.data.collections.new(name)
    scene.collection.children.link(c)
    return c

# 1. Vending Machine
c_vend = new_prop_collection("Prop_VendingMachine")
add_box(c_vend, "VendBody", (0, 0, 1.05), (1.15, 0.72, 2.1), M_VENDING_BODY)
add_box(c_vend, "VendTopTrim", (0, 0, 2.12), (1.20, 0.76, 0.08), M_VENDING_TRIM)
add_box(c_vend, "VendDisplay", (0, -0.365, 1.42), (0.94, 0.04, 0.92), M_DRINK_PANEL)
for r_idx, z_pos in enumerate([1.70, 1.44, 1.18]):
    for c_idx in range(5):
        x_pos = -0.34 + c_idx * 0.17
        dmat = [M_DRINK_RED, M_DRINK_BLUE, M_DRINK_YEL, M_NEON_CYAN, M_DRINK_RED][(c_idx + r_idx) % 5]
        add_box(c_vend, f"Can_{r_idx}_{c_idx}", (x_pos, -0.39, z_pos), (0.11, 0.04, 0.18), dmat)
add_box(c_vend, "VendSlot", (0, -0.37, 0.42), (0.86, 0.06, 0.34), M_BLACK)
add_box(c_vend, "VendCoinPanel", (0.36, -0.37, 0.84), (0.20, 0.04, 0.24), M_NEON_CYAN)
add_box(c_vend, "VendSignTop", (0, -0.37, 1.97), (0.96, 0.04, 0.14), M_NEON_PINK)

# 2. Shibuya Taxi
c_taxi = new_prop_collection("Prop_Taxi")
add_box(c_taxi, "TaxiChassis", (0, 0, 0.52), (3.15, 1.42, 0.62), M_TAXI_BODY)
add_box(c_taxi, "TaxiCabin", (-0.12, 0, 1.02), (1.62, 1.24, 0.50), M_TAXI_BODY)
add_box(c_taxi, "TaxiWindshieldF", (0.64, 0, 1.00), (0.28, 1.14, 0.40), M_GLASS_DARK, rot=(0, math.radians(-22), 0))
add_box(c_taxi, "TaxiWindshieldB", (-0.88, 0, 1.00), (0.24, 1.14, 0.38), M_GLASS_DARK, rot=(0, math.radians(22), 0))
add_box(c_taxi, "TaxiSideGlassL", (-0.12, -0.625, 1.01), (1.35, 0.04, 0.34), M_GLASS_DARK)
add_box(c_taxi, "TaxiSideGlassR", (-0.12, 0.625, 1.01), (1.35, 0.04, 0.34), M_GLASS_DARK)
add_box(c_taxi, "TaxiStripeF", (0, -0.715, 0.50), (3.06, 0.03, 0.10), M_TAXI_STRIPE)
add_box(c_taxi, "TaxiRoofLantern", (-0.05, 0, 1.35), (0.34, 0.24, 0.16), M_NEON_AMBER)
add_box(c_taxi, "HeadlightL", (1.58, -0.45, 0.54), (0.06, 0.26, 0.16), M_NEON_WARM)
add_box(c_taxi, "HeadlightR", (1.58, 0.45, 0.54), (0.06, 0.26, 0.16), M_NEON_WARM)
add_box(c_taxi, "TaillightL", (-1.58, -0.45, 0.54), (0.06, 0.26, 0.16), M_NEON_RED)
add_box(c_taxi, "TaillightR", (-1.58, 0.45, 0.54), (0.06, 0.26, 0.16), M_NEON_RED)
for wx in (-0.98, 0.98):
    for wy in (-0.68, 0.68):
        add_cyl(c_taxi, f"Wheel_{wx}_{wy}", (wx, wy, 0.26), 0.26, 0.22, M_TIRE, segs=12, rot=(math.radians(90), 0, 0))

# 3. Street Lamp + Vertical Neon Sign
c_lamp = new_prop_collection("Prop_StreetLamp")
add_cyl(c_lamp, "LampBase", (0, 0, 0.20), 0.22, 0.40, M_DARK_STEEL, segs=10)
add_cyl(c_lamp, "LampPole", (0, 0, 1.95), 0.09, 3.60, M_DARK_STEEL, segs=10)
add_box(c_lamp, "LampArm", (0.42, 0, 3.65), (0.90, 0.12, 0.10), M_DARK_STEEL)
add_box(c_lamp, "LampHead", (0.82, 0, 3.58), (0.42, 0.24, 0.14), M_LIGHT_STEEL)
add_box(c_lamp, "LampBulb", (0.82, 0, 3.50), (0.34, 0.18, 0.06), M_NEON_WARM)
add_box(c_lamp, "SignFrame", (-0.34, -0.02, 2.25), (0.42, 0.14, 1.35), M_DARK_STEEL)
add_box(c_lamp, "SignGlow", (-0.34, -0.09, 2.25), (0.32, 0.04, 1.20), M_NEON_PINK)
add_box(c_lamp, "SignBar1", (-0.34, -0.115, 2.58), (0.22, 0.03, 0.12), M_NEON_CYAN)
add_box(c_lamp, "SignBar2", (-0.34, -0.115, 2.25), (0.22, 0.03, 0.16), M_WHITE_PAINT)
add_box(c_lamp, "SignBar3", (-0.34, -0.115, 1.92), (0.22, 0.03, 0.14), M_NEON_CYAN)

# 4. Road Barricade
c_bar = new_prop_collection("Prop_Barricade")
add_box(c_bar, "BarLegL", (-0.82, 0, 0.46), (0.12, 0.56, 0.92), M_DARK_STEEL)
add_box(c_bar, "BarLegR", (0.82, 0, 0.46), (0.12, 0.56, 0.92), M_DARK_STEEL)
add_box(c_bar, "BarBoard", (0, -0.04, 0.66), (1.95, 0.12, 0.42), M_YELLOW)
for sx in (-0.65, -0.22, 0.22, 0.65):
    add_box(c_bar, f"BarStripe_{sx}", (sx, -0.105, 0.66), (0.18, 0.03, 0.42), M_BLACK, rot=(0, math.radians(22), 0))
add_cyl(c_bar, "BarLightL", (-0.82, 0, 1.00), 0.09, 0.16, M_NEON_AMBER, segs=10)
add_cyl(c_bar, "BarLightR", (0.82, 0, 1.00), 0.09, 0.16, M_NEON_AMBER, segs=10)

# 5. Traffic Cone
c_cone = new_prop_collection("Prop_TrafficCone")
add_box(c_cone, "ConeBase", (0, 0, 0.05), (0.58, 0.58, 0.10), M_CONE_RED)
add_cyl(c_cone, "ConeBody", (0, 0, 0.48), 0.24, 0.80, M_CONE_RED, segs=12, r2=0.05)
add_cyl(c_cone, "ConeStripe", (0, 0, 0.54), 0.165, 0.18, M_WHITE_PAINT, segs=12, r2=0.12)

# 6. Shibuya Subway Exit Canopy
c_sub = new_prop_collection("Prop_SubwayCanopy")
add_box(c_sub, "SubWallL", (-2.05, 0, 0.52), (0.28, 2.2, 1.04), M_CONCRETE)
add_box(c_sub, "SubWallR", (2.05, 0, 0.52), (0.28, 2.2, 1.04), M_CONCRETE)
add_box(c_sub, "SubWallB", (0, 1.02, 0.52), (4.38, 0.28, 1.04), M_CONCRETE)
add_box(c_sub, "SubPit", (0, 0.0, 0.04), (3.85, 1.9, 0.08), M_BLACK)
for i in range(4):
    add_box(c_sub, f"Step_{i}", (0, -0.55 + i * 0.36, 0.12 + i * 0.03), (3.6, 0.28, 0.08), M_DARK_STEEL)
for px in (-1.95, 1.95):
    for py in (-0.95, 0.95):
        add_cyl(c_sub, f"SubPost_{px}_{py}", (px, py, 1.35), 0.09, 2.4, M_LIGHT_STEEL, segs=8)
add_box(c_sub, "SubRoof", (0, 0, 2.55), (4.65, 2.55, 0.18), M_GLASS_DARK, rot=(math.radians(-6), 0, 0))
add_box(c_sub, "SubFascia", (0, -1.28, 2.42), (4.70, 0.18, 0.42), M_SUBWAY_GREEN)
add_box(c_sub, "SubSignGlow", (0, -1.38, 2.42), (3.40, 0.04, 0.24), M_NEON_GREEN)
add_box(c_sub, "SubSignBadge", (-1.85, -1.39, 2.42), (0.34, 0.05, 0.28), M_NEON_CYAN)
add_box(c_sub, "SubUnderGlow", (0, -0.2, 2.34), (3.6, 1.2, 0.05), M_NEON_WARM)

# 7. White Pedestrian Guardrail
c_rail = new_prop_collection("Prop_Guardrail")
for rx in (-0.95, 0.0, 0.95):
    add_cyl(c_rail, f"RailPost_{rx}", (rx, 0, 0.44), 0.06, 0.88, M_WHITE_PAINT, segs=8)
add_box(c_rail, "RailTop", (0, 0, 0.82), (2.10, 0.09, 0.09), M_WHITE_PAINT)
add_box(c_rail, "RailMid", (0, 0, 0.46), (2.10, 0.07, 0.07), M_LIGHT_STEEL)

# 8. Shibuya Neon Building Base
c_bldg = new_prop_collection("Prop_NeonBuilding")
add_box(c_bldg, "BldgCore", (0, 0, 1.6), (4.6, 2.6, 3.2), M_BLDG_WALL)
add_box(c_bldg, "BldgRoofRim", (0, 0, 3.24), (4.72, 2.72, 0.14), M_DARK_STEEL)
add_box(c_bldg, "BldgAC1", (-1.1, 0.2, 3.48), (0.9, 0.7, 0.42), M_LIGHT_STEEL)
add_box(c_bldg, "BldgAC2", (1.2, -0.1, 3.45), (0.7, 0.6, 0.36), M_CONCRETE)
add_box(c_bldg, "ShopWin1", (-1.25, -1.31, 0.85), (1.45, 0.05, 1.15), M_NEON_CYAN)
add_box(c_bldg, "ShopWin2", (1.15, -1.31, 0.85), (1.65, 0.05, 1.15), M_NEON_WARM)
add_box(c_bldg, "ShopAwning", (0, -1.48, 1.56), (4.4, 0.45, 0.16), M_DARK_STEEL, rot=(math.radians(15), 0, 0))
add_box(c_bldg, "BigNeon1", (-0.9, -1.32, 2.38), (2.1, 0.08, 0.62), M_NEON_PINK)
add_box(c_bldg, "BigNeon2", (1.45, -1.32, 2.38), (1.3, 0.08, 0.62), M_NEON_CYAN)
add_box(c_bldg, "BigNeonTrim", (0, -1.32, 1.85), (4.3, 0.06, 0.10), M_NEON_AMBER)

# 9. Limitless Dash Burst VFX (4 frames)
c_vfx = new_prop_collection("VFX_LimitlessDash")
vfx_ring1 = add_torus_ring(c_vfx, "VfxOuterRing", (0, 0, 0.2), 1.0, 0.10, M_LIMITLESS_RING, segs=24)
vfx_ring2 = add_torus_ring(c_vfx, "VfxInnerRing", (0, 0, 0.22), 0.55, 0.07, M_LIMITLESS_CORE, segs=20)
shards = []
for i in range(8):
    ang = i * math.pi / 4.0
    sh = add_box(c_vfx, f"Shard_{i}", (math.cos(ang)*0.8, math.sin(ang)*0.8, 0.25), (0.36, 0.08, 0.06), M_LIMITLESS_CORE, rot=(0, 0, ang))
    shards.append((sh, ang))

all_cols = [c_vend, c_taxi, c_lamp, c_bar, c_cone, c_sub, c_rail, c_bldg, c_vfx]

def show_only(target_col):
    for c in all_cols:
        hide = (c != target_col)
        for obj in c.objects:
            obj.hide_render = hide
            obj.hide_viewport = hide

render_jobs = [
    ("vending_machine.png", c_vend, (0, 0, 1.05), 2.55, 96, 128, 52.0),
    ("taxi_car.png", c_taxi, (0, 0, 0.58), 3.65, 192, 128, 52.0),
    ("street_lamp.png", c_lamp, (0.15, 0, 1.85), 3.95, 96, 192, 56.0),
    ("road_barricade.png", c_bar, (0, 0, 0.52), 2.35, 128, 80, 52.0),
    ("traffic_cone.png", c_cone, (0, 0, 0.42), 1.15, 48, 56, 52.0),
    ("subway_canopy.png", c_sub, (0, 0, 1.25), 5.35, 256, 176, 52.0),
    ("guardrail_h.png", c_rail, (0, 0, 0.44), 2.35, 128, 56, 52.0),
    ("neon_building.png", c_bldg, (0, 0, 1.65), 5.45, 288, 224, 54.0),
]

for fname, col, target, scale, rx, ry, tilt in render_jobs:
    show_only(col)
    set_camera(target, scale, tilt_deg=tilt, yaw_deg=0.0)
    scene.render.resolution_x = rx
    scene.render.resolution_y = ry
    scene.render.resolution_percentage = 100
    scene.render.filepath = os.path.join(RAW_DIR, fname)
    bpy.ops.render.render(write_still=True)

show_only(c_vfx)
set_camera((0, 0, 0.2), 3.4, tilt_deg=36.0, yaw_deg=0.0)
scene.render.resolution_x = 128
scene.render.resolution_y = 128
for f in range(4):
    t = (f + 1) / 4.0
    s_outer = 0.45 + t * 0.95
    s_inner = 0.30 + t * 0.70
    vfx_ring1.scale = (s_outer, s_outer, 1.0 - t * 0.5)
    vfx_ring2.scale = (s_inner, s_inner, 1.0 - t * 0.4)
    vfx_ring1.rotation_euler = (0, 0, f * 0.4)
    for sh, ang in shards:
        r = 0.35 + t * 1.15
        sh.location = (math.cos(ang + f*0.18)*r, math.sin(ang + f*0.18)*r, 0.25)
        sh.scale = (1.2 - t*0.5, 1.0 - t*0.3, 1.0)
        sh.rotation_euler = (0, 0, ang + f*0.18)
    scene.render.filepath = os.path.join(RAW_DIR, f"dash_burst_{f}.png")
    bpy.ops.render.render(write_still=True)

offsets = [
    (c_vend, (-4.5, 0, 0)),
    (c_taxi, (0.0, 0, 0)),
    (c_lamp, (3.2, 0, 0)),
    (c_bar, (-2.5, -3.0, 0)),
    (c_cone, (0.5, -3.0, 0)),
    (c_rail, (3.0, -3.0, 0)),
    (c_sub, (-2.8, 4.2, 0)),
    (c_bldg, (3.2, 4.5, 0)),
    (c_vfx, (-4.5, -3.0, 0)),
]
for col, (ox, oy, oz) in offsets:
    for obj in col.objects:
        obj.hide_render = False
        obj.hide_viewport = False
        obj.location = (obj.location.x + ox, obj.location.y + oy, obj.location.z + oz)

bpy.ops.wm.save_as_mainfile(filepath=BLEND_PATH)
print("RENDER COMPLETE!")
