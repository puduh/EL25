# Registro de mecánicas — daniel-version/EL25

> Se actualiza cada vez que una mecánica entra o cambia de lugar. Ver `docs/ARQUITECTURA_Y_REGLAS_IA.md` §5.
> Estado: ⏳ pendiente · 🔧 en progreso · ✅ terminada (cumple la definición de terminado)

| Mecánica | Escena | Script | Función / señal clave | Estado | Responsable |
|---|---|---|---|---|---|
| Moverse | entities/player/player.tscn | player.gd | `_physics_process` | ⏳ | |
| Pelota física | entities/ball/ball.tscn | ball.gd | — | ⏳ | |
| G1 levantar / dominar | entities/player/player.tscn | player.gd | `apply_touch()` en Ball | ⏳ | |
| G2 pase | entities/player/player.tscn (KickHitbox) | player.gd | `apply_kick()` en Ball | ⏳ | |
| G3 tiro | entities/player/player.tscn (KickHitbox) | player.gd | `apply_kick()` en Ball | ⏳ | |
| Registro de eventos | entities/ball/ball.tscn | ball.gd | señal `ball_event` | ⏳ | |
| Detectar gol | entities/goal/goal.tscn | goal.gd | señal `goal_scored` | ⏳ | |
