# Registro de mecánicas — pudu-version/EL25

> Se actualiza cada vez que una mecánica entra o cambia de lugar. Ver `docs/ARQUITECTURA_Y_REGLAS_IA.md` §5.
> Estado: ⏳ pendiente · 🔧 en progreso · ✅ terminada (cumple la definición de terminado)
> Principios (FLUIDEZ, respetar lo que existe) y cómo se trabaja: `CLAUDE.md` de esta carpeta. Todo es prototipo (`escenas/pruebas/`): se rehace para la versión base.

| Mecánica | Escena | Script | Función / señal clave | Estado | Responsable |
|---|---|---|---|---|---|
| Pelota física (0,22 m, prueba) | escenas/pruebas/pelota/pelota.tscn | pelota.gd | `golpear()`, `radio()`, `colocar()`; señales `toco_piso`, `golpeada` | 🔧 | Pudú |
| Banco de pruebas de la pelota (60 vs 120 ciclos) | escenas/pruebas/pelota/prueba_rebote.tscn | prueba_rebote.gd | teclas 1 / 2 / 3 | ✅ | Pudú |
| Cancha de baby fútbol (16 × 28 m; se juega en la mitad del arco, 16 × 14 m) con rejas, líneas y barrio, texturas CC0 | escenas/pruebas/cancha/cancha_baby.tscn (instancia `Cancha` en Testing3d.tscn) | — (solo escena) + material/*.tres | piso en grupo `"piso"`; muros y pared invisible en la mitad | 🔧 | Pudú |
| Dominar (también levanta del piso: mínimo al pecho, en el punto dulce o cargado sobre la cabeza; cargable: mantener K) (prueba) | escenas/pruebas/jugador/jugador.tscn (Golpes/Dominar) | golpes/golpe_dominar.gd | `intentar()`, `se_puede()`, `altura_desde_piso` (mínimo), `altura_ideal_cabeza` (máximo) | 🔧 | Pudú |
| Pase con punto dulce; pie, rodilla, taco o cabeza (prueba) | jugador.tscn (Golpes/Pase) | golpes/golpe_pase.gd + golpe_dirigido.gd | `intentar()` en GolpeDirigido | 🔧 | Pudú |
| Asistencia de pase (no automática): corrige hacia un compañero de cancha, nunca al arquero | jugador.tscn (Golpes/Pase) | golpes/golpe_pase.gd (`_asistir()`) | `angulo_asistencia`, `fuerza_asistencia` | 🔧 | Pudú |
| Vibración del mando: golpe, toque perfecto, roce, atajada | jugador.tscn (Control) | control_teclado_mando.gd | grupo Vibración del mando | 🔧 | Pudú |
| Botones de mando (P1 = mando 1…) | project.godot (Mapa de entrada) | — | A dominar, X pase, B remate, Y saltar, LT o LB atajar, RT/RB correr | 🔧 | Pudú |
| Globo: mantener pase + apretar dominar = pase alto (también con buffer) | jugador.tscn (Control, Golpes/Pase) | control_teclado_mando.gd (`_globo()`) + golpes/golpe_pase.gd | `variante` "globo", `angulo_globo` | 🔧 | Pudú |
| Espacio para la chilena: saltar de nuevo en el aire (sin golpe todavía) | jugador.tscn | jugador.gd | `saltar()` → `intentar_golpe("Chilena")` si existe `Golpes/Chilena` | ⏳ | Pudú |
| Remate con punto dulce; pie, rodilla, taco, cabezazo o volea (prueba) | jugador.tscn (Golpes/Remate) | golpes/golpe_remate.gd + golpe_dirigido.gd | `intentar()` en GolpeDirigido | 🔧 | Pudú |
| Control teclado / mando (P1 `p1_`, P2 `p2_`, P3 `p3_`) | jugador.tscn (Control) | control_teclado_mando.gd | `prefijo`, `mover_segun_camara`; salta las acciones que no existen |
| Correr con estamina (anillo en los pies): Shift izq. / Shift der. / X o RT; la IA corre si le faltan más de 3 m | jugador.tscn | jugador.gd + control_teclado_mando.gd + ia/control_ia.gd + feedback/anillo_carga.gd | `velocidad_correr`, grupo Estamina, `_gastar_estamina()`, `distancia_correr` | 🔧 | Pudú |
| Giro suave (jugadores e IA) y fijar mirada (mantener Atajar fuera del arco = caminar sin girar, para el taco) | jugador.tscn | jugador.gd + control_teclado_mando.gd | `rapidez_giro`, `mirar_hacia()`, `fijar_mirada` | 🔧 | Pudú |
| Estirada del arquero: salto + lado = tirarse (la IA también) | jugador.tscn | jugador.gd (`_tirarse()`) + ia/control_ia.gd | grupo Estirada, `distancia_estirada` | 🔧 | Pudú |
| Buffer de golpes: apretar antes de que llegue la pelota igual vale (sale apenas entra a la zona) | jugador.tscn (Control) | control_teclado_mando.gd + jugador.gd (`golpe_listo()`) | `buffer` | 🔧 | Pudú |
| Sonido de dominada | jugador.tscn (Feedback) | escenas/pruebas/feedback/feedback_dominadas.gd + dominada.wav | `sonido_dominada`, `volumen` | 🔧 | Pudú |
| Destello en la pelota con toque casi perfecto (≥ 90 %) | jugador.tscn (Destello) | escenas/pruebas/feedback/destello_toque.gd | `desde_calidad`, `destellar()`; escucha `golpeo` | 🔧 | Pudú |
| Contador de dominadas y último golpe (se ven en el panel de debug) | jugador.tscn (Feedback) | escenas/pruebas/feedback/feedback_dominadas.gd (`texto_debug()`) + partida/panel_partida.gd | escucha `golpeo` y `toco_piso`; grupo `"feedback_jugador"` | 🔧 | Pudú |
| Anillo de carga en los pies (verde dominar, azul pase, naranja remate; solo mientras se carga) | jugador.tscn (AnilloCarga) | escenas/pruebas/feedback/anillo_carga.gd + anillo_carga.gdshader | señal `carga_cambio` del Control | 🔧 | Pudú |
| Escenario de prueba: P2 le pasa a P1 a los 2 s (a donde esté en ese momento) | escenas/pruebas/escenarios/escenario_pase.tscn (instancia Testing3d como Nivel) | escenario_pase.gd | `espera`, `altura_pase`, `caer_antes` | 🔧 | Pudú |
| Zonas de toque: pies, taco, rodilla, pecho (solo recibe), frente (cabeza), cabeza (encima), volea | jugador.tscn (Cuerpo/Zonas) | zonas_toque.gd | `zona_de()`, `mostrar_zonas` | 🔧 | Pudú |
| Pies y cuerpo que empujan la pelota; taco; pecho amortigua (prueba) | jugador.tscn (Pies, CuerpoFisico) | jugador.gd + pelota.gd | grupo `"partes_jugador"`, capas 5 y 6; `tipo_de_toque()`; `golpeada(por, "taco"/"pies"/"pecho"/"cuerpo")` | 🔧 | Pudú |
| Faltas de prueba: doble toque, fuera, directo al arquero, quemado → reinicia el nivel y el culpable va al arco con la pelota en las manos (el marcador sigue) | Testing3d.tscn (Arbitro) | escenas/pruebas/partida/arbitro_25.gd | señales `falta`, `gol`, `toque`, `evento`; aviso "[nombre] AL ARCO" + la razón, `reiniciar_en_falta`, `_reiniciar_nivel()` | 🔧 | Pudú |
| Al arco (cualquier jugador): movimiento libre, toques sin límite, tomarla con las manos (atajar), saque y quemar (20–24) | jugador.tscn (ZonaAtajada) | jugador.gd + zona_atajada.gd + partida_prueba.gd | `al_arco`, `poner_al_arco()`, `atajar()`, `dar_pelota()`, `lanzar()`, señal `atajada` (reglas en arbitro_25.gd) | 🔧 | Pudú |
| Modelo 3D de persona (Quaternius, CC0): pelo/barba, polera y zapatillas de color, animación quieto/trotar/aire (solo visual) | jugador.tscn (Cuerpo/Modelo) | escenas/pruebas/jugador/modelo/modelo_persona.gd + polera.gdshader | `cuerpo` (de dónde lee la velocidad), grupo Apariencia | 🔧 | Pudú |
| Gestos del modelo: patadas (dominar, pase, remate con carga, volea, rodilla, taco), cabezazo, pecho, brazos con la pelota; saque/quemar = OverhandThrow, manotazo del arquero = Punch_Jab (solo visual) | jugador.tscn (Cuerpo/Modelo, lo crea en el esqueleto) | escenas/pruebas/jugador/modelo/gestos_modelo.gd + modelo_persona.gd | `hacer(gesto, derecha, fuerza)`, `peso_brazos`; escucha `golpeo` y `golpeada` | 🔧 | Pudú |
| Ayudas visuales (debug) prender/apagar todas juntas | Testing3d.tscn (raíz) | escenas/pruebas/partida/partida_prueba.gd + panel_partida.gd | casilla `mostrar_ayudas`, tecla Retroceso, grupo `"ayudas_visuales"` | 🔧 | Pudú |
| Cambiar de cámara (7 cámaras: 1A, 3.ª persona, 4, 3, diagonal, lateral TV y cenital) | Testing3d.tscn (raíz) | escenas/pruebas/partida/partida_prueba.gd | `siguiente_camara()`; tecla `tecla_camara` (F2), botón `boton_camara` (Select) | 🔧 | Pudú |
| Puntos del 25 (prueba): por tipo de gol, tramo 20–25 | Testing3d.tscn (Puntos) | escenas/pruebas/partida/puntos_25.gd | `tipo_de_gol()`, `en_tramo_final()`, señales `puntos_cambiaron`, `llegaron_a_la_meta` | 🔧 | Pudú |
| Marcador del 25 en pantalla: número con color según cercanía, aviso de gol, aviso de falta | Testing3d.tscn (Marcador) | escenas/pruebas/partida/marcador_25.gd | escucha a Puntos y Arbitro | 🔧 | Pudú |
| Movimiento según cámara (prueba) | jugador.tscn (Control) | control_teclado_mando.gd | `_direccion_segun_camara()` | 🔧 | Pudú |
| Mirar en primera y tercera persona (cámara 1A y Camara3aPersona): stick derecho o mouse | jugador.tscn (Control) | control_teclado_mando.gd | `_mirar()`, `_girar_camara()`; grupo Mirar en primera persona | 🔧 | Pudú |
| IA de jugador: va a donde caerá la pelota, levanta, domina, recibe, pasa o remata; evita el doble toque | jugador.tscn (IA); activa en pj2 y pj3 de Testing3d | escenas/pruebas/ia/control_ia.gd | `activa` / `activar()`, `perfil`; aprieta lo mismo que el teclado (`intentar_golpe`, `saltar`, `atajar`) | 🔧 | Pudú |
| IA de arquero: se ubica entre la pelota y el arco, ataja, saca o quema | jugador.tscn (IA) | escenas/pruebas/ia/control_ia.gd | `_jugar_arquero()`, `distancia_linea`, `cobertura`, `distancia_atajar` | 🔧 | Pudú |
| Perfiles de IA (torpe, normal, bueno), al azar si no se elige | escenas/pruebas/ia/perfiles/*.tres | escenas/pruebas/ia/perfil_ia.gd | reacción, error, precisión, dominadas, remate, salida del arquero | 🔧 | Pudú |
