class_name MatchConfig
extends Resource
## Configuración de una partida: reglas + participantes. Se valida antes de jugar.

@export var rules: RuleSet
@export var participants: Array[ParticipantSlot] = []
## Índice del primer arquero; -1 = se sortea entre los controlados por IA.
@export var first_keeper := -1
## Límites PROVISIONALES (se fijan en la Fase 2 con pruebas de rendimiento y cámara).
@export var min_participants := 3
@export var max_participants := 8


## Devuelve una lista de problemas en palabras simples. Vacía = todo bien.
func validate(available_devices: int) -> Array[String]:
	var errors: Array[String] = []
	var n := participants.size()
	if rules == null:
		errors.append("Falta elegir las reglas.")
	if n < min_participants:
		errors.append("Faltan jugadores: hay %d y el mínimo es %d (1 arquero + 2 de campo)." % [n, min_participants])
	if n > max_participants:
		errors.append("Sobran jugadores: hay %d y el máximo es %d." % [n, max_participants])
	var humans := 0
	var used := {}
	for s in participants:
		if s == null or s.character == null:
			errors.append("Hay un participante sin personaje.")
			continue
		if s.control == ParticipantSlot.ControlType.HUMAN:
			humans += 1
			if used.has(s.input_slot):
				errors.append("Dos humanos usan el mismo control (%d)." % s.input_slot)
			used[s.input_slot] = true
	if humans > available_devices:
		errors.append("Faltan controles: hay %d humanos y %d dispositivos." % [humans, available_devices])
	if first_keeper >= n:
		errors.append("El primer arquero no existe.")
	return errors
