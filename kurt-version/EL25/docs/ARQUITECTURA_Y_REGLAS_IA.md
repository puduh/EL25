# Arquitectura y reglas de trabajo con IA — 25 Street Soccer (v0.1)

> Objetivo: que el proyecto siga siendo legible aunque casi todo el código lo escriba una IA.
> Principio rector: **el equipo es dueño del mapa; la IA solo escribe dentro del mapa.**

---

## 1. Versión del motor
- Todos usan **la misma versión exacta de Godot 4.x** (⏳ confirmar cuál, ej. 4.3 / 4.4). Mezclar versiones corrompe escenas.

## 2. Estructura de carpetas (por entidad, no por tipo de archivo)
```
res://
├── main/                 # Escena principal y arranque
│   ├── main.tscn
│   └── main.gd
├── entities/             # Cada "cosa" del juego vive en su carpeta con TODO lo suyo
│   ├── player/
│   │   ├── player.tscn
│   │   ├── player.gd
│   │   └── sprites/      # (Fase 4)
│   ├── ball/
│   │   ├── ball.tscn
│   │   └── ball.gd
│   └── goal/
│       ├── goal.tscn
│       └── goal.gd
├── levels/               # Canchas / escenarios
│   └── street_01/
│       └── street_01.tscn
├── systems/              # Lógica global (puntaje, reglas, rondas)
│   └── game_manager.gd   # ÚNICO autoload por ahora
├── ui/                   # HUD, menús
├── data/                 # Valores de ajuste (.tres) — aquí tunea Kurt sin tocar lógica
└── docs/                 # Copia de estos .md
```
Regla: **si buscas algo de la pelota, todo está en `entities/ball/`.** Nada de carpetas "scripts/" genéricas.

## 3. Convenciones de nombres
| Qué | Formato | Ejemplo |
|---|---|---|
| Archivos y carpetas | snake_case | `player.gd`, `street_01.tscn` |
| Nodos en el árbol | PascalCase | `KickHitbox`, `HeadHitbox` |
| Clases | `class_name` PascalCase | `class_name Ball` |
| Variables y funciones | snake_case | `kick_force`, `apply_kick()` |
| Constantes | MAYÚSCULAS | `MAX_SPEED` |
| Señales | pasado | `goal_scored`, `ball_touched` |
| Acciones de input | `pN_accion` | `p1_left`, `p1_kick`, `p2_jump` |

## 4. Reglas de arquitectura (no negociables)
1. **Una escena = una cosa.** Su script raíz se llama igual y vive en la misma carpeta.
2. **Llamadas hacia abajo, señales hacia arriba.** Un padre puede llamar funciones de sus hijos; un hijo avisa al padre con señales. Nunca `get_node("../../Algo")`.
3. **Sin números mágicos.** Velocidades, fuerzas, rebotes → `@export var` o recurso en `data/`. Así se ajusta el game feel sin tocar código.
4. **Un solo autoload** (`GameManager`) hasta que se justifique otro por escrito.
5. **Scripts cortos:** si un script pasa ~150 líneas, se divide antes de seguir.
6. **Grupos para identificar cosas:** la pelota está en el grupo `"ball"`, jugadores en `"players"`. No se compara por nombre de nodo.
7. **Comentario de cabecera obligatorio** en cada script: qué hace, de qué depende, qué señales emite.
8. **La IA no crea archivos, carpetas ni autoloads fuera de lo pedido.** Si cree que hacen falta, lo propone y nosotros decidimos.

## 5. Registro de mecánicas (`MECANICAS.md` en el repo)
| Mecánica | Escena | Script | Función / señal clave | Estado | Responsable |
|---|---|---|---|---|---|
| Moverse | entities/player/player.tscn | player.gd | `_physics_process` | ⏳ | |
| Saltar | entities/player/player.tscn | player.gd | `_physics_process` | ⏳ | |
| Pelota física | entities/ball/ball.tscn | ball.gd | — | ⏳ | |
| Patear | entities/player/player.tscn (KickHitbox) | player.gd | `apply_kick()` en Ball | ⏳ | |
| Cabecear | entities/player/player.tscn (HeadHitbox) | player.gd | `apply_header()` en Ball | ⏳ | |
| Detectar gol | entities/goal/goal.tscn | goal.gd | señal `goal_scored` | ⏳ | |
| Tipo de gol | entities/ball/ball.tscn | ball.gd | `last_touch_type` | ⏳ | |
Se actualiza **cada vez** que una mecánica entra o cambia de lugar.

## 6. Plantilla de prompt para la IA (usar SIEMPRE)
```
CONTEXTO: Proyecto Godot [versión], juego 2D lateral de fútbol callejero.
Sigue ARQUITECTURA_Y_REGLAS_IA.md (pego las secciones 2-4 abajo).
ÁRBOL ACTUAL DE LA ESCENA: [pegar]
ARCHIVOS QUE PUEDES MODIFICAR: [uno o dos, ruta exacta]
ARCHIVOS QUE NO PUEDES TOCAR: todos los demás
TAREA (UNA sola mecánica): [...]
CRITERIO DE ÉXITO: [qué debo ver al apretar F5]
ENTREGA: archivo completo comentado + lista de nodos a crear y dónde
en el árbol + valores @export sugeridos. No inventes autoloads ni carpetas.
```

## 7. Git (mínimo desde ya)
- Repo con `.gitignore` de Godot (ignorar `.godot/`).
- Rama `main` = siempre abre y corre. Ramas de trabajo: `kurt/...`, `coord/...`, `daniel/...`.
- **Un commit por mecánica que funciona**, mensaje: `feat(ball): rebote contra paredes`.
- Si la IA rompe algo: volver al último commit, no "parchar sobre el parche".

## 8. Prototipos exploratorios (spikes)
- Una versión hecha rápido para probar sensaciones (ej. la de Kurt) es **un spike**: sirve para aprender qué se siente bien.
- Un spike **no se fusiona a `main` tal cual.** Lo que funcionó se re-implementa siguiendo estas reglas, o se adapta hasta cumplirlas, y se registra en `MECANICAS.md`.
- Lo valioso del spike se anota: valores de física, controles, qué fue divertido.

## 9. Definición de "terminado" para una mecánica
- [ ] Funciona al apretar F5 sin errores en consola.
- [ ] Respeta la estructura de carpetas y nombres.
- [ ] Valores ajustables están en `@export`.
- [ ] Script con comentario de cabecera.
- [ ] Registrada en `MECANICAS.md`.
- [ ] Commit hecho.
