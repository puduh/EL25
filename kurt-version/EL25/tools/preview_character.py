"""Vista previa del personaje: python3 preview_character.py personaje.glb salida.png accion:cuadro ..."""
import math, sys
import bpy
from mathutils import Vector
glb, out, *shots = sys.argv[1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
bpy.ops.import_scene.gltf(filepath=glb)
rig = next(o for o in sc.objects if o.type == "ARMATURE")
for o in sc.objects:
    if o.name.startswith("Hair_") and o.name != "Hair_Short":
        o.hide_render = True
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.lens = 50
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN")); sc.collection.objects.link(sun)
sun.data.energy = 3.5; sun.rotation_euler = (math.radians(50), 0, math.radians(30))
world = bpy.data.worlds.new("w"); sc.world = world; world.use_nodes = True
world.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.55, 0.6, 1); world.node_tree.nodes["Background"].inputs[1].default_value = 0.8
sc.render.engine = "CYCLES"; sc.cycles.samples = 12; sc.cycles.device = "CPU"
sc.render.resolution_x, sc.render.resolution_y = 360, 480
from PIL import Image
tiles = []
for i, shot in enumerate(shots):
    act, frame, view = shot.split(":")
    rig.animation_data.action = bpy.data.actions.get(act) if act != "rest" else None
    if rig.animation_data.action is None:
        for pb in rig.pose.bones: pb.rotation_quaternion = (1,0,0,0); pb.location = (0,0,0)
    else:
        try:
            rig.animation_data.action_slot = rig.animation_data.action.slots[0]
        except Exception:
            pass
    for t in rig.animation_data.nla_tracks: t.mute = True
    sc.frame_set(int(frame))
    ang = {"front": 90, "side": 0, "back": -90, "34": 55}[view]
    # el modelo mira +Y en Blender tras importar (glTF -Z -> Blender +Y)
    d = 3.6
    cam.location = Vector((math.cos(math.radians(ang)) * d, math.sin(math.radians(ang)) * d, 1.2))
    cam.rotation_euler = (Vector((0, 0, 0.95)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    p = f"/tmp/prev_{i}.png"; sc.render.filepath = p
    bpy.ops.render.render(write_still=True)
    tiles.append(Image.open(p).convert("RGB"))
W = sum(t.width for t in tiles); c = Image.new("RGB", (W, tiles[0].height))
x = 0
for t in tiles: c.paste(t, (x, 0)); x += t.width
c.save(out); print("PREVIEW_OK", out)
