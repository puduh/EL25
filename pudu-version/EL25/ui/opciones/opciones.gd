# opciones.gd — OPCIONES: pestañas Sonido (general, música, efectos), Video (tamaño de ventana, pantalla completa,
# calidad) y Controles (escena aparte: controles.tscn). Cada cambio se nota al tiro (GameManager lo aplica) y
# se GUARDA al volver (user://opciones.cfg), así queda igual la próxima vez que se abra el juego.
# Se abre ENCIMA del menú inicial o de la pausa. Volver, Esc o B del mando la cierran.
# Depende de: GameManager (autoload). Señales: cerrado.
extends Control

signal cerrado

const NOMBRES_CALIDAD := ["Baja", "Media", "Alta"]


func _ready() -> void:
	for bus in [["General", "Master"], ["Musica", "Musica"], ["Efectos", "Efectos"]]:
		var barra: HSlider = get_node("%" + bus[0])
		barra.value = GameManager.volumen[bus[1]]
		barra.value_changed.connect(func(valor): GameManager.cambiar_volumen(bus[1], valor))
	for tamano in GameManager.RESOLUCIONES:
		%Resolucion.add_item("%d × %d" % [tamano.x, tamano.y])
	for nombre in NOMBRES_CALIDAD:
		%Calidad.add_item(nombre)
	%Resolucion.selected = GameManager.resolucion
	%PantallaCompleta.button_pressed = GameManager.pantalla_completa
	%PantallaCompleta.text = "Sí" if GameManager.pantalla_completa else "No"
	%Resolucion.disabled = GameManager.pantalla_completa
	%Calidad.selected = GameManager.calidad
	%Resolucion.item_selected.connect(func(_i): _cambiar_video())
	%PantallaCompleta.toggled.connect(func(_si): _cambiar_video())
	%Calidad.item_selected.connect(func(_i): _cambiar_video())
	%Volver.pressed.connect(_cerrar)
	%General.grab_focus()


func _cambiar_video() -> void:
	%Resolucion.disabled = %PantallaCompleta.button_pressed  # en pantalla completa manda el monitor
	%PantallaCompleta.text = "Sí" if %PantallaCompleta.button_pressed else "No"
	GameManager.cambiar_video(%Resolucion.selected, %PantallaCompleta.button_pressed, %Calidad.selected)


func _unhandled_input(evento: InputEvent) -> void:
	if evento.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_cerrar()


func _cerrar() -> void:
	GameManager.guardar()
	cerrado.emit()
