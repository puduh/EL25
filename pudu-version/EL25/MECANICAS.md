# Registro de mecánicas — pudu-version/EL25

> Se actualiza cada vez que una mecánica entra o cambia de lugar. Ver `docs/ARQUITECTURA_Y_REGLAS_IA.md` §5.
> Estado: ⏳ pendiente · 🔧 en progreso · ✅ terminada (cumple la definición de terminado)

| Mecánica | Escena | Script | Función / señal clave | Estado | Responsable |
|---|---|---|---|---|---|
| Moverse | entities/player/player.tscn | player.gd | `_physics_process` | ⏳ | |
| Pelota física (0,22 m, prueba) | escenas/pruebas/pelota/pelota.tscn | pelota.gd | `golpear()`, `radio()`, `colocar()`; señales `toco_piso`, `golpeada` | 🔧 | Pudú |
| Banco de pruebas de la pelota (60 vs 120 ciclos) | escenas/pruebas/pelota/prueba_rebote.tscn | prueba_rebote.gd | teclas 1 / 2 / 3 | ✅ | Pudú |
| G1 levantar / dominar | entities/player/player.tscn | player.gd | `apply_touch()` en Ball | ⏳ | |
| G2 pase | entities/player/player.tscn (KickHitbox) | player.gd | `apply_kick()` en Ball | ⏳ | |
| G3 tiro | entities/player/player.tscn (KickHitbox) | player.gd | `apply_kick()` en Ball | ⏳ | |
| Registro de eventos | entities/ball/ball.tscn | ball.gd | señal `ball_event` | ⏳ | |
| Pies que empujan la pelota (prueba) | escenas/pruebas/pj/pj.tscn (nodo Pies) | pj.gd + pelota.gd | grupo `"pies"`, capa 5; `golpeada(por, "pies")` | 🔧 | Pudú |
| Faltas de prueba: doble toque, fuera, directo al arquero | Testing3d.tscn | partida_prueba.gd | aviso "PLAYER 1 AL ARCO" | 🔧 | Pudú |
| Movimiento según cámara (prueba) | escenas/pruebas/pj/pj.tscn | pj.gd | `_direccion_segun_camara()` | 🔧 | Pudú |
| Detectar gol | entities/goal/goal.tscn | goal.gd | señal `goal_scored` | ⏳ | |
