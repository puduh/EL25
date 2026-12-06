# Registro de mecánicas — pudu-version/EL25

> Se actualiza cada vez que una mecánica entra o cambia de lugar. Ver `docs/ARQUITECTURA_Y_REGLAS_IA.md` §5.
> Estado: ⏳ pendiente · 🔧 en progreso · ✅ terminada (cumple la definición de terminado)

| Mecánica | Escena | Script | Función / señal clave | Estado | Responsable |
|---|---|---|---|---|---|
| Moverse | entities/player/player.tscn | player.gd | `_physics_process` | ⏳ | |
| Pelota física (0,22 m, prueba) | escenas/pruebas/pelota/pelota.tscn | pelota.gd | `golpear()`, `radio()`, `colocar()`; señales `toco_piso`, `golpeada` | 🔧 | Pudú |
| Banco de pruebas de la pelota (60 vs 120 ciclos) | escenas/pruebas/pelota/prueba_rebote.tscn | prueba_rebote.gd | teclas 1 / 2 / 3 | ✅ | Pudú |
| G1 levantar / dominar | entities/player/player.tscn | player.gd | `apply_touch()` en Ball | ⏳ | |
| Dominar (también levanta del piso; cargable: mantener K) (prueba) | escenas/pruebas/jugador/jugador.tscn (Golpes/Dominar) | golpes/golpe_dominar.gd | `intentar()` | 🔧 | Pudú |
| Pase con punto dulce; pie, rodilla, taco o cabeza (prueba) | jugador.tscn (Golpes/Pase) | golpes/golpe_pase.gd + golpe_dirigido.gd | `intentar()` en GolpeDirigido | 🔧 | Pudú |
| Remate con punto dulce; pie, rodilla, taco, cabezazo o volea (prueba) | jugador.tscn (Golpes/Remate) | golpes/golpe_remate.gd + golpe_dirigido.gd | `intentar()` en GolpeDirigido | 🔧 | Pudú |
| Control teclado / mando (P1 `p1_`, P2 `p2_`, P3 `p3_`) | jugador.tscn (Control) | control_teclado_mando.gd | `prefijo`, `mover_segun_camara`; salta las acciones que no existen | 🔧 | Pudú |
| Contador de dominadas y último golpe (arriba a la izquierda) | jugador.tscn (Feedback) | escenas/pruebas/feedback/feedback_dominadas.gd | escucha `golpeo` y `toco_piso` | 🔧 | Pudú |
| Anillo de carga en los pies (verde dominar, azul pase, naranja remate; solo mientras se carga) | jugador.tscn (AnilloCarga) | escenas/pruebas/feedback/anillo_carga.gd + anillo_carga.gdshader | señal `carga_cambio` del Control | 🔧 | Pudú |
| Escenario de prueba: P2 le pasa a P1 a los 2 s (a donde esté en ese momento) | escenas/pruebas/escenarios/escenario_pase.tscn (instancia Testing3d como Nivel) | escenario_pase.gd | `espera`, `altura_pase`, `caer_antes` | 🔧 | Pudú |
| Zonas de toque: pies, taco, rodilla, pecho (solo recibe), frente (cabeza), cabeza (encima), volea | jugador.tscn (Cuerpo/Zonas) | zonas_toque.gd | `zona_de()`, `mostrar_zonas` | 🔧 | Pudú |
| G2 pase | entities/player/player.tscn (KickHitbox) | player.gd | `apply_kick()` en Ball | ⏳ | |
| G3 tiro | entities/player/player.tscn (KickHitbox) | player.gd | `apply_kick()` en Ball | ⏳ | |
| Registro de eventos | entities/ball/ball.tscn | ball.gd | señal `ball_event` | ⏳ | |
| Pies y cuerpo que empujan la pelota; taco; pecho amortigua (prueba) | jugador.tscn (Pies, CuerpoFisico) | jugador.gd + pelota.gd | grupo `"partes_jugador"`, capas 5 y 6; `tipo_de_toque()`; `golpeada(por, "taco"/"pies"/"pecho"/"cuerpo")` | 🔧 | Pudú |
| Faltas de prueba: doble toque, fuera, directo al arquero, quemado → reinicia el nivel y el culpable va al arco con la pelota en las manos (el marcador sigue) | Testing3d.tscn | partida_prueba.gd | aviso "[nombre] AL ARCO" + la razón, `reiniciar_en_falta`, `_reiniciar_nivel()` | 🔧 | Pudú |
| Al arco (cualquier jugador): movimiento libre, toques sin límite, tomarla con las manos (atajar), saque y quemar (20–24) | jugador.tscn (ZonaAtajada) | jugador.gd + zona_atajada.gd + partida_prueba.gd | `al_arco`, `poner_al_arco()`, `atajar()`, `dar_pelota()`, `lanzar()`, señal `atajada` | 🔧 | Pudú |
| Modelo 3D de persona (Quaternius, CC0): pelo/barba, polera y zapatillas de color, animación quieto/trotar/aire (solo visual) | jugador.tscn (Cuerpo/Modelo), Testing3d.tscn (pj2/Modelo), arquero.tscn (Modelo) | escenas/pruebas/jugador/modelo/modelo_persona.gd + polera.gdshader | `cuerpo` (de dónde lee la velocidad), grupo Apariencia | 🔧 | Pudú |
| Marcador del 25 (prueba): puntos por tipo de gol, tramo 20–25, color según cercanía | Testing3d.tscn (lo crea partida_prueba.gd) | escenas/pruebas/partida/marcador_25.gd | `tipo_de_gol()`, señal `llegaron_a_la_meta` | 🔧 | Pudú |
| Movimiento según cámara (prueba) | jugador.tscn (Control) | control_teclado_mando.gd | `_direccion_segun_camara()` | 🔧 | Pudú |
| Detectar gol | entities/goal/goal.tscn | goal.gd | señal `goal_scored` | ⏳ | |
