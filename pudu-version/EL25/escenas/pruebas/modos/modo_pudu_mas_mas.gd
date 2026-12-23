# modo_pudu_mas_mas.gd — MODO "Pudú++" (pedido de Pudú 2026-12-14; reemplaza al Pudú+): la física de siempre, con otros
# valores, para rescatar la ESENCIA DE PINBALL del juego de Kurt (rápido, de un toque) con controles más regulados.
#   · Más fácil pegarle: zonas de toque más grandes, punto dulce más grande, más "buffer" y levantar con la pelota cerca.
#   · Pases de UN toque: sin cargar ya sale casi con toda la fuerza, muy asistido al compañero y casi sin error.
#   · Dominar ÉPICO: la pelota sube mucho más alto y la levantada llega sobre la cabeza.
#   · CON UNA DOMINADA basta para la chilena (Cargas: máximo 1), y la chilena es espectacular: más fuerte, más fácil
#     de conectar y muy asistida a la esquina.
#   · Jugadores y pelota más rápidos (correr, girar, patadas, y la pelota cae más rápido: menos flote, más pinball).
#   · Físicas más reguladas: mucho menos azar (desvíos, error por carga y variación de las dominadas).
#   · Fulgor de volea o carga máxima (remate naranja, pase azul, chilena rosa).
#   · (2026-12-14) Buffer de dominar más corto, apuntar cargando (te mueves poco), más asistencia, y GLOBO con
#     parábola súper exagerada al compañero apuntado o sobre el arquero, con silbido de "flotar".
#   · (2026-12-14, 2.ª tanda) Chilena más PRECISA de conectar (zona y ventana chicas) pero con asistencia total; pase y
#     remate de pecho y volea (más fácil en el aire); remate asistido a la ESQUINA; el arquero al tirarse llega a las
#     esquinas y solo rechaza (adivinar), atajar es apretar justo.
# CÓMO FUNCIONA: el Clásico no se toca. Si GameManager.modo es "Pudú++", jugador.gd (al entrar a la escena) y
#   pelota.gd (al empezar) llaman a aplicar(), que les pone los valores de abajo. Para ajustar el Pudú++ se cambian
#   AQUÍ (al lado, entre paréntesis, el valor del Clásico). Para quitar el modo: borrar esta carpeta y la fila "Modo" del menú.
# MODO "+turbo" (equipo, 2026-12-16; 2026-12-23): los valores del Pudú++ y ENCIMA los de TURBO_JUGADOR y TURBO_PELOTA: todo
#   más rápido (correr, estamina larga, remates y pases más fuertes, la pelota cae antes). Se ajusta en esas dos tablas.
# No es un nodo. Depende de: GameManager (modo). Señales: ninguna.
extends RefCounted

const NOMBRE := "Pudú++"

