"""Hoja de contacto de las animaciones (para revisar poses). Uso: python3 preview_anims.py <in.blend> <out.png>"""
import sys, math
import bpy
from mathutils import Vector
SRC, OUT = sys.argv[-2:]
bpy.ops.wm.open_mainfile(filepath=SRC)
sc = bpy.context.scene
rig = bpy.data.objects["Hero_Body.rig"]
for tr in list(rig.animation_data.nla_tracks):
    tr.mute = True
SHOTS = [("idle", 1), ("run", 1), ("run", 6), ("sprint", 5), ("shoot", 6), ("shoot", 10), ("pass", 7), ("volley", 9),
         ("header", 9), ("bicycle", 14), ("skill", 5), ("keeper_idle", 1), ("keeper_dive_r", 8), ("keeper_dive_l", 14), ("keeper_hold", 1),
         ("throw", 8), ("celebrate", 8), ("lament", 1), ("keeper_catch", 6)]
sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.light = "STUDIO"
sc.display.shading.color_type = "TEXTURE"
sc.render.resolution_x, sc.render.resolution_y = 260, 340
cam_d = bpy.data.cameras.new("c"); cam_d.type = "ORTHO"; cam_d.ortho_scale = 2.6
cam = bpy.data.objects.new("c", cam_d); sc.collection.objects.link(cam); sc.camera = cam
import os
from PIL import Image
tiles = []
for i, (a, f) in enumerate(SHOTS):
    rig.animation_data.action = bpy.data.actions[a]
    sc.frame_set(f)
    for view, (x, y) in enumerate(((-6, -6), (-8.5, 0))):
        cam.location = Vector((x, y, 1.0))
        d = Vector((0, 0, 0.9)) - cam.location
        cam.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        p = f"/tmp/pa_{i}_{view}.png"
        sc.render.filepath = p
        bpy.ops.render.render(write_still=True)
        tiles.append((a, f, p))
W, H = 260, 340
cols = 6
grid = Image.new("RGB", (W * cols, H * math.ceil(len(tiles) / cols)), "white")
from PIL import ImageDraw
for k, (a, f, p) in enumerate(tiles):
    im = Image.open(p).convert("RGB")
    ImageDraw.Draw(im).text((4, 4), f"{a} {f}", fill=(0, 0, 0))
    grid.paste(im, ((k % cols) * W, (k // cols) * H))
grid.save(OUT)
print("PREVIEW_OK")
