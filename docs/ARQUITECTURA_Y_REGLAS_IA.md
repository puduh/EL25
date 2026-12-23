# Arquitectura y reglas de trabajo con IA — 25 Street Soccer (v0.4)

> Objetivo: que el proyecto siga siendo legible aunque casi todo el código lo escriba una IA.
> Principio rector: **el equipo es dueño del mapa; la IA solo escribe dentro del mapa.**
> Resumen para la IA: `CLAUDE.md` en la raíz del repo (se carga solo en Claude Code). Índice de documentos: `README.md`.
> Cambios v0.4: estructura real del repo `EL25` (proyecto Godot en `<versión>/EL25/`), GitHub Desktop como herramienta, regla de no editar la misma escena a la vez.

---

## 0. Estándar del equipo: libre para prototipar, reglas para la base
- **Prototipos (spikes):** cada uno trabaja como quiera, con la IA que quiera. Sirven para descubrir qué se siente bien.
- **Versión base (la que llega a `main`):** cumple este documento.
- **Quién hace cumplir las reglas:**
  1. La IA, automáticamente, gracias a `CLAUDE.md`.
  2. El checklist de "terminado" (sección 9) y el de los Pull Requests (`.github/pull_request_template.md`).
  3. Revisión cruzada: antes de que algo entre a la base, otro integrante lo mira (idealmente Daniel, que es el que más lee código).

## 1. Versión del motor
- Todos usan **Godot 4.7.2 stable**. Renderer GL Compatibility, física 3D Jolt. Mezclar versiones corrompe escenas.

## 2. Estructura de carpetas (por entidad, no por tipo de archivo)
Cada versión del repo tiene su proyecto Godot en una subcarpeta `EL25/`: `pudu-version/EL25/`, `kurt-version/EL25/`, `daniel-version/EL25/`. Dentro de cada una (`res://`):
```
res://
├── main/                 # Escena principal y arranque
│   ├── main.tscn
│   └── main.gd
├── entities/             # Cada "cosa" del juego vive en su carpeta con TODO lo suyo
│   ├── player/
│   │   ├── player.tscn
│   │   ├── player.gd
│   │   └── models/       # modelos o sprites (más adelante)
│   ├── ball/
│   │   ├── ball.tscn
│   │   └── ball.gd
│   ├── goal/
│   │   ├── goal.tscn
│   │   └── goal.gd
│   └── camera_rig/       # ver ANALISIS_CAMARA.md
├── levels/               # Canchas / escenarios
│   └── street_01/
│       └── street_01.tscn
├── systems/              # Lógica global (puntaje, reglas, rondas)
│   └── game_manager.gd   # ÚNICO autoload por ahora
├── ui/                   # HUD, menús
├── data/                 # Valores de ajuste (.tres) — aquí se tunea el game feel sin tocar lógica
├── MECANICAS.md          # Registro de mecánicas de esta versión
└── CLAUDE.md             # Notas del estado de esta versión (escena, nodos)
```
Regla: **si buscas algo de la pelota, todo está en `entities/ball/`.** Nada de carpetas "scripts/" genéricas.
Los documentos **no** se copian dentro de las versiones: viven solo en `docs/` de la raíz.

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

## 4. Reglas de arquitectura (no negociables en la base)
1. **Una escena = una cosa.** Su script raíz se llama igual y vive en la misma carpeta.
2. **Llamadas hacia abajo, señales hacia arriba.** Un padre puede llamar funciones de sus hijos; un hijo avisa al padre con señales. Nunca `get_node("../../Algo")`.
3. **Sin números mágicos.** Velocidades, fuerzas, rebotes → `@export var` o recurso en `data/`.
4. **Un solo autoload** (`GameManager`) hasta que se justifique otro por escrito.
5. **Scripts cortos:** si un script pasa ~150 líneas, se divide antes de seguir.
6. **Grupos para identificar cosas:** la pelota está en el grupo `"ball"`, jugadores en `"players"`. No se compara por nombre de nodo.
7. **Comentario de cabecera obligatorio** en cada script: qué hace, de qué depende, qué señales emite.
8. **La IA no crea archivos, carpetas ni autoloads fuera de lo pedido.** Si cree que hacen falta, lo propone y nosotros decidimos.
9. **La pelota solo guarda y emite eventos** (ver GDD sección 5). Las reglas son módulos que escuchan.
10. **Una escena, una persona a la vez.** Git no mezcla bien los `.tscn`: antes de editar una escena compartida, se avisa en el grupo.

