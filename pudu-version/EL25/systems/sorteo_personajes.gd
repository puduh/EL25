# sorteo_personajes.gd — SORTEO DE PERSONAJES: arma personajes al azar y les pone nombre.
# Reglas (Pudú, 2026-12-09): hombre o mujer al azar; mujer = pelada o moño, nunca barba; hombre = cualquier peinado
# menos moño; colores de polera (sin repetir), piel y pelo al azar.
# Nombres de los personajes que juega la máquina: de NOMBRES_MUJER o NOMBRES_HOMBRE según el cuerpo, sin repetir.
# No es un nodo: se usa como SorteoPersonajes.personajes(4) y SorteoPersonajes.nombres(apariencias) (lo llama GameManager).
# Los valores se cambian aquí mismo (son constantes). Depende de: nada. Señales: ninguna.
class_name SorteoPersonajes
extends RefCounted

const NOMBRES_MUJER := ["Susana", "Marta", "Camila", "Naya"]
const NOMBRES_HOMBRE := ["Kurt", "Dani", "Waton Byron", "Johan", "Mamudio"]
## Peinados permitidos (valores de "pelo" del nodo Modelo).
const PELOS_MUJER := ["pelado", "moño"]
const PELOS_HOMBRE := ["pelado", "corto", "calvo de arriba", "rastas", "mohicano", "cola", "partido", "engominado"]
## Probabilidad (0 a 1) de que un hombre salga con barba.
const PROBABILIDAD_BARBA := 0.4
## Probabilidad (0 a 1) de que salga mujer.
const PROBABILIDAD_MUJER := 0.5
## Mismas listas de colores que la partida custom (ui/personajes_custom), para que allá se vea qué color salió.
const COLORES_POLERA := [
	Color(0.1, 0.3, 0.9), Color(1, 0.5, 0.05), Color(0.1, 0.6, 0.25), Color(0.85, 0.1, 0.12),
	Color(1, 0.85, 0.1), Color(0.5, 0.15, 0.75), Color(0.45, 0.8, 1), Color(0.08, 0.08, 0.08), Color(1, 0.45, 0.7)]
const COLORES_PELO := [
	Color(0.05, 0.04, 0.03), Color(0.25, 0.15, 0.08), Color(0.45, 0.28, 0.12), Color(0.85, 0.7, 0.35),
	Color(0.7, 0.25, 0.08), Color(0.75, 0.75, 0.75)]
const COLORES_PIEL := [Color(1, 1, 1), Color(0.85, 0.7, 0.6), Color(0.7, 0.55, 0.45), Color(0.55, 0.4, 0.3), Color(0.45, 0.32, 0.25)]


## "cuantos" personajes al azar: un diccionario por personaje para GameManager.vestir().
static func personajes(cuantos: int) -> Array:
	var poleras: Array = COLORES_POLERA.duplicate()
	poleras.shuffle()
	var lista := []
	for i in cuantos:
		var mujer: bool = randf() < PROBABILIDAD_MUJER
		lista.append({"mujer": mujer, "pelo": (PELOS_MUJER if mujer else PELOS_HOMBRE).pick_random(),
				"barba": not mujer and randf() < PROBABILIDAD_BARBA, "color_pelo": COLORES_PELO.pick_random(),
				"color_piel": COLORES_PIEL.pick_random(), "camiseta": "propia", "con_polera": true,
				"color_polera": poleras[i % poleras.size()]})
	return lista


## Un nombre por personaje según su cuerpo (mujer u hombre), sin repetir. Mismo orden que "apariencias".
static func nombres(apariencias: Array) -> Array:
	var mujeres: Array = NOMBRES_MUJER.duplicate()
	var hombres: Array = NOMBRES_HOMBRE.duplicate()
	mujeres.shuffle()
	hombres.shuffle()
	var lista := []
	for apariencia in apariencias:
		var bolsa: Array = mujeres if apariencia.get("mujer", false) else hombres
		lista.append(bolsa.pop_back() if not bolsa.is_empty() else "")
	return lista
