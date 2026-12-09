"""EL 25 — Exporta el héroe: GLB para Godot y FBX para Mixamo.

Uso: python3 export_hero.py <entrada.blend> <salida.glb> <salida_mixamo.fbx | ->

 - Aplica las máscaras (la piel tapada por ropa se elimina: menos triángulos y sin "atravesar" la tela).
 - Quita la geometría auxiliar de MakeHuman.
 - Si existen acciones (animaciones) en el .blend, se exportan al GLB.
"""
import sys

import bpy
import addon_utils

MOD = "bl_ext.user_default.mpfb"
if MOD not in bpy.context.preferences.addons:
    addon_utils.enable(MOD, default_set=True)
from bl_ext.user_default.mpfb.services.exportservice import ExportService  # noqa: E402

SRC, GLB, FBX = sys.argv[-3:]
bpy.ops.wm.open_mainfile(filepath=SRC)
body = bpy.data.objects["Hero_Body"]
ExportService.bake_modifiers_remove_helpers(body, bake_masks=True, bake_subdiv=False, remove_helpers=True)
rig = bpy.data.objects["Hero_Body.rig"]
rig.name = "Hero_Rig"
body.name = "Hero_Body"
for o in bpy.data.objects:
    if o.type == "MESH" and o.name.startswith("Hero_Body."):
        o.name = "Hero_" + o.name.split(".", 1)[1]
# hornear las formas (altura, músculo...) en la malla: Godot no aplica los pesos por defecto de los morph targets
for o in bpy.data.objects:
    if o.type == "MESH" and o.data.shape_keys:
        bpy.context.view_layer.objects.active = o
        for x in bpy.data.objects:
            x.select_set(x == o)
        bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
        print("  formas horneadas en", o.name)
# triángulos finales
tris = 0
for o in bpy.data.objects:
    if o.type == "MESH":
        o.data.calc_loop_triangles()
        tris += len(o.data.loop_triangles)
        print("  ", o.name, len(o.data.loop_triangles))
print("TRIANGULOS_TOTALES", tris)

for o in bpy.data.objects:
    o.select_set(o.type in ("MESH", "ARMATURE"))
bpy.context.view_layer.objects.active = rig
bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", use_selection=True, export_skins=True,
                          export_animations=True, export_apply=False, export_yup=True,
                          export_image_format="AUTO", export_animation_mode="NLA_TRACKS",
                          export_force_sampling=True, export_frame_step=1)
if FBX != "-":
    bpy.ops.export_scene.fbx(filepath=FBX, use_selection=True, add_leaf_bones=False, bake_anim=False,
                             path_mode="COPY", embed_textures=True, object_types={"ARMATURE", "MESH"})
print("EXPORT_HERO_OK", GLB, FBX)
