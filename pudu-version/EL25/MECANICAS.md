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
| Control teclado / mando | jugador.tscn (Control) | control_teclado_mando.gd | `prefijo`, `mover_segun_camara` | 🔧 | Pudú |
| Contador de dominadas (feedback) | jugador.tscn (Feedback) | escenas/pruebas/feedback/feedback_dominadas.gd | escucha `golpeo` y `toco_piso` | 🔧 | Pudú |
| Zonas de toque: pies, taco, rodilla, pecho (solo recibe), frente (cabeza), cabeza (encima), volea | jugador.tscn (Cuerpo/Zonas) | zonas_toque.gd | `zona_de()`, `mostrar_zonas` | 🔧 | Pudú |
| G2 pase | entities/player/player.tscn (KickHitbox) | player.gd | `apply_kick()` en Ball | ⏳ | |
| G3 tiro | entities/player/player.tscn (KickHitbox) | player.gd | `apply_kick()` en Ball | ⏳ | |
| Registro de eventos | entities/ball/ball.tscn | ball.gd | señal `ball_event` | ⏳ | |
| Pies y cuerpo que empujan la pelota; taco; pecho amortigua (prueba) | jugador.tscn (Pies, CuerpoFisico) | jugador.gd + pelota.gd | grupo `"partes_jugador"`, capas 5 y 6; `tipo_de_toque()`; `golpeada(por, "taco"/"pies"/"pecho"/"cuerpo")` | 🔧 | Pudú |
| Faltas de prueba: doble toque, fuera, directo al arquero | Testing3d.tscn | partida_prueba.gd | aviso "PLAYER 1 AL ARCO", `reiniciar_en_falta`, aviso "¡TACO!" | 🔧 | Pudú |
| Movimiento según cámara (prueba) | jugador.tscn (Control) | control_teclado_mando.gd | `_direccion_segun_camara()` | 🔧 | Pudú |
| Detectar gol | entities/goal/goal.tscn | goal.gd | señal `goal_scored` | ⏳ | |
