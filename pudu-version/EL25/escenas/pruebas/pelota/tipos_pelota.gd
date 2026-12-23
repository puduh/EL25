# tipos_pelota.gd — PELOTAS DISTINTAS (equipo, 2026-12-16): cada una con su física y su piel (skin). Se elige en
# ARMA TU PARTIDO → fila "Pelota" (y en la sala online). La "Clásica" es la de siempre: no cambia nada.
# CÓMO FUNCIONA: pelota.gd llama a aplicar() al empezar, después de los valores del modo. La física se pone sobre la pelota
#   de la escena; la piel se pinta por código (no hay imágenes que bajar). El tamaño no cambia (0,22 m): lo usan los golpes.
# PARA AGREGAR UNA: otra línea en TIPOS y, si quiere piel propia, su caso en _color(). No es un nodo. No emite señales.
# Depende de: GameManager (pelota).
extends RefCounted

const CLASICA := "Clásica"
## rebote (0 a 1) · gravedad (veces la del modo) · aire (freno en el aire) · frenado (m/s² al rodar).
const TIPOS := {
	"Clásica": {},  # rebote 0,6 · gravedad 1 · aire 0,1 · frenado 1
	"De cuero": {"rebote": 0.5, "gravedad": 1.12, "aire": 0.08, "frenado": 1.5},  # pesada: bota menos y se queda cerca
	"Plástica": {"rebote": 0.72, "gravedad": 0.9, "aire": 0.25, "frenado": 0.7},  # la de $1.000: liviana y saltona
	"De playa": {"rebote": 0.78, "gravedad": 0.7, "aire": 0.45, "frenado": 0.6},  # flota
}


static func aplicar(pelota: RigidBody3D) -> void:
	var tipo: Dictionary = TIPOS.get(GameManager.pelota, {})
	if tipo.is_empty():
		return
	var rebote: PhysicsMaterial = pelota.physics_material_override.duplicate()  # copia: no cambia la de la escena
	rebote.bounce = tipo.rebote
	pelota.physics_material_override = rebote
	pelota.gravity_scale *= tipo.gravedad
	pelota.linear_damp = tipo.aire
	pelota.frenado_rodando = tipo.frenado
	(pelota.get_node("MeshInstance3D") as MeshInstance3D).material_override = piel(GameManager.pelota)


## El material de una pelota, pintado por código.
static func piel(nombre: String) -> StandardMaterial3D:
	var imagen := Image.create(256, 128, true, Image.FORMAT_RGB8)
	for y in 128:
		for x in 256:
			var vuelta := TAU * (x + 0.5) / 256.0
			var alto := PI * (y + 0.5) / 128.0
			imagen.set_pixel(x, y, _color(nombre, Vector3(sin(vuelta) * sin(alto), cos(alto), cos(vuelta) * sin(alto)), vuelta))
	imagen.generate_mipmaps()
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(imagen)
	material.roughness = 0.7 if nombre == "De cuero" else 0.3
	return material


static func _color(nombre: String, punto: Vector3, vuelta: float) -> Color:
	match nombre:
		"De cuero":  # blanca con 12 manchas negras, como las de antes
			var cerca := 0.0
			var oro := (1.0 + sqrt(5.0)) / 2.0
			for a in [-1.0, 1.0]:
				for b in [-oro, oro]:
					for v in [Vector3(0, a, b), Vector3(a, b, 0), Vector3(b, 0, a)]:
						cerca = maxf(cerca, punto.dot(v.normalized()))
			return Color(0.06, 0.06, 0.07) if cerca > 0.93 else Color(0.9, 0.88, 0.82)
		"Plástica":  # celeste con dos franjas blancas
			return Color(0.95, 0.95, 0.95) if absf(absf(punto.y) - 0.35) < 0.09 else Color(0.1, 0.55, 0.95)
		"De playa":  # gajos de colores
			if absf(punto.y) > 0.96:
				return Color.WHITE
			return [Color(0.95, 0.2, 0.2), Color.WHITE, Color(1.0, 0.8, 0.1), Color.WHITE, Color(0.15, 0.5, 0.95), Color.WHITE][int(vuelta / TAU * 6.0) % 6]
	return Color(0.85, 0.1, 0.08)
