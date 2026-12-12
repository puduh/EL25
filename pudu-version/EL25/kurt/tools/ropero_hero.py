"""EL 25 — Ropero del héroe: todas las prendas extra ajustadas a SU cuerpo, para elegirlas en "Crea tu jugador".

Uso: python3 ropero_hero.py <entrada.blend (salida de dress_hero.py)> <salida.glb> <salida_piezas.json>

Qué hace (como para 10 años):
 1. Le pone al cuerpo todas las prendas CC0 de MakeHuman de la lista ROPA (MPFB las ajusta a la forma de cada cuerpo
    y les copia los pesos del esqueleto: se mueven con las mismas animaciones).
 2. Las tenidas vienen en una sola malla (polera + pantalón): se separan en dos prendas por pieza suelta.
 3. El cuerpo se exporta COMPLETO (sin los cortes que hace MakeHuman bajo la ropa). En cambio, cada vértice guarda en su
    color qué prendas lo tapan (un bit por prenda, R = bits 0-7, G = 8-15, B = 16-23): en Godot la piel tapada por la
    ropa puesta no se dibuja. Así se puede andar sin polera o descalzo.
 4. Exporta un GLB con el esqueleto (el mismo del personaje), el cuerpo completo y las prendas, SIN imágenes: las
    texturas de cada prenda van una sola vez en kurt/assets/characters/ropa/ (Godot se las pone).
Todo lo usado aquí es CC0 (MakeHuman system assets 2020, y las barbas de rehmanpolanski y culturalibre).
"""
import json
import sys

import bpy
import addon_utils

MOD = "bl_ext.user_default.mpfb"
if MOD not in bpy.context.preferences.addons:
    addon_utils.enable(MOD, default_set=True)
from bl_ext.user_default.mpfb.services.humanservice import HumanService  # noqa: E402
from bl_ext.user_default.mpfb.services.locationservice import LocationService  # noqa: E402
from bl_ext.user_default.mpfb.services.exportservice import ExportService  # noqa: E402

SRC, GLB, PIEZAS_JSON = sys.argv[-3:]
DATA = LocationService.get_user_data()
bpy.ops.wm.open_mainfile(filepath=SRC)
body = bpy.data.objects["Hero_Body"]
rig = bpy.data.objects["Hero_Body.rig"]

# prenda -> (asset de MakeHuman, parte: "arriba" | "abajo" | "todo")
ROPA = {
    "tenida_mezclilla": ("male_casualsuit01", "todo"),  # camisa metida en el jeans: una sola pieza
    "polera_manga_larga": ("male_casualsuit02", "arriba"),
    "camisa_rayas": ("male_casualsuit03", "arriba"),
    "polera": ("male_casualsuit04", "arriba"),
    "jeans": ("male_casualsuit04", "abajo"),
    "chaqueta": ("male_casualsuit05", "arriba"),
    "chaqueta_terno": ("male_elegantsuit01", "arriba"),
    "pantalon_terno": ("male_elegantsuit01", "abajo"),
    "overol": ("male_worksuit01", "todo"),
    "short_mezclilla": ("female_casualsuit02", "abajo"),
    "calzas": ("female_sportsuit01", "abajo"),
    "falda": ("female_elegantsuit01", "abajo"),
    "zapatos_cafe": ("shoes01", "todo"),
    "zapatillas_gastadas": ("shoes02", "todo"),
    "botas_trabajo": ("shoes03", "todo"),
    "zapatos_terno": ("shoes04", "todo"),
    "zapatillas_azules": ("shoes06", "todo"),
    "sombrero": ("fedora01", "todo"),
    "sombrero_ladeado": ("fedora_cocked", "todo"),
    "barba_fauno": ("culturalibre_faun_beard", "todo"),
    "barba_vikinga": ("rehmanpolanski_beard_viking", "todo"),
    "bigote_vikingo": ("rehmanpolanski_moustache_viking", "todo"),
}
# bits de "qué tapa": los de las piezas que ya trae el personaje van primero (mismas en los 6)
BITS = ["kit_polera", "kit_short", "medias", "zapatillas_blancas",
        "tenida_mezclilla", "polera_manga_larga", "camisa_rayas", "polera", "chaqueta", "chaqueta_terno", "overol",
        "jeans", "pantalon_terno", "short_mezclilla", "calzas", "falda",
        "zapatos_cafe", "zapatillas_gastadas", "botas_trabajo", "zapatos_terno", "zapatillas_azules"]