## 5. Registro de mecánicas (`MECANICAS.md` en cada `<versión>/EL25/`)
| Mecánica | Escena | Script | Función / señal clave | Estado | Responsable |
|---|---|---|---|---|---|
| Moverse | entities/player/player.tscn | player.gd | `_physics_process` | ⏳ | |
| Pelota física | entities/ball/ball.tscn | ball.gd | — | ⏳ | |
| G1 levantar / dominar | entities/player/player.tscn | player.gd | `apply_touch()` en Ball | ⏳ | |
| G2 pase | entities/player/player.tscn (KickHitbox) | player.gd | `apply_kick()` en Ball | ⏳ | |
| G3 tiro | entities/player/player.tscn (KickHitbox) | player.gd | `apply_kick()` en Ball | ⏳ | |
| Registro de eventos | entities/ball/ball.tscn | ball.gd | señal `ball_event` | ⏳ | |
| Detectar gol | entities/goal/goal.tscn | goal.gd | señal `goal_scored` | ⏳ | |

Se actualiza **cada vez** que una mecánica entra o cambia de lugar.

## 6. Cómo pedirle cosas a la IA
Con `CLAUDE.md` en la raíz, ya no hace falta pegar las reglas en cada prompt. Abre Claude Code dentro de tu `<versión>/EL25/` y basta con:
```
TAREA (UNA sola mecánica): [...]
ARCHIVOS QUE PUEDES MODIFICAR: [ruta exacta]
CRITERIO DE ÉXITO: [qué debo ver al apretar F5/F6]
```
Si es un prototipo rápido, empieza el mensaje con: "Esto es un prototipo (spike)".
Si usas el chat de Claude.ai en vez de Claude Code, pega el `CLAUDE.md` de la raíz al inicio de la conversación.

## 7. Git
- Herramienta: **GitHub Desktop**. Ver `GUIA_GITHUB_EQUIPO.md`.
- Rama de trabajo hoy: **`mixto-kurt`** (los tres, carpeta `pudu-version/EL25/`). Las ramas `pudu/dev`, `kurt/dev`, `daniel/dev` quedan como referencia. `main` = siempre abre y corre; solo Pudú la toca. `mixto-kurt` pasa a `main` cuando el juego sea jugable de punta a punta.
- Push al terminar cada sesión; avisar antes de abrir un `.tscn` (reunión 2026-12-16).
- **Un commit por mecánica que funciona**, mensaje: `feat(ball): rebote contra paredes`.
- Si la IA rompe algo: volver al último commit, no "parchar sobre el parche".

## 8. Prototipos exploratorios (spikes)
- Una versión hecha rápido para probar sensaciones es **un spike**: sirve para aprender qué se siente bien. El greybox de cámaras actual es un spike.
- Un spike **no se fusiona a la base tal cual.** Lo que funcionó se re-implementa siguiendo estas reglas, o se adapta hasta cumplirlas, y se registra en `MECANICAS.md`.
- Lo valioso del spike se anota (por ejemplo en `NOTAS_FEEL.md` dentro de la carpeta de versión): valores de física, controles, qué fue divertido.

## 9. Definición de "terminado" para una mecánica
- [ ] Funciona al apretar F5/F6 sin errores en consola.
- [ ] Respeta la estructura de carpetas y nombres.
- [ ] Valores ajustables están en `@export`.
- [ ] Script con comentario de cabecera.
- [ ] Registrada en `MECANICAS.md`.
- [ ] Revisada por otro integrante.
- [ ] Commit hecho.
