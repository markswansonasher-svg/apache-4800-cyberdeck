"""Builds a detailed model of the cyberdeck in Blender and renders it.

Run by build.ps1 (needs Blender):
    blender -b -P blender_scene.py -- <folder with group STLs> <output folder> <params json>

The printed parts come from OpenSCAD (exact). The devices are modelled here from
their published sizes, with their real ports, vents and labels, so the renders
show what the finished deck will look like. Writes:
    renders/deck_open.png     3/4 view, lid open, cables in
    renders/deck_top.png      straight down: the layout
    renders/deck_ports.png    close-up of the front row and its ports
    renders/deck_closed.png   closed for travel
    cyberdeck.blend           open it in Blender to look around
Also prints a fit check with the lid closed.
"""
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

args = sys.argv[sys.argv.index("--") + 1:]
src, out, params_path = args[0], args[1], args[2]
P = json.load(open(params_path, encoding="utf-8"))
S = 0.001                      # everything is modelled in mm, Blender works in metres
RENDERS = os.path.join(out, "renders")
os.makedirs(RENDERS, exist_ok=True)
FAST = os.environ.get("DECK_RENDER_FAST") == "1"

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
coll = scene.collection

BASE, LID, CABLES, OUTSIDE = [], [], [], []      # object groups


def mm(v):
    return Vector(v) * S