hips_z = (rig.matrix_world @ rig.data.bones["mixamorig:Hips"].head_local).z
CINTURA = hips_z + 0.03  # piel sobre esto = la tapa la polera; bajo esto = el pantalón
print("CINTURA", round(CINTURA, 3))


def verts_del_grupo(nombre):
    g = body.vertex_groups.get(nombre)
    if g is None:
        return set()
    out = set()
    for v in body.data.vertices:
        for ge in v.groups:
            if ge.group == g.index and ge.weight > 0.5:
                out.add(v.index)
                break
    return out


def posiciones_reales():
    """Cada vértice del cuerpo con sus formas (altura, músculo...) puestas, sin modificadores: mismo orden de vértices."""
    estado = [(m, m.show_viewport) for m in body.modifiers]
    for m, _ in estado:
        m.show_viewport = False
    malla = body.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    out = [body.matrix_world @ v.co for v in malla.vertices]
    body.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh_clear()
    for m, antes in estado:
        m.show_viewport = antes
    return out


_P = posiciones_reales()
assert len(_P) == len(body.data.vertices)
Z = [p.z for p in _P]  # altura de cada vértice del cuerpo (mundo, con sus formas)
X = [p.x for p in _P]
CORTE = {}  # asset -> altura del borde de arriba de su pantalón (lo llena "separar"); sin pantalón: CINTURA


def tapa(asset, parte):
    vs = verts_del_grupo(f"Delete.{asset}")
    corte = CORTE.get(asset, CINTURA)
    if parte == "arriba":
        return {i for i in vs if Z[i] > corte}
    if parte == "abajo":
        return {i for i in vs if Z[i] <= corte}
    return vs


# ------------------------------------------------------------------ 1. poner las prendas
assets = sorted({a for a, _ in ROPA.values()})
for a in assets:
    if bpy.data.objects.get(f"Hero_Body.{a}") is None:
        HumanService.add_mhclo_asset(f"{DATA}/clothes/{a}/{a}.mhclo", body, asset_type="Clothes", subdiv_levels=0,
                                     material_type="MAKESKIN")

# ------------------------------------------------------------------ 3. separar polera / pantalón
def separar(obj):
    """Divide una malla en sus piezas sueltas; devuelve [(objeto, z mínima, z máxima)]."""
    for o in bpy.data.objects:
        o.select_set(o == obj)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.separate(type="LOOSE")
    bpy.ops.object.mode_set(mode="OBJECT")
    partes = [o for o in bpy.context.selected_objects]
    out = []
    for o in partes:
        zs = [(o.matrix_world @ v.co).z for v in o.data.vertices]
        out.append((o, min(zs), max(zs)))
    return out


finales = {}
por_asset = {}
for prenda, (asset, parte) in ROPA.items():
    por_asset.setdefault(asset, []).append((prenda, parte))
for asset, prendas in por_asset.items():
    obj = bpy.data.objects[f"Hero_Body.{asset}"]
    if all(p == "todo" for _, p in prendas):
        obj.name = f"Ropa_{prendas[0][0]}"
        finales[prendas[0][0]] = [obj]
        continue
    partes = separar(obj)
    arriba = [o.name for o, zmin, zmax in partes if zmax > hips_z + 0.3]  # llega a los hombros
    abajo = [o.name for o, zmin, zmax in partes if zmax <= hips_z + 0.3]
    if abajo:
        CORTE[asset] = max(zmax for o, zmin, zmax in partes if o.name in abajo) - 0.01
    todas = arriba + abajo
    usadas = set()
    for prenda, parte in prendas:
        nombres = arriba if parte == "arriba" else abajo
        if not nombres:
            continue
        lista = [bpy.data.objects[n] for n in nombres]
        if len(lista) > 1:  # junta las piezas de esa parte en un solo objeto
            for o in bpy.data.objects:
                o.select_set(o in lista)
            bpy.context.view_layer.objects.active = lista[0]
            bpy.ops.object.join()
        usadas.update(nombres)
        lista[0].name = f"Ropa_{prenda}"
        finales[prenda] = [lista[0]]
    for n in todas:  # lo que no se usa (ej. la polera de las tenidas de mujer) se borra
        if n not in usadas and n in bpy.data.objects:
            bpy.data.objects.remove(bpy.data.objects[n], do_unlink=True)

