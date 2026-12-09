"""Vista previa de un .blend con un personaje: python3 preview_blend.py archivo.blend salida.png [vistas...]
Vistas: front, back, 34, face, side. Usa el cielo HDRI de Poly Haven y Cycles."""
import math
import sys

import bpy
from mathutils import Vector

blend, out, *views = sys.argv[1:]
views = views or ["front", "34", "face"]
bpy.ops.wm.open_mainfile(filepath=blend)
sc = bpy.context.scene
HDR = "/mnt/user-data/uploads/juego 25/_externos/polyhaven/venice_sunset_2k.hdr"
w = bpy.data.worlds.new("w")
sc.world = w
w.use_nodes = True
nt = w.node_tree
env = nt.nodes.new("ShaderNodeTexEnvironment")
env.image = bpy.data.images.load(HDR)
nt.links.new(env.outputs["Color"], nt.nodes["Background"].inputs["Color"])
nt.nodes["Background"].inputs["Strength"].default_value = 1.0
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sc.collection.objects.link(sun)
sun.data.energy = 3.0
sun.data.angle = math.radians(3)
sun.rotation_euler = (math.radians(55), 0, math.radians(-35))
floor = bpy.data.meshes.new("floor")
floor.from_pydata([(-5, -5, 0), (5, -5, 0), (5, 5, 0), (-5, 5, 0)], [], [(0, 1, 2, 3)])
fo = bpy.data.objects.new("floor", floor)
sc.collection.objects.link(fo)
mat = bpy.data.materials.new("floor")
mat.use_nodes = True
mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.35, 0.33, 0.31, 1)
floor.materials.append(mat)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam)
sc.camera = cam
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = 24
sc.cycles.use_denoising = True
sc.render.film_transparent = False
sc.view_settings.view_transform = "AgX"
from PIL import Image  # noqa: E402

tiles = []
for i, v in enumerate(views):
    if v == "face":
        cam.data.lens = 85
        target, dist, ang, h = Vector((0, 0, 1.62)), 1.2, -70, 1.65
        sc.render.resolution_x, sc.render.resolution_y = 420, 520
    else:
        cam.data.lens = 50
        ang = {"front": -90, "back": 90, "34": -55, "side": 0}[v]
        target, dist, h = Vector((0, 0, 0.92)), 4.2, 1.15
        sc.render.resolution_x, sc.render.resolution_y = 420, 620
    a = math.radians(ang)
    cam.location = target + Vector((math.cos(a) * dist, math.sin(a) * dist, h - target.z))
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    p = f"/tmp/pv_{i}.png"
    sc.render.filepath = p
    bpy.ops.render.render(write_still=True)
    tiles.append(Image.open(p).convert("RGB"))
H = max(t.height for t in tiles)
canvas = Image.new("RGB", (sum(t.width for t in tiles), H))
x = 0
for t in tiles:
    canvas.paste(t, (x, 0))
    x += t.width
canvas.save(out)
print("PREVIEW_OK", out)
