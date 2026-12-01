"""Builds the cyberdeck in Blender from the exported groups and renders it.

Run by build.ps1 (needs Blender):
    blender -b -P blender_scene.py -- <folder with group STLs> <output folder> <params json>
Writes assembly_render.png (3/4 view, lid open), assembly_render_top.png and
cyberdeck.blend (open it to look around). Also prints a fit check with the lid
closed: the lowest point of the monitor/clips vs the tallest part in the base.
"""
import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

args = sys.argv[sys.argv.index("--") + 1:]
src, out, params_path = args[0], args[1], args[2]
P = json.load(open(params_path, encoding="utf-8"))
MM = 0.001

# ---------------------------------------------------------------- scene reset
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = "METRIC"


def material(name, rgb, rough=0.6, metal=0.0, emit=None, alpha=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emit:
        bsdf.inputs["Emission Color"].default_value = (*emit, 1)
        bsdf.inputs["Emission Strength"].default_value = 1.5
    return m


MATS = {
    "case_base": material("case", (0.02, 0.02, 0.022), 0.75),
    "case_lid": material("case", (0.02, 0.02, 0.022), 0.75),
    "tiles": material("tiles PLA", (0.06, 0.06, 0.07), 0.55),
    "holders": material("holders PLA", (0.015, 0.015, 0.018), 0.5),
    "accent": material("accent PLA", (0.05, 0.38, 0.75), 0.45),
    "bins": material("bins PLA", (0.22, 0.12, 0.40), 0.5),
    "clips": material("clips PLA", (0.05, 0.38, 0.75), 0.45),
    "hw_pc": material("aluminium", (0.62, 0.63, 0.66), 0.35, 1.0),
    "hw_switch": material("switch blue", (0.05, 0.08, 0.30), 0.4, 0.6),
    "hw_pi": material("pi case", (0.03, 0.03, 0.03), 0.4),
    "hw_brick": material("brick", (0.01, 0.01, 0.01), 0.7),
    "hw_strip": material("strip", (0.85, 0.85, 0.82), 0.5),
    "hw_fan": material("fan", (0.01, 0.01, 0.01), 0.6),
    "hw_fan_hub": material("fan hub", (0.02, 0.02, 0.02), 0.5),
    "hw_monitor": material("monitor", (0.01, 0.01, 0.012), 0.25, emit=(0.02, 0.05, 0.12)),
}
LID_GROUPS = {"case_lid", "clips", "hw_monitor"}


def import_stl(path):
    before = set(bpy.data.objects)
    try:
        bpy.ops.wm.stl_import(filepath=path)
    except AttributeError:
        bpy.ops.import_mesh.stl(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    return new[0] if new else None


base_d, lid_d = P["base_depth"], P["lid_depth"]
hinge_y = P["tray"][1] + (P["case_in"][1] - P["tray"][1]) / 2 + 4
hinge = Vector((0, hinge_y, base_d))


def lid_matrix(open_deg):
    closed = Matrix.Translation((0, 0, base_d + lid_d)) @ Matrix.Diagonal((1, 1, -1, 1))
    rot = Matrix.Translation(hinge) @ Matrix.Rotation(math.radians(-open_deg), 4, "X") @ Matrix.Translation(-hinge)
    return rot @ closed


objs = {}
for name, mat in MATS.items():
    path = os.path.join(src, f"{name}.stl")
    if not os.path.exists(path):
        continue
    o = import_stl(path)
    if o is None:
        continue
    o.name = name
    # STL is imported as-is in mm units -> scale vertices to metres
    o.data.transform(Matrix.Scale(MM if o.dimensions.x > 5 else 1, 4))
    o.data.materials.clear()
    o.data.materials.append(mat)
    for poly in o.data.polygons:
        poly.use_smooth = False
    objs[name] = o


def place_lid(open_deg):
    m = lid_matrix(open_deg)
    s = Matrix.Scale(MM, 4)
    for n in LID_GROUPS:
        if n in objs:
            objs[n].matrix_world = s @ m @ s.inverted()


# ---------------------------------------------------------------- fit check, lid closed
def world_z(o, fn):
    return fn((o.matrix_world @ v.co).z for v in o.data.vertices)


place_lid(0)
bpy.context.view_layer.update()
base_parts = [n for n in objs if n not in LID_GROUPS and n != "case_base"]
tallest = max(world_z(objs[n], max) for n in base_parts) / MM
lowest_lid = min(world_z(objs[n], min) for n in ("hw_monitor", "clips") if n in objs) / MM
rim_limit = base_d - P["seal_clear"]
print(f"FIT tallest part in the base: {tallest:.1f} mm (seal line {rim_limit:.1f} mm, rim {base_d} mm)")
print(f"FIT lowest point of monitor/clips with the lid closed: {lowest_lid:.1f} mm")
print(f"FIT clearance: {lowest_lid - tallest:.1f} mm -> {'OK' if lowest_lid - tallest >= 5 and tallest <= rim_limit + 0.1 else 'TOO TIGHT'}")

# ---------------------------------------------------------------- open the lid, stage it
place_lid(100)

bpy.ops.mesh.primitive_plane_add(size=4, location=(0.22, 0.2, -0.0045))
floor = bpy.context.object
floor.data.materials.append(material("desk", (0.32, 0.22, 0.14), 0.6))

world = bpy.data.worlds.new("world")
scene.world = world
world.use_nodes = True
world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.8, 0.82, 0.86, 1)
world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.25

for loc, energy in (((-0.4, -0.6, 0.9), 90), ((0.9, -0.3, 0.7), 40), ((0.2, 0.9, 1.2), 35)):
    bpy.ops.object.light_add(type="AREA", location=loc)
    lt = bpy.context.object
    lt.data.energy = energy
    lt.data.size = 0.6
    lt.rotation_euler = (Vector((0.22, 0.16, 0.05)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()

engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
for e in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE", "CYCLES"):
    if e in engines:
        scene.render.engine = e
        break
scene.render.resolution_x, scene.render.resolution_y = 1800, 1250
scene.render.film_transparent = False
try:
    scene.view_settings.view_transform = "AgX"
except TypeError:
    pass


def camera(name, loc, target, ortho=None):
    cam = bpy.data.cameras.new(name)
    if ortho:
        cam.type = "ORTHO"
        cam.ortho_scale = ortho
    else:
        cam.lens = 40
    o = bpy.data.objects.new(name, cam)
    scene.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return o


cam34 = camera("view 3/4", (-0.18, -0.48, 0.78), (0.22, 0.2, 0.06))
camtop = camera("view top", (0.222, 0.156, 1.2), (0.222, 0.1561, 0), ortho=0.56)

for cam, fname in ((cam34, "assembly_render.png"), (camtop, "assembly_render_top.png")):
    scene.camera = cam
    scene.render.filepath = os.path.join(out, fname)
    bpy.ops.render.render(write_still=True)
    print("RENDER", fname)

scene.camera = cam34
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out, "cyberdeck.blend"))
print("SAVED cyberdeck.blend")