# la camiseta de fútbol del personaje (dress_hero.py) en dos: polera y short (cada cara sabe qué es: "is_shorts")
kit = bpy.data.objects["Hero_Kit"]
for nombre, es_short in (("kit_polera", 0), ("kit_short", 1)):
    copia = kit.copy()
    copia.data = kit.data.copy()
    copia.name = f"Ropa_{nombre}"
    bpy.context.scene.collection.objects.link(copia)
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(copia.data)
    capa = bm.faces.layers.int.get("is_shorts")
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[capa] != es_short], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(copia.data)
    bm.free()
    finales[nombre] = [copia]
    if es_short:
        CORTE["male_casualsuit06"] = max((copia.matrix_world @ v.co).z for v in copia.data.vertices) - 0.01


# ------------------------------------------------------------------ 2. qué piel tapa cada prenda (antes de cortar nada)
cubre = {
    "kit_polera": tapa("male_casualsuit06", "arriba"),
    "kit_short": tapa("male_casualsuit06", "abajo"),
    "medias": verts_del_grupo("Delete.socks"),
    "zapatillas_blancas": verts_del_grupo("Delete.shoes05"),
}
for prenda, (asset, parte) in ROPA.items():
    if prenda in BITS:
        cubre[prenda] = tapa(asset, parte)
# la falda es ancha: MakeHuman no borra los muslos y la atraviesan; se esconden los que quedan dentro de ella
falda = bpy.data.objects["Ropa_falda"]
falda_z = min((falda.matrix_world @ v.co).z for v in falda.data.vertices)
grupos_pierna = {body.vertex_groups[n].index for n in ("mixamorig:Hips", "mixamorig:LeftUpLeg", "mixamorig:RightUpLeg")
                 if n in body.vertex_groups}


def de_pierna(v):  # el hueso que más lo mueve es la cadera o un muslo (no una mano que cuelga al lado)
    pesos = [g for g in v.groups if body.vertex_groups[g.group].name.startswith("mixamorig:")]
    return bool(pesos) and max(pesos, key=lambda g: g.weight).group in grupos_pierna


cubre["falda"] |= {v.index for v in body.data.vertices
                   if falda_z + 0.03 < Z[v.index] <= CORTE.get(ROPA["falda"][0], CINTURA) and de_pierna(v)}
color = body.data.color_attributes.new("cobertura", "FLOAT_COLOR", "POINT")
for v in body.data.vertices:
    bits = 0
    for i, prenda in enumerate(BITS):
        if v.index in cubre.get(prenda, ()):
            bits |= 1 << i
    color.data[v.index].color = ((bits & 255) / 255.0, ((bits >> 8) & 255) / 255.0, ((bits >> 16) & 255) / 255.0, 1.0)
body.data.color_attributes.active_color = color
body.data.color_attributes.render_color_index = body.data.color_attributes.find("cobertura")
print("COBERTURA", {p: len(cubre.get(p, ())) for p in BITS})

print("CORTES", {k: round(v, 3) for k, v in CORTE.items()})

# ------------------------------------------------------------------ 4. cuerpo completo (solo se quitan los ayudantes)
for m in list(body.modifiers):
    if m.type == "MASK" and m.name != "Hide helpers":
        body.modifiers.remove(m)
ExportService.bake_modifiers_remove_helpers(body, bake_masks=True, bake_subdiv=False, remove_helpers=True)
body.name = "Ropa_cuerpo"
exportar = [body, rig] + [o for lst in finales.values() for o in lst]
for o in exportar:
    if o.type == "MESH" and o.data.shape_keys:
        for x in bpy.data.objects:
            x.select_set(x == o)
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
for o in bpy.data.objects:
    o.select_set(o in exportar)
bpy.context.view_layer.objects.active = rig
bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", use_selection=True, export_skins=True,
                          export_animations=False, export_apply=False, export_yup=True, export_image_format="NONE",
                          export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                          export_active_vertex_color_when_no_material=True)
info = {"bits": BITS, "prendas": {p: ROPA.get(p, ("Hero_Kit",))[0] for p in finales}, "cintura": CINTURA,
        "triangulos": {o.name: len(o.data.polygons) for o in exportar if o.type == "MESH"}}
json.dump(info, open(PIEZAS_JSON, "w"), indent=1, ensure_ascii=False)
print("ROPERO_OK", sorted(finales), "->", GLB)