# ---------------------------------------------------------------- materials
def mat(name, rgb, rough=0.5, metal=0.0, emit=None, strength=4.0, bump=0.0, coat=0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if coat:
        b.inputs["Coat Weight"].default_value = coat
    if emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = strength
    if bump:
        tex = nt.nodes.new("ShaderNodeTexNoise")
        tex.inputs["Scale"].default_value = 900.0
        bn = nt.nodes.new("ShaderNodeBump")
        bn.inputs["Strength"].default_value = bump
        bn.inputs["Distance"].default_value = 0.0004
        nt.links.new(tex.outputs["Fac"], bn.inputs["Height"])
        nt.links.new(bn.outputs["Normal"], b.inputs["Normal"])
    return m


M = {
    "case": mat("Apache case", (0.010, 0.010, 0.011), 0.7, bump=0.35),
    "case_dark": mat("Apache trim", (0.008, 0.008, 0.009), 0.5),
    "steel": mat("Latch steel", (0.55, 0.56, 0.58), 0.3, 1.0),
    "pla": mat("PLA dark grey", (0.035, 0.036, 0.04), 0.45, bump=0.15),
    "pla_blue": mat("PLA blue", (0.03, 0.30, 0.62), 0.4, bump=0.15),
    "pla_purple": mat("PLA purple", (0.20, 0.10, 0.36), 0.45, bump=0.15),
    "alu": mat("UM870 aluminium", (0.62, 0.63, 0.65), 0.38, 1.0, bump=0.05),
    "alu_dark": mat("UM870 seam", (0.06, 0.06, 0.065), 0.4, 0.6),
    "port": mat("Port black", (0.006, 0.006, 0.007), 0.6),
    "port_metal": mat("Port metal", (0.7, 0.7, 0.72), 0.25, 1.0),
    "usb_blue": mat("USB3 blue", (0.02, 0.15, 0.7), 0.4),
    "gs_blue": mat("GS105 blue", (0.035, 0.07, 0.24), 0.35, 0.55),
    "white_print": mat("White print", (0.9, 0.9, 0.9), 0.4),
    "led_green": mat("LED green", (0.1, 1, 0.2), 0.3, emit=(0.15, 1, 0.25), strength=6),
    "led_amber": mat("LED amber", (1, 0.6, 0.1), 0.3, emit=(1, 0.55, 0.05), strength=5),
    "led_blue": mat("LED blue", (0.2, 0.5, 1), 0.3, emit=(0.15, 0.45, 1), strength=8),
    "pi_case": mat("CanaKit black", (0.012, 0.012, 0.013), 0.18, coat=0.6),
    "fan_black": mat("Fan black", (0.01, 0.01, 0.011), 0.55),
    "fan_hub": mat("Fan sticker", (0.65, 0.65, 0.62), 0.5),
    "brick": mat("Brick black", (0.01, 0.01, 0.011), 0.7, bump=0.2),
    "label": mat("Label grey", (0.5, 0.5, 0.5), 0.6),
    "strip": mat("Strip white", (0.82, 0.82, 0.8), 0.45),
    "strip_face": mat("Outlet grey", (0.6, 0.6, 0.58), 0.5),
    "switch_red": mat("Rocker", (0.8, 0.08, 0.05), 0.35, emit=(0.9, 0.08, 0.04), strength=1.5),
    "mon_back": mat("Monitor back", (0.03, 0.03, 0.033), 0.5),
    "bezel": mat("Bezel", (0.006, 0.006, 0.007), 0.3),
    "screen": mat("Screen", (0.004, 0.006, 0.012), 0.25, emit=(0.015, 0.03, 0.07), strength=1.2),
    "ui_panel": mat("UI panel", (0.02, 0.03, 0.05), 0.3, emit=(0.05, 0.08, 0.15), strength=1.4),
    "ui_accent": mat("UI accent", (0.1, 0.7, 0.9), 0.2, emit=(0.12, 0.75, 0.95), strength=6.0),
    "ui_text": mat("UI text", (0.9, 0.92, 0.95), 0.2, emit=(0.85, 0.88, 0.95), strength=6.0),
    "ui_green": mat("UI green", (0.2, 0.9, 0.4), 0.2, emit=(0.25, 0.95, 0.45), strength=6.0),
    "cable_black": mat("Cable black", (0.01, 0.01, 0.011), 0.45),
    "cable_blue": mat("Cat6 blue", (0.03, 0.2, 0.75), 0.4),
    "cable_white": mat("Cable white", (0.8, 0.8, 0.78), 0.45),
    "foam": mat("Foam", (0.02, 0.02, 0.02), 0.95),
    "ssd": mat("SSD", (0.12, 0.12, 0.13), 0.4, 0.6),
    "desk": mat("Desk", (0.33, 0.21, 0.12), 0.55),
}
# wood grain on the desk
_dn = M["desk"].node_tree
_w = _dn.nodes.new("ShaderNodeTexWave")
_w.inputs["Scale"].default_value = 3.0
_w.inputs["Distortion"].default_value = 6.0
_ramp = _dn.nodes.new("ShaderNodeValToRGB")
_ramp.color_ramp.elements[0].color = (0.22, 0.13, 0.07, 1)
_ramp.color_ramp.elements[1].color = (0.42, 0.28, 0.16, 1)
_dn.links.new(_w.outputs["Fac"], _ramp.inputs["Fac"])
_dn.links.new(_ramp.outputs["Color"], next(n for n in _dn.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"])


# ---------------------------------------------------------------- shape helpers
def link(o, group):
    coll.objects.link(o)
    group.append(o)
    return o


def finish(o, material, bevel=0.0, segs=3, smooth=True):
    o.data.materials.append(material)
    if bevel > 0:
        b = o.modifiers.new("bevel", "BEVEL")
        b.width = bevel * S
        b.segments = segs
        b.limit_method = "ANGLE"
        b.harden_normals = False
    if smooth and hasattr(o.data, "polygons"):
        for p in o.data.polygons:
            p.use_smooth = True
        es = o.modifiers.new("edges", "EDGE_SPLIT")
        es.split_angle = math.radians(35)
    return o


def rrect_pts(w, d, r, n=8):
    r = max(0.01, min(r, w / 2 - 0.01, d / 2 - 0.01))
    pts = []
    for cx, cy, a0 in ((w - r, r, -90), (w - r, d - r, 0), (r, d - r, 90), (r, r, 180)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def prism(name, w, d, h, loc, material, r=0.5, bevel=0.0, group=BASE, rot=None):
    """Rounded-rectangle block, w x d x h mm, min corner at loc (before rotation about loc)."""
    bm = bmesh.new()
    vs = [bm.verts.new((x * S, y * S, 0)) for x, y in rrect_pts(w, d, r)]
    f = bm.faces.new(vs)
    ext = bmesh.ops.extrude_face_region(bm, geom=[f])
    bmesh.ops.translate(bm, vec=(0, 0, h * S), verts=[e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    o.location = mm(loc)
    if rot:
        o.rotation_euler = [math.radians(a) for a in rot]
    link(o, group)
    return finish(o, material, bevel)


def cyl(name, r, h, loc, material, axis="Z", group=BASE, verts=32, bevel=0.0):
    """Cylinder radius r, length h, base centre at loc, along axis (+X/+Y/+Z, or -Y)."""
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r * S, depth=h * S)
    o = bpy.context.object
    coll.objects.unlink(o) if o.name in coll.objects else None
    for c in list(o.users_collection):
        c.objects.unlink(o)
    o.name = name
    d = {"X": (0, 90, 0), "-X": (0, -90, 0), "Y": (-90, 0, 0), "-Y": (90, 0, 0), "Z": (0, 0, 0)}[axis]
    o.rotation_euler = [math.radians(a) for a in d]
    off = {"X": (h / 2, 0, 0), "-X": (-h / 2, 0, 0), "Y": (0, h / 2, 0), "-Y": (0, -h / 2, 0), "Z": (0, 0, h / 2)}[axis]
    o.location = mm(Vector(loc) + Vector(off))
    link(o, group)
    return finish(o, material, bevel)


def text(body, size, loc, material, rot=(0, 0, 0), group=BASE, align="CENTER", extrude=0.06, bold=False):
    cu = bpy.data.curves.new(body[:20], "FONT")
    cu.body = body
    cu.size = size * S
    cu.extrude = extrude * S
    cu.align_x = align
    cu.align_y = "CENTER"
    o = bpy.data.objects.new("text " + body[:20], cu)
    o.location = mm(loc)
    o.rotation_euler = [math.radians(a) for a in rot]
    link(o, group)
    o.data.materials.append(material)
    return o


def grid(name, cell_obj_fn, nx, ny, step_a, step_b):
    """Array modifiers on one small object: nx copies along step_a, ny along step_b (mm vectors)."""
    o = cell_obj_fn()
    o.name = name
    for n, step in ((nx, step_a), (ny, step_b)):
        a = o.modifiers.new("array", "ARRAY")
        a.count = n
        a.use_relative_offset = False
        a.use_constant_offset = True
        a.constant_offset_displace = mm(step)
    # rotations would turn the array offsets too; callers keep cells unrotated or pre-rotated in mesh
    return o


def cable(name, pts, radius, material, group=CABLES):
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = radius * S
    cu.bevel_resolution = 4
    cu.use_fill_caps = True
    sp = cu.splines.new("NURBS")
    sp.points.add(len(pts) - 1)
    for p, c in zip(sp.points, pts):
        p.co = (c[0] * S, c[1] * S, c[2] * S, 1)
    sp.order_u = 4
    sp.use_endpoint_u = True
    sp.resolution_u = 16
    o = bpy.data.objects.new(name, cu)
    link(o, group)
    o.data.materials.append(material)
    return o


def import_stl(path, name, material, group):
    before = set(bpy.data.objects)
    try:
        bpy.ops.wm.stl_import(filepath=path)
    except AttributeError:
        bpy.ops.import_mesh.stl(filepath=path)
    o = [x for x in bpy.data.objects if x not in before][0]
    o.name = name
    o.data.transform(Matrix.Scale(S, 4))
    o.data.materials.clear()
    for c in list(o.users_collection):
        c.objects.unlink(o)
    link(o, group)
    finish(o, material, smooth=True)
    return o


# ---------------------------------------------------------------- printed parts + case shells
import_stl(os.path.join(src, "case_base.stl"), "Apache 4800 base", M["case"], BASE)
import_stl(os.path.join(src, "case_lid.stl"), "Apache 4800 lid", M["case"], LID)
import_stl(os.path.join(src, "printed.stl"), "printed guides + brackets", M["pla"], BASE)
import_stl(os.path.join(src, "accent.stl"), "printed fan stand + organizer", M["pla_blue"], BASE)
import_stl(os.path.join(src, "bins.stl"), "printed storage bins", M["pla_purple"], BASE)
import_stl(os.path.join(src, "clips.stl"), "printed monitor clips", M["pla_blue"], LID)

base_d, lid_d = P["base_depth"], P["lid_depth"]
tray, case_in = P["tray"], P["case_in"]
off = ((case_in[0] - tray[0]) / 2, (case_in[1] - tray[1]) / 2)          # rim overhang each side
front_out = -off[1] - 4                                                  # outer front wall at the rim
hinge = Vector((0, tray[1] + off[1] + 4, base_d))

# ---------------------------------------------------------------- case details
# two draw latches on the front, handle between them, hinge knuckles at the back
for x in (tray[0] * 0.22, tray[0] * 0.78):
    prism("latch mount", 46, 6, 22, (x - 23, front_out - 5, base_d - 26), M["case_dark"], r=2, bevel=1)
    prism("latch body", 38, 4, 40, (x - 19, front_out - 9, base_d - 52), M["case_dark"], r=3, bevel=1.2)
    prism("latch hook", 30, 3, 6, (x - 15, front_out - 11, base_d - 54), M["steel"], r=1, bevel=0.6)
    # lid coordinates: the lid's front edge is the far edge (high y)
    prism("latch lid catch", 40, 6, 12, (x - 20, tray[1] + off[1] + 3, lid_d - 13), M["case_dark"], r=2, bevel=1, group=LID)
for x in (tray[0] * 0.5 - 70, tray[0] * 0.5 + 58):
    prism("handle mount", 12, 10, 20, (x, front_out - 9, base_d - 30), M["case_dark"], r=2, bevel=1)
grip = cable("handle grip", [(tray[0] * 0.5 - 64, front_out - 14, base_d - 20), (tray[0] * 0.5 - 60, front_out - 40, base_d - 48),
                              (tray[0] * 0.5 + 60, front_out - 40, base_d - 48), (tray[0] * 0.5 + 64, front_out - 14, base_d - 20)],
             7, M["case_dark"], group=BASE)
for i in range(7):
    x = 30 + i * (tray[0] - 60) / 6
    cyl("hinge knuckle", 5, 26, (x - 13, hinge.y, hinge.z), M["case_dark"], axis="X", bevel=0.8)
cyl("hinge pin", 2.2, tray[0] - 40, (20, hinge.y, hinge.z), M["steel"], axis="X")
# feet
for x in (40, tray[0] - 40):
    for y in (30, tray[1] - 30):
        cyl("foot", 10, 8, (x, y, -12), M["case_dark"], bevel=1)
# lid: raised panel on the outside, seal ring on the rim (lid coordinates: inside top at z = 0)
prism("lid panel", case_in[0] - 70, case_in[1] - 70, 3, (35 - off[0], 35 - off[1], -7), M["case"], r=18, bevel=1.2, group=LID)
seal = prism("lid seal", case_in[0] - 2, case_in[1] - 2, 3, (1 - off[0], 1 - off[1], lid_d - 3), M["case_dark"], r=19, group=LID)
seal_hole = prism("seal cut", case_in[0] - 8, case_in[1] - 8, 5, (4 - off[0], 4 - off[1], lid_d - 4), M["case_dark"], r=16, group=LID)
bm = seal.modifiers.new("cut", "BOOLEAN")
bm.object = seal_hole
seal_hole.hide_render = seal_hole.hide_viewport = True
# foam pad behind the monitor
mon, foam = P["monitor"], P["foam_t"]
mon_x, mon_y = -off[0] + (case_in[0] - mon[0]) / 2, -off[1] + (case_in[1] - mon[1]) / 2
prism("foam", mon[0] - 30, mon[1] - 30, foam, (mon_x + 15, mon_y + 15, 0), M["foam"], r=6, group=LID)

# ---------------------------------------------------------------- Minisforum UM870 Slim
def um870(x0, y0, z0):
    w, d, h = P["k12"]
    g = BASE
    prism("UM870 body", w, d, h - 14.5, (x0, y0, z0), M["alu"], r=11, bevel=1.2)
    prism("UM870 seam", w - 1.2, d - 1.2, 1.0, (x0 + 0.6, y0 + 0.6, z0 + h - 14.5), M["alu_dark"], r=10.5)
    prism("UM870 top", w, d, 13.5, (x0, y0, z0 + h - 13.5), M["alu"], r=11, bevel=2.6)
    text("MINISFORUM", 7.5, (x0 + w / 2, y0 + d * 0.42, z0 + h + 0.01), M["alu_dark"], extrude=0.02)
    text("V", 9, (x0 + w / 2, y0 + d * 0.56, z0 + h + 0.01), M["alu_dark"], extrude=0.02)
    fy = y0 - 0.3                       # front face
    # power button with blue ring, 2 x USB-A (with receivers plugged in), audio jack, LEDs
    cyl("power ring", 4.6, 0.5, (x0 + 18, fy + 0.2, z0 + 17), M["led_blue"], axis="-Y")
    cyl("power button", 3.6, 0.9, (x0 + 18, fy + 0.3, z0 + 17), M["alu"], axis="-Y", bevel=0.3)
    for ux in (x0 + 33, x0 + 52):
        prism("USB-A port", 13, 1.5, 5.8, (ux, fy - 0.6, z0 + 14), M["port"], r=0.6)
        prism("USB-A tongue", 11, 1.6, 1.8, (ux + 1, fy - 0.8, z0 + 16.3), M["usb_blue"], r=0.3)
    prism("receiver", 13.4, 7, 6.2, (x0 + 52 - 0.2, fy - 7, z0 + 13.8), M["port"], r=1.2, bevel=0.6)
    cyl("audio jack", 2.0, 0.8, (x0 + 104, fy + 0.4, z0 + 17), M["port"], axis="-Y")
    cyl("status LED", 0.6, 0.4, (x0 + 116, fy + 0.2, z0 + 17), M["led_blue"], axis="-Y")
    by = y0 + d + 0.3                   # back face, from the left looking at the front
    ports = [("DC", "circle", 105, 4.0), ("LAN", (15.5, 13), 85, None), ("HDMI", (15, 6), 66, None),
             ("DP", (16, 5.5), 48, None), ("USB4", (9, 3.4), 33, None), ("USB 2", (13, 5.8), 18, None)]
    for name, size, px, r in ports:
        if size == "circle":
            cyl(name, r, 0.8, (x0 + px, by - 0.4, z0 + 20), M["port"], axis="Y")
            cyl(name + " pin", 1.0, 1.0, (x0 + px, by - 0.5, z0 + 20), M["port_metal"], axis="Y")
        else:
            prism(name, size[0], 1.2, size[1], (x0 + px - size[0] / 2, by - 0.6, z0 + 14), M["port"], r=0.8)
    prism("USB-A upper", 13, 1.2, 5.8, (x0 + 18 - 6.5, by - 0.6, z0 + 23), M["port"], r=0.6)
    # side vent dots (both sides)
    for sx, sgn in ((x0 - 0.25, 1), (x0 + w + 0.25, -1)):
        def dot():
            bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.75 * S, depth=0.6 * S, rotation=(0, math.radians(90), 0))
            o = bpy.context.object
            o.data.transform(o.matrix_basis)
            o.matrix_basis = Matrix.Identity(4)
            for c in list(o.users_collection):
                c.objects.unlink(o)
            o.location = mm((sx, y0 + 16, z0 + 8))
            link(o, g)
            o.data.materials.append(M["port"])
            return o
        grid("UM870 side vents", dot, 30, 10, (0, 3.2, 0), (0, 0, 3.2))


# ---------------------------------------------------------------- Netgear GS105
def gs105(x0, y0, z0):
    w, d, h = P["switch_sz"]
    prism("GS105 body", w, d, h, (x0, y0, z0), M["gs_blue"], r=1.2, bevel=0.8)
    prism("GS105 lid step", w - 0.4, 0.8, 0.6, (x0 + 0.2, y0 + d * 0.38, z0 + h - 0.3), M["gs_blue"], r=0.3)
    text("NETGEAR", 9, (x0 + w * 0.36, y0 + d * 0.66, z0 + h + 0.01), M["white_print"], rot=(0, 0, 180), extrude=0.02)
    text("ProSAFE", 4, (x0 + w * 0.36, y0 + d * 0.58, z0 + h + 0.01), M["white_print"], rot=(0, 0, 180), extrude=0.02)
    text("GS105  Gigabit Switch", 4, (x0 + w * 0.5, y0 + d * 0.5, z0 + h + 0.01), M["white_print"], rot=(0, 0, 180), extrude=0.02)
    fy = y0 - 0.3
    for i in range(5):                                       # 5 RJ45 ports + LEDs, power jack
        px = x0 + 8 + i * 15.2
        prism("RJ45", 13.2, 1.4, 11, (px, fy - 0.5, z0 + 5), M["port"], r=0.6)
        prism("RJ45 contacts", 8, 1.5, 1.2, (px + 2.6, fy - 0.6, z0 + 13.2), M["port_metal"], r=0.2)
        cyl("link LED", 0.8, 0.5, (px + 3, fy + 0.2, z0 + 19.5), M["led_green"] if i != 3 else M["led_amber"], axis="-Y")
    cyl("power jack", 3.2, 0.8, (x0 + w - 6, fy + 0.4, z0 + 11), M["port"], axis="-Y")
    for sx in (x0 - 0.25, x0 + w + 0.25):
        def slot(sx=sx):
            o = prism("slot", 0.6, 1.6, 9, (sx - 0.3, y0 + 18, z0 + 7), M["port"], r=0.3)
            return o
        grid("GS105 side slots", slot, 14, 1, (0, 4.5, 0), (0, 0, 0))


# ---------------------------------------------------------------- Raspberry Pi 5 in CanaKit case
def pi5(x0, y0, z0):
    w, d, h = P["pi_case"]
    prism("CanaKit case", w, d, h, (x0, y0, z0), M["pi_case"], r=4, bevel=1.6)
    cyl("fan opening", 16, 0.6, (x0 + w / 2, y0 + d * 0.55, z0 + h - 0.3), M["port"], verts=48)
    cyl("fan hub", 5.5, 0.8, (x0 + w / 2, y0 + d * 0.55, z0 + h - 0.2), M["fan_hub"])
    for i in range(9):
        a = i * 40
        o = prism("fan blade", 9, 2.2, 0.4, (x0 + w / 2 + 5, y0 + d * 0.55 - 1.1, z0 + h - 0.5), M["fan_black"], r=0.5)
        o.rotation_mode = "XYZ"
        pivot = mm((x0 + w / 2, y0 + d * 0.55, z0 + h - 0.5))
        o.matrix_world = Matrix.Translation(pivot) @ Matrix.Rotation(math.radians(a), 4, "Z") @ Matrix.Translation(-pivot) @ Matrix.Translation(o.location)
    text("Raspberry Pi 5", 4.2, (x0 + w / 2, y0 + d * 0.18, z0 + h + 0.01), M["white_print"], extrude=0.02)
    fy = y0 - 0.3                                            # USB/LAN end faces the front
    prism("Ethernet", 16, 1.4, 13.5, (x0 + 4, fy - 0.5, z0 + 6), M["port"], r=0.6)
    prism("Ethernet frame", 16.6, 0.6, 14.1, (x0 + 3.7, fy - 0.7, z0 + 5.7), M["port_metal"], r=0.6)
    for i, mt in enumerate((M["usb_blue"], M["port"])):
        px = x0 + 24 + i * 19
        prism("USB stack", 14, 1.4, 15, (px, fy - 0.5, z0 + 5.5), M["port_metal"], r=0.5)
        for zz in (7.5, 15):
            prism("USB tongue", 11, 1.6, 2, (px + 1.5, fy - 0.7, z0 + zz), mt, r=0.3)
    sx = x0 + w + 0.3                                        # power + 2 micro HDMI on the side facing the fan
    for name, py, sz in (("USB-C", 14, (9, 3.4)), ("micro HDMI 0", 30, (7, 3.6)), ("micro HDMI 1", 44, (7, 3.6))):
        prism(name, 1.2, sz[0], sz[1], (sx - 0.6, y0 + py, z0 + 8), M["port"], r=0.5)


# ---------------------------------------------------------------- 80 mm USB fan
def fan80(x0, y0, z0):
    s, t = P["fan_sz"], P["fan_t"]
    frame = prism("fan frame", s, s, t, (x0, y0, z0), M["fan_black"], r=4, bevel=0.8)
    hole = cyl("fan bore", s / 2 - 2.2, t + 4, (x0 + s / 2, y0 + s / 2, z0 - 2), M["fan_black"], group=[], verts=64)
    b = frame.modifiers.new("bore", "BOOLEAN")
    b.object = hole
    hole.hide_render = hole.hide_viewport = True
    frame.modifiers.move(frame.modifiers.find("bore"), 0)
    for ix in (0, 1):
        for iy in (0, 1):
            cyl("screw hole", 2.2, t + 0.2, (x0 + 4.25 + ix * 71.5, y0 + 4.25 + iy * 71.5, z0 - 0.1), M["port"], verts=16)
    c = Vector((x0 + s / 2, y0 + s / 2, z0))
    cyl("fan motor", 14, t - 2, (c.x, c.y, z0 + 1), M["fan_black"], verts=40, bevel=0.6)
    cyl("fan sticker", 13, 0.3, (c.x, c.y, z0 + t - 1), M["fan_hub"], verts=40)
    for i in range(7):
        o = prism("fan blade", 23, 15, 1.2, (c.x + 13, c.y - 7.5, z0 + t / 2), M["fan_black"], r=5, bevel=0.3)
        pivot = mm((c.x, c.y, z0 + t / 2))
        o.matrix_world = (Matrix.Translation(pivot) @ Matrix.Rotation(math.radians(i * 360 / 7), 4, "Z")
                          @ Matrix.Rotation(math.radians(28), 4, "X") @ Matrix.Translation(-pivot) @ Matrix.Translation(o.location))
    for a in (45, 135, 225, 315):                            # struts
        o = prism("strut", s / 2 - 15, 2, 2, (c.x + 13, c.y - 1, z0), M["fan_black"], r=0.4)
        pivot = mm((c.x, c.y, z0))
        o.matrix_world = Matrix.Translation(pivot) @ Matrix.Rotation(math.radians(a), 4, "Z") @ Matrix.Translation(-pivot) @ Matrix.Translation(o.location)


# ---------------------------------------------------------------- power brick + strip
def brick(x0, y0, z0):
    w, d, h = P["brick"]
    prism("PC power brick", w, d, h, (x0, y0, z0), M["brick"], r=6, bevel=3)
    prism("brick label", w * 0.55, d * 0.6, 0.2, (x0 + w * 0.22, y0 + d * 0.2, z0 + h - 0.05), M["label"], r=2)
    text("AC ADAPTER  19V  6.32A  120W", 2.6, (x0 + w * 0.495, y0 + d * 0.5, z0 + h + 0.2), M["port"], extrude=0.01)


def strip(x0, y0, z0):
    w, d, h = P["strip_demo"]
    prism("power strip", w, d, h, (x0, y0, z0), M["strip"], r=8, bevel=3)
    for i in range(4):                                      # outlets on top (US NEMA 5-15)
        ox = x0 + 52 + i * 36
        prism("outlet face", 26, 34, 1.2, (ox - 13, y0 + d / 2 - 17, z0 + h - 0.6), M["strip_face"], r=7, bevel=0.5)
        for sx in (-3.6, 3.6):
            prism("slot", 1.6, 7, 1.4, (ox + sx - 0.8, y0 + d / 2 - 1, z0 + h), M["port"], r=0.3)
        cyl("ground", 2.3, 1.4, (ox, y0 + d / 2 - 8, z0 + h), M["port"], verts=20)
    prism("rocker", 13, 22, 4, (x0 + 14, y0 + d / 2 - 11, z0 + h - 1), M["switch_red"], r=2, bevel=0.8)
    for i, (sw, sh) in enumerate(((12.5, 5.5), (12.5, 5.5), (9, 3.4))):   # 2 x USB-A + USB-C on the front edge
        prism("strip USB", sw, 1.2, sh, (x0 + 60 + i * 20, y0 - 0.6, z0 + h / 2 - sh / 2), M["port"], r=0.6)


# ---------------------------------------------------------------- ViewSonic VA1655 in the lid (lid coordinates)
def monitor_in_lid():
    w, d = mon
    t0, t1 = P["mon_thick"], P["mon_thin"]
    z0 = foam
    g = LID
    # wedge body: thick along the hinge edge (y = low), thin at the far edge
    bm_ = bmesh.new()
    pts = [(0, 0, 0), (w, 0, 0), (w, d, 0), (0, d, 0), (0, 0, t0), (w, 0, t0), (w, d, t1), (0, d, t1)]
    v = [bm_.verts.new(mm(p)) for p in pts]
    for f in ((0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)):
        bm_.faces.new([v[i] for i in f])
    bmesh.ops.recalc_face_normals(bm_, faces=bm_.faces)
    me = bpy.data.meshes.new("VA1655")
    bm_.to_mesh(me)
    bm_.free()
    o = bpy.data.objects.new("ViewSonic VA1655", me)
    o.location = mm((mon_x, mon_y, z0))
    link(o, g)
    finish(o, M["mon_back"], bevel=2.5, segs=4)
    # screen surface follows the slope: build it as a thin tilted panel
    tilt = math.degrees(math.atan2(t1 - t0, d))
    bez = (5, 5, 14, 5)   # left, top(far), bottom(hinge chin), right
    def on_screen(name, x, y, sw, sh, material, lift):
        p = prism(name, sw, sh, 0.3, (0, 0, 0), material, r=0.6, group=g)
        p.matrix_world = (Matrix.Translation(mm((mon_x + x, mon_y + y, z0 + t0 + lift)))
                          @ Matrix.Rotation(math.radians(tilt), 4, "X") @ Matrix.Translation(p.location))
        return p
    def screen_text(body, size, x, y, material, align="LEFT", lift=0.75):
        o = text(body, size, (0, 0, 0), material, group=g, align=align, extrude=0.01)
        o.matrix_world = (Matrix.Translation(mm((mon_x + x, mon_y + y, z0 + t0 + lift)))
                          @ Matrix.Rotation(math.radians(tilt), 4, "X") @ Matrix.Translation(o.location))
        return o
    sw, sh = w - bez[0] - bez[3], d - bez[1] - bez[2]
    sx, sy = bez[0], bez[2]
    on_screen("bezel", 0, 0, w, d, M["bezel"], 0.02)
    on_screen("screen", sx, sy, sw, sh, M["screen"], 0.25)
    text_yy = lambda frac: sy + sh * frac
    # the Deck app: title bar, side menu, cards
    on_screen("title bar", sx + 2, text_yy(0.86), sw - 4, sh * 0.12, M["ui_panel"], 0.45)
    screen_text("APACHE 4800 // DECK", 9, sx + 10, text_yy(0.92), M["ui_text"])
    screen_text("standalone  -  Minecraft online", 4.2, sx + 10, text_yy(0.885), M["ui_accent"])
    on_screen("status pill", sx + sw - 64, text_yy(0.895), 54, 11, M["ui_green"], 0.5)
    menu = ["Overview", "Console", "Players", "Server", "Modpacks", "Backups", "Pi & deck", "Dev tools"]
    for i, item in enumerate(menu):
        y = text_yy(0.78 - i * 0.085)
        if i == 0:
            on_screen("menu sel", sx + 3, y - 5, 66, 10, M["ui_panel"], 0.45)
        screen_text(item, 4.6, sx + 8, y, M["ui_accent"] if i == 0 else M["ui_text"])
    cards = [("Minecraft", "ONLINE  1.20.1  Forge", 0.52), ("Players", "3 / 10 playing", 0.52),
             ("PC", "CPU 61 C   GPU 55 C", 0.17), ("Backups", "last: 12 min ago", 0.17)]
    for i, (title, val, fy) in enumerate(cards):
        cx = sx + 78 + (i % 2) * ((sw - 84) / 2)
        cy = text_yy(fy)
        on_screen("card", cx, cy, (sw - 84) / 2 - 6, sh * 0.31, M["ui_panel"], 0.45)
        screen_text(title, 6, cx + 6, cy + sh * 0.25, M["ui_text"])
        screen_text(val, 4.6, cx + 6, cy + sh * 0.17, M["ui_green"] if i < 2 else M["ui_accent"])
        for k in range(6):                                  # little bar graph
            bh = 4 + 9 * abs(math.sin(i * 1.7 + k))
            on_screen("bar", cx + 6 + k * 9, cy + 5, 6, bh, M["ui_accent"], 0.5)
    text("ViewSonic", 3.4, (0, 0, 0), M["label"], group=g)  # placeholder replaced below
    lbl = g[-1]
    lbl.matrix_world = (Matrix.Translation(mm((mon_x + w / 2, mon_y + 7, z0 + t0 + 0.4)))
                        @ Matrix.Rotation(math.radians(tilt), 4, "X") @ Matrix.Translation(lbl.location))


# ---------------------------------------------------------------- place the devices
z0 = 0.0
kp, sa, pa, ba, sta = P["k12_pos"], P["switch_at"], P["pi_at"], P["brick_at"], P["strip_at"]
fb = P["fan_box"]
um870(kp[0], kp[1], z0)
gs105(sa[0], sa[1], z0)
pi5(pa[0], pa[1], z0)
fan_x, fan_y = fb[0] + (fb[2] - fb[0] - P["fan_sz"]) / 2, fb[1] + (fb[3] - fb[1] - P["fan_sz"]) / 2
fan80(fan_x, fan_y, P["fan_z"])
brick(ba[0], ba[1], P["bracket_base"])
strip(sta[0], sta[1], P["bracket_base"])
monitor_in_lid()

# things in the storage bins: a coiled cable, an SSD, a USB stick
bb = P["bins_box"]
bpy.ops.mesh.primitive_torus_add(major_radius=26 * S, minor_radius=3.2 * S, location=mm((bb[0] + 64, bb[1] + 36, 4)))
coil = bpy.context.object
for c in list(coil.users_collection):
    c.objects.unlink(coil)
link(coil, BASE)
finish(coil, M["cable_black"])
bpy.ops.mesh.primitive_torus_add(major_radius=22 * S, minor_radius=3.2 * S, location=mm((bb[0] + 64, bb[1] + 36, 10)))
coil2 = bpy.context.object
for c in list(coil2.users_collection):
    c.objects.unlink(coil2)
link(coil2, BASE)
finish(coil2, M["cable_blue"])
prism("portable SSD", 58, 30, 9, (bb[0] + P["bin_w"] + 2 + 20, bb[1] + 14, 1.5), M["ssd"], r=4, bevel=1.5)
prism("USB stick", 40, 13, 6, (bb[0] + P["bin_w"] + 2 + 30, bb[1] + 50, 1.5), M["port"], r=2, bevel=0.8)

# ---------------------------------------------------------------- cables
ob = P["org_box"]
slot_y = [ob[1] + s for s in P["org_slot_y"]]
oh = P["org_h"]
lean = oh * off[0] / base_d


def over_rim(y, r, z_in=None):
    """cable path from the organizer slot, over the left rim and down outside to the desk"""
    zc = (oh - 16 + 4.5 + r) if z_in is None else z_in
    return [(16, y, zc), (2, y, zc + 1), (-lean - 2, y, zc + 3), (-off[0] - 6, y, base_d + 8),
            (-off[0] - 14, y, base_d - 10), (-off[0] - 20, y - 10, 30), (-off[0] - 60, y - 30, -9.5), (-off[0] - 160, y - 60, -9.5)]


sw, kw = P["switch_sz"], P["k12"]
# Routed low along the floor channels: in front of the front row, between the
# front row and the bins (y ~145), down the gap left of the PC (x ~289), and
# between the bins and the back row (y ~230).
def plug(x, y, z, w=16, d=22, h=14, material=M["cable_black"]):
    prism("plug", w, d, h, (x - w / 2, y - d / 2, z), material, r=3, bevel=1.2)


ty = P["strip_demo"]
otop = P["bracket_base"] + ty[2]                          # strip top
outlet = lambda i: (sta[0] + 52 + i * 36, sta[1] + ty[1] / 2)
port_x = lambda i: sa[0] + 8 + i * 15.2 + 6.6             # GS105 port centres
# 1. power strip cord -> organizer slot 1 -> over the rim
cable("strip cord", [(sta[0] + 1, sta[1] + 32, 20), (sta[0] - 8, sta[1] + 30, 14), (25, slot_y[1] + 8, 20), (24, slot_y[1], 60),
                     (22, slot_y[1], 88)] + over_rim(slot_y[1], 3.5), 3.5, M["cable_white"])
# 2. wall-jack Ethernet: switch port 0 -> front channel -> left side -> slot 2 -> out
cable("Ethernet to wall", [(port_x(0), sa[1] - 1, 10.5), (port_x(0), sa[1] - 14, 7), (14, 22, 3), (11, 60, 3), (11, 140, 3),
                           (22, 212, 4), (24, slot_y[2] - 6, 40), (23, slot_y[2], 84)] + over_rim(slot_y[2], 2.6), 2.6, M["cable_blue"])
# 3. laptop Ethernet: switch port 1 -> slot 3 -> out
cable("Ethernet to laptop", [(port_x(1), sa[1] - 1, 10.5), (port_x(1), sa[1] - 16, 7), (19, 26, 3), (17, 60, 3), (17, 140, 3),
                             (24, 214, 4), (25, slot_y[3] - 6, 44), (23, slot_y[3], 84)] + over_rim(slot_y[3], 2.6), 2.6, M["cable_blue"])
# 4. Pi Ethernet: switch port 2 -> Pi
cable("Ethernet to Pi", [(port_x(2), sa[1] - 1, 10.5), (port_x(2), sa[1] - 13, 7), (90, 24, 3), (pa[0] + 12, 24, 4),
                         (pa[0] + 12, pa[1] - 13, 8), (pa[0] + 12, pa[1] - 1, 12.75)], 2.6, M["cable_blue"])
# 5. PC Ethernet: switch port 3 -> front channel -> right wall -> PC back
cable("Ethernet to PC", [(port_x(3), sa[1] - 1, 10.5), (port_x(3), sa[1] - 15, 6), (140, 18, 3), (290, 15, 3), (436, 18, 3),
                         (439, 110, 3), (437, kp[1] + kw[1] + 12, 4), (kp[0] + 85, kp[1] + kw[1] + 14, 8), (kp[0] + 85, kp[1] + kw[1] + 1, 20.5)],
      2.6, M["cable_blue"])
# 6. switch power: GS105 jack -> its wall adapter in strip outlet 0
cable("switch power", [(sa[0] + sw[0] - 6, sa[1] - 1, 11), (sa[0] + sw[0] - 6, sa[1] - 12, 6), (108, 26, 2.5), (108, 100, 2.5),
                       (110, 145, 2.5), (60, 146, 2.5), (23, 150, 3), (23, 226, 3), (outlet(0)[0] - 16, 229, 6),
                       (outlet(0)[0] - 14, outlet(0)[1] - 12, otop + 14)], 1.8, M["cable_black"])
prism("GS105 wall adapter", 30, 40, 26, (outlet(0)[0] - 15, outlet(0)[1] - 20, otop), M["cable_black"], r=3, bevel=1.5)
# 7. PC brick: AC from its left end -> strip outlet 3; DC from its right end -> PC back
cable("brick AC cord", [(ba[0] + 1, ba[1] + 32, 18), (ba[0] - 10, ba[1] + 30, 10), (ba[0] - 28, ba[1] + 26, 14),
                        (outlet(3)[0] + 6, outlet(3)[1] - 6, otop + 18), (outlet(3)[0], outlet(3)[1], otop + 14)], 3.0, M["cable_black"])
plug(*outlet(3), otop)
cable("PC DC cable", [(ba[0] + P["brick"][0] - 1, ba[1] + 32, 18), (ba[0] + P["brick"][0] + 7, ba[1] + 26, 6), (440, 200, 3),
                      (kp[0] + 105, kp[1] + kw[1] + 14, 5), (kp[0] + 105, kp[1] + kw[1] + 1, 20)], 2.2, M["cable_black"])
# 8. Pi power: strip USB-C -> under the bins' back edge -> left of the PC -> along y 145 -> Pi side
cable("Pi USB-C", [(sta[0] + 104.5, sta[1] - 1, 21.6), (sta[0] + 104.5, sta[1] - 7, 10), (200, 229, 2.2), (287, 228, 2.2),
                   (289, 150, 2.2), (240, 144, 2.2), (186, 143, 2.2), (186, 80, 2.2), (184, pa[1] + 22, 6), (pa[0] + 66, pa[1] + 18.5, 9.7)],
      1.8, M["cable_white"])
# 9. fan USB -> left of the PC -> behind the bins -> strip USB-A
cable("fan USB", [(fan_x + 80, fan_y + 20, P["fan_z"] + 10), (fan_x + 88, fan_y + 20, 30), (fan_x + 90, fan_y + 30, 2), (291, 150, 1.8),
                  (290, 226, 1.8), (200, 231, 1.8), (sta[0] + 66, 231, 4), (sta[0] + 66, sta[1] - 1, 21.6)], 1.6, M["cable_black"])
# ---------------------------------------------------------------- lid placement
lid_base = {o: o.matrix_world.copy() for o in LID}


def place_lid(open_deg):
    """Lid coordinates = the lid lying open 180 deg behind the case (inside up,
    hinge side at low y). Rotate it about the hinge to open_deg."""
    flat = Matrix.Translation(mm((0, hinge.y + off[1] + 4, base_d - lid_d)))
    rot = Matrix.Translation(mm(hinge)) @ Matrix.Rotation(math.radians(180 - open_deg), 4, "X") @ Matrix.Translation(-mm(hinge))
    for o, m0 in lid_base.items():
        o.matrix_world = rot @ flat @ m0


# ---------------------------------------------------------------- fit check, lid closed
def world_bounds(objs):
    dg = bpy.context.evaluated_depsgraph_get()
    zs = []
    for o in objs:
        if o.type not in ("MESH", "CURVE", "FONT") or o.hide_render:
            continue
        ev = o.evaluated_get(dg)
        try:
            me = ev.to_mesh()
        except RuntimeError:
            continue
        zs += [(o.matrix_world @ v.co).z for v in me.vertices]
        ev.to_mesh_clear()
    return min(zs) / S, max(zs) / S


place_lid(0)
bpy.context.view_layer.update()
inside = [o for o in BASE if not o.name.startswith(("Apache", "latch", "handle", "hinge", "foot"))]
tallest = world_bounds(inside)[1]
lid_inner = [o for o in LID if o.name.startswith(("printed monitor", "ViewSonic", "screen", "bezel"))]
lowest = world_bounds(lid_inner)[0]
print(f"FIT tallest part in the base: {tallest:.1f} mm (seal line {base_d - P['seal_clear']:.1f}, rim {base_d})")
print(f"FIT lowest point of monitor/clips with the lid closed: {lowest:.1f} mm")
print(f"FIT clearance: {lowest - tallest:.1f} mm -> {'OK' if lowest - tallest >= 5 and tallest <= base_d - P['seal_clear'] + 0.1 else 'TOO TIGHT'}")

# ---------------------------------------------------------------- stage, lights, cameras
bpy.ops.mesh.primitive_plane_add(size=3, location=(0.22, 0.25, -0.0121))
desk = bpy.context.object
desk.name = "desk"
desk.data.materials.append(M["desk"])
desk.rotation_euler = (0, 0, math.radians(8))

world = bpy.data.worlds.new("world")
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes["Background"]
sky = world.node_tree.nodes.new("ShaderNodeTexSky") if not FAST else None
bg.inputs["Color"].default_value = (0.55, 0.58, 0.64, 1)
bg.inputs["Strength"].default_value = 0.22


def area(loc, energy, size, target=(0.22, 0.16, 0.05), color=(1, 1, 1)):
    bpy.ops.object.light_add(type="AREA", location=loc)
    lt = bpy.context.object
    lt.data.energy = energy
    lt.data.size = size
    lt.data.color = color
    lt.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return lt


area((-0.35, -0.55, 0.95), 120, 0.8, color=(1, 0.97, 0.92))      # key
area((0.95, -0.25, 0.6), 45, 0.6, color=(0.85, 0.9, 1))          # fill
area((0.25, 0.95, 1.1), 90, 0.7)                                  # rim
area((0.22, 0.16, 1.4), 30, 1.2)                                  # top

engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
scene.render.engine = next(e for e in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "CYCLES") if e in engines)
ee = scene.eevee
for attr, val in (("use_raytracing", True), ("taa_render_samples", 16 if FAST else 96), ("use_shadows", True),
                  ("use_gtao", True), ("fast_gi_method", "GLOBAL_ILLUMINATION")):
    try:
        setattr(ee, attr, val)
    except (AttributeError, TypeError):
        pass
scene.render.resolution_x, scene.render.resolution_y = (960, 640) if FAST else (1920, 1280)
try:
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
except TypeError:
    pass


def camera(name, loc, target, lens=40, ortho=None):
    cam = bpy.data.cameras.new(name)
    cam.clip_start = 0.005
    if ortho:
        cam.type = "ORTHO"
        cam.ortho_scale = ortho
    else:
        cam.lens = lens
    o = bpy.data.objects.new(name, cam)
    coll.objects.link(o)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return o


def shoot(cam, fname):
    scene.camera = cam
    scene.render.filepath = os.path.join(RENDERS, fname)
    bpy.ops.render.render(write_still=True)
    print("RENDER", fname)


place_lid(100)
shoot(camera("open 3/4", (-0.22, -0.52, 0.72), (0.23, 0.2, 0.07), lens=38), "deck_open.png")
shoot(camera("top", (0.222, 0.156, 1.5), (0.222, 0.15601, 0), ortho=0.6), "deck_top.png")
hidden = [o for o in BASE if o.name.startswith(("Apache", "latch", "handle", "hinge", "foot"))] + LID
for o in hidden:
    o.hide_render = True
shoot(camera("ports cut-away", (0.215, -0.30, 0.13), (0.215, 0.07, 0.025), lens=30), "deck_ports.png")
for o in hidden:
    o.hide_render = False
shoot(camera("screen", (0.22, -0.32, 0.42), (0.22, 0.30, 0.26), lens=42), "deck_screen.png")
for o in CABLES:
    o.hide_render = True
place_lid(0)
shoot(camera("closed", (-0.42, -0.62, 0.42), (0.22, 0.15, 0.06), lens=42), "deck_closed.png")
for o in CABLES:
    o.hide_render = False
place_lid(100)
scene.camera = bpy.data.objects["open 3/4"]
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "cyberdeck.blend"))
print("SAVED cyberdeck.blend")
