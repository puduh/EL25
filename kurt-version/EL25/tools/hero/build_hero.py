"""EL 25 — Personaje "héroe" (Fase C) con MPFB 2 (MakeHuman para Blender, salida CC0).

Uso:  python3 build_hero.py <squad.json> <id_jugador> <salida.blend>

Pasos:
 1. Cuerpo base de MakeHuman con proporciones de futbolista (macros).
 2. Esqueleto "mixamo" (las animaciones de Mixamo se aplican directo).
 3. Piel, ojos, cejas, pestañas, pelo y ropa de la biblioteca CC0.
 4. Guarda un .blend intermedio. La ropa definitiva y la exportación a Godot van en otros scripts.
"""
import json
import sys

import bpy  # noqa: I001  (bpy primero: habilita addon_utils)
import addon_utils

MOD = "bl_ext.user_default.mpfb"
if MOD not in bpy.context.preferences.addons:
    addon_utils.enable(MOD, default_set=True)

from bl_ext.user_default.mpfb.services.humanservice import HumanService  # noqa: E402
from bl_ext.user_default.mpfb.services.locationservice import LocationService  # noqa: E402

CFG_PATH, PID, OUT = sys.argv[-3:]
CFG = json.load(open(CFG_PATH))[PID]
DATA = LocationService.get_user_data()

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)

# 1. Cuerpo: proporciones de cada jugador (ver squad.json)
macros = {"cupsize": 0.5, "firmness": 0.5}
macros.update(CFG["macros"])
human = HumanService.create_human(macro_detail_dict=macros, detailed_helpers=True, extra_vertex_groups=True)
human.name = "Hero_Body"

# 2. Esqueleto compatible con Mixamo (antes de la ropa, para que herede los pesos)
HumanService.add_builtin_rig(human, "mixamo")

# 3. Piel y partes de la cara
HumanService.set_character_skin(f"{DATA}/skins/{CFG['skin']}/{CFG['skin']}.mhmat", human,
                                skin_type="GAMEENGINE")


def add(rel, kind):
    path = f"{DATA}/{rel}"
    return HumanService.add_mhclo_asset(path, human, asset_type=kind, subdiv_levels=0, material_type="MAKESKIN")


add("eyes/low-poly/low-poly.mhclo", "Eyes")
add(f"eyebrows/{CFG['eyebrows']}/{CFG['eyebrows']}.mhclo", "Eyebrows")
add("eyelashes/eyelashes01/eyelashes01.mhclo", "Eyelashes")
add(f"hair/{CFG['hair']}/{CFG['hair']}.mhclo", "Hair")
add("clothes/male_casualsuit06/male_casualsuit06.mhclo", "Clothes")
add("clothes/shoes05/shoes05.mhclo", "Clothes")

bpy.ops.wm.save_as_mainfile(filepath=OUT)
objs = [(o.name, o.type, len(o.data.polygons) if o.type == "MESH" else 0) for o in bpy.data.objects]
print("HERO_OK", objs)