## Nodo del jugador ("." = el jugador) → {perilla: valor}.
const JUGADOR := {
	".": {
		"velocidad": 4.5,  # (3) caminar
		"velocidad_correr": 7.5,  # (5,5) correr: como el sprint de Kurt
		"segundos_correr": 2.0,  # (1,33) estamina
		"rapidez_giro": 1080.0,  # (720)
		"fuerza_estirada": 4.4,  # (3,5) al tirarse se desliza ~2,6 m: con las manos llega a la esquina del arco de 5 m
		"salto_estirada": 2.4,  # (2)
		"estirada_ataja_sola": false,  # (true) al tirarse la rechaza: adivinar la esquina; atajar = apretar justo
	},
	"Cuerpo/Zonas": {
		"alcance": 1.15,  # (0,9) más fácil pegarle
		"angulo_zona": 95.0,  # (80)
		"alcance_volea": 1.9,  # (1,3) más fácil pegarle en el aire
		"altura_max_volea": 1.1,  # (0,9)
		"alcance_frente": 0.9,  # (0,6) cabezazo
		"altura_max_cabeza": 2.5,  # (2,3)
	},
	"Control": {
		"buffer": 0.55,  # (0,4) apretar antes de tiempo
		"buffer_dominar": 0.3,  # (−1 = el de arriba) dominar espera menos (pedido 2026-12-14)
		"rapidez_al_cargar": 0.35,  # (1) cargando pase o remate: te mueves poco y apuntas girando
	},
	"Cargas": {
		"maximo": 1,  # (3) una dominada basta para la chilena
	},
	"Golpes/Dominar": {
		"radio_levantar": 1.4,  # (0 = apagado) levantar con la pelota cerca, en cualquier lado
		"altura_desde_piso": 2.0,  # (1,3) la levantada llega sobre la cabeza
		"altura_dominar": 1.2,  # (0,7) dominadas épicas: más altas
		"altura_cargada": 1.8,  # (1,3)
		"tolerancia_distancia": 0.8,  # (0,6)
		"tolerancia_altura": 0.6,  # (0,45)
		"variacion_altura": 0.2,  # (0,5) menos azar
		"desvio_maximo": 0.35,  # (0,8)
	},
	"Golpes/Pase": {
		"rapidez_pase": 15.0,  # (10,5)
		"rapidez_pase_cabeza": 12.0,  # (9,5)
		"fuerza_sin_carga": 0.95,  # (0,65) un toque = casi toda la fuerza
		"angulo_asistencia": 75.0,  # (35)
		"fuerza_asistencia": 1.0,  # (0,85)
		"tolerancia_distancia": 0.4,  # (0,25)
		"tolerancia_altura": 0.5,  # (0,35)
		"fuerza_minima": 0.9,  # (0,75)
		"desvio_maximo": 12.0,  # (40)
		"error_carga": 3.0,  # (12)
		"globo_apuntado": true,  # (false) el globo va al compañero apuntado o sobre el arquero, con silbido
		"altura_globo": 6.5,  # (3,3) parábola SÚPER exagerada
		"angulo_globo": 50.0,  # (45) a cuántos grados de donde apuntas busca al compañero o el arco
		"fondo_globo_arco": 0.3,  # (0,6) cae justo pasada la línea del arco
		"acepta_en_el_aire": true,  # (false) pase de pecho y de volea
		"distancia_recepcion": 1.4,  # (0) el globo baja delante del compañero...
		"altura_recepcion": 0.6,  # (0) ...a la altura de volea: listo para rematar o pasar
	},
	"Golpes/Remate": {
		"rapidez_remate": 26.0,  # (21)
		"rapidez_volea": 27.0,  # (22)
		"rapidez_cabezazo": 15.0,  # (12,5)
		"fuerza_en_el_aire": 1.15,  # (1) remate levantado más rápido
		"angulo_asistencia_frente": 80.0,  # (25)
		"hacia_la_esquina": 0.85,  # (0 = al centro) la asistencia apunta a la esquina, nunca al lado del arquero
		"acepta_en_el_aire": true,  # (false) remate de pecho y volea más lejos
		"fuerza_asistencia_frente": 1.0,  # (0,35)
		"angulo_asistencia_taco": 90.0,  # (75)
		"fuerza_asistencia_taco": 1.0,  # (0,9)
		"tolerancia_distancia": 0.4,  # (0,25)
		"tolerancia_altura": 0.5,  # (0,35)
		"fuerza_minima": 0.9,  # (0,75)
		"desvio_maximo": 5.0,  # (40) casi sin azar: no se desvía hacia el arquero
		"error_carga": 2.0,  # (12)
	},
	"Golpes/Chilena": {
		"rapidez_chilena": 24.0,  # (17) espectacular
		"fuerza_minima": 0.9,  # (0,7)
		"desvio_maximo": 15.0,  # (32)
		"alcance": 1.0,  # (1,3) hay que ser preciso para conectarla
		"tolerancia_distancia": 0.5,  # (0,6)
		"tolerancia_altura": 0.5,  # (0,6)
		"altura_minima": 1.2,  # (0,9) la pelota tiene que estar bien sobre la cabeza
		"patada_desde": 0.74,  # (0,66) ventana de la patada más corta: timing más preciso
		"patada_hasta": 1.04,  # (1,2)
		"angulo_asistencia": 75.0,  # (40)
		"fuerza_asistencia": 1.0,  # (0,6) cuando conecta, va asistida a la esquina
	},
}

## Nodo de la pelota ("." = la pelota) → {perilla: valor}.
const PELOTA := {
	".": {
		"gravity_scale": 1.3,  # (1) cae más rápido: menos flote, más pinball (los golpes lo toman en cuenta)
	},
	"Fulgor": {
		"volea_o_carga_maxima": true,  # (false) remate y pase brillan de volea o con carga máxima
	},
}


const TURBO := "+turbo"
## +turbo: solo lo que cambia respecto del Pudú++ (entre paréntesis, el valor del Pudú++).
const TURBO_JUGADOR := {
	".": {
		"velocidad": 5.5,  # (4,5)
		"velocidad_correr": 9.5,  # (7,5)
		"segundos_correr": 4.0,  # (2)
		"rapidez_giro": 1440.0,  # (1080)
	},
	"Cuerpo/Zonas": {
		"alcance": 1.25,  # (1,15) todo va más rápido: un poco más fácil de alcanzar
	},
	"Golpes/Pase": {
		"rapidez_pase": 18.0,  # (15)
		"rapidez_pase_cabeza": 14.0,  # (12)
	},
	"Golpes/Remate": {
		"rapidez_remate": 31.0,  # (26)
		"rapidez_volea": 32.0,  # (27)
		"rapidez_cabezazo": 18.0,  # (15)
	},
	"Golpes/Chilena": {
		"rapidez_chilena": 28.0,  # (24)
	},
}
const TURBO_PELOTA := {
	".": {
		"gravity_scale": 1.55,  # (1,3)
	},
}


## Le pone los valores del Pudú++ a "raiz" (un jugador con JUGADOR o la pelota con PELOTA), si ese es el modo elegido.
static func aplicar(raiz: Node, tabla: Dictionary) -> void:
	if GameManager.modo == NOMBRE or GameManager.modo == TURBO:
		_poner(raiz, tabla)
	if GameManager.modo == TURBO:
		_poner(raiz, TURBO_PELOTA if tabla == PELOTA else TURBO_JUGADOR)


static func _poner(raiz: Node, tabla: Dictionary) -> void:
	for ruta: String in tabla:
		var nodo := raiz.get_node_or_null(ruta)
		if nodo == null:
			continue
		for perilla: String in tabla[ruta]:
			if perilla in nodo:
				nodo.set(perilla, tabla[ruta][perilla])
