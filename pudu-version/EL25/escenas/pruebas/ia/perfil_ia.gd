# perfil_ia.gd — Cómo juega una IA (jugador y arquero): reacción, errores y decisiones.
# Es un recurso (.tres): hay tres en ia/perfiles/ (torpe, normal, bueno). La IA (control_ia.gd) toma uno al azar
# si no se le asigna. Los errores no son trampas: hacen que llegue mal ubicada y la física hace el resto.
class_name PerfilIA
extends Resource

## Nombre que se muestra junto al del jugador ("PLAYER 2 (IA normal)").
@export var nombre: String = "normal"

@export_group("Jugador")
## Segundos que tarda en reaccionar cuando otro toca la pelota.
@export var tiempo_reaccion: float = 0.25
## Cuánto se equivoca al ubicarse bajo la pelota (m, al azar en cada toque).
@export var error_posicion: float = 0.12
## Probabilidad (0–1) de esperar el punto dulce. Si no, golpea apenas puede (toque peor).
@export_range(0.0, 1.0) var precision: float = 0.7
## Rapidez al caminar (1 = la del jugador).
@export_range(0.3, 1.0) var rapidez: float = 0.9
## Dominadas antes de soltarla (al azar entre mínimo y máximo).
@export var dominadas_min: int = 1
@export var dominadas_max: int = 3
## Remata si está a menos de esta distancia del arco (m); si no, da un pase.
@export var distancia_remate: float = 9.0
## Carga del remate (0–1): más fuerza = más error.
@export_range(0.0, 1.0) var fuerza_remate: float = 0.75
## Cuánto se le corre la puntería hacia los lados del arco (m, al azar).
@export var error_apuntar: float = 1.2

@export_group("Arquero")
## Cuánto sale del arco hacia la pelota (m).
@export var salida_arquero: float = 1.2
## Segundos con la pelota en las manos antes del saque.
@export var espera_saque: float = 1.0
