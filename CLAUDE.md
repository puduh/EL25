# 25 Street Soccer — Reglas para Claude

> Este archivo está en la RAÍZ del repositorio `EL25` (github.com/puduh/EL25).
> Claude Code lo lee solo cuando se abre en cualquier carpeta del repo.
> Índice de documentos: `README.md`. Detalle: `docs/GDD_25_Street_Soccer.md` (qué juego es) y `docs/ARQUITECTURA_Y_REGLAS_IA.md` (cómo se programa).

## Contexto
- Juego **3D** de fútbol callejero chileno ("el 25"). Godot **4.7.2 stable**, GDScript, física 3D Jolt. Renderer: Forward+ en `mixto-kurt` (el look de Kurt lo necesita); GL Compatibility en las versiones viejas.
- Equipo de 3 personas que lee poco código: Pudú (coordinación, level design, dueño de `main`), Kurt (gameplay) y Daniel/Dani (director artístico desde el 2026-12-16: concept art e ideas creativas). **Prioriza claridad sobre ingenio.** Responde en español y explica siempre en lenguaje simple: qué nodo, dónde va y qué valor se ajusta en el Inspector.
- Para Git se usa **GitHub Desktop** (interfaz gráfica). Explica los pasos con sus botones y menús, no con comandos, salvo que la persona pida comandos.

## Dónde trabajas (lo más importante)
- **Hoy (desde el 2026-12-10) el equipo trabaja junto en la rama `mixto-kurt`, en la carpeta `pudu-version/EL25/`** (el juego unido: jugabilidad de Pudú + escenario, personajes y animaciones de Kurt). `kurt-version/` y `daniel-version/` quedan como referencia: se miran, no se tocan. Lo de abajo sobre "la versión donde te abrieron" se lee como esa carpeta.
- **Flujo acordado (reunión 2026-12-16):** Pull antes de empezar · avisar por WhatsApp antes de abrir un `.tscn` · commit + push al terminar cada sesión y avisar al grupo · `mixto-kurt` pasa a `main` (Pull Request + revisión) cuando el juego sea jugable de punta a punta · reunión semanal los miércoles a las 10:00; lo decidido se escribe en `MECANICAS_A_CONSEGUIR.md` de esa carpeta.
- Godot recrea `ui/menu_inicio/menu_inicio.tscn` y toca `ui/tema.tres` al abrir el proyecto: si aparecen cambiados sin que nadie los tocara, **no se suben** (por qué: `MECANICAS_A_CONSEGUIR.md` §19).
- El repo tiene una carpeta por persona: `pudu-version/`, `kurt-version/`, `daniel-version/`, más `docs/` en la raíz.
- **El proyecto Godot de cada uno está en la subcarpeta `EL25/`** de su versión (por ejemplo `kurt-version/EL25/project.godot`). `res://` = esa carpeta `EL25/`.
- **Solo modificas archivos dentro de la carpeta `EL25/` de la versión donde te abrieron.** No tocas otras versiones, ni `docs/`, ni la raíz, salvo que te lo pidan explícitamente para ese archivo.
- Cada `EL25/` puede tener su propio `CLAUDE.md` con notas de esa versión (estado de la escena, nombres de nodos). Esas notas mandan sobre el estado de la escena; **estas reglas mandan sobre cómo se trabaja**.
- **Nunca haces commit ni push a `main`.** Antes de cualquier commit o push, muestras qué archivos cambiaron y esperas confirmación.
- Nunca subes ni modificas la carpeta `.godot/`. Los archivos `.import` y `.uid` **sí** se suben y nunca se borran, mueven ni duplican. Avisa si encuentras archivos de más de 50 MB.
- **Antes de editar un `.tscn`, avisa:** dos personas no deben editar la misma escena a la vez (Git no mezcla bien esos archivos). Si Godot tiene la escena abierta, recuerda recargarla sin guardar la versión vieja encima.

## Modo prototipo (spike)
- Si la persona dice "esto es un prototipo" o "spike", puedes relajar las reglas de arquitectura para probar rápido.
- Aun en modo prototipo: solo trabajas en esa carpeta y nada va a `main`.
- Un prototipo no entra a la versión base tal cual: lo que funcionó se rehace siguiendo estas reglas.

## Arquitectura (versión base)
**Carpetas por entidad, no por tipo de archivo (dentro de `EL25/`):**
```
main/        escena principal y arranque
entities/    cada cosa con todo lo suyo: player/, ball/, goal/, camera_rig/ ...
levels/      canchas
systems/     lógica global (game_manager.gd = único autoload)
ui/          HUD y menús
data/        valores de ajuste (.tres)
MECANICAS.md registro de mecánicas de esta versión
```

**Nombres:**
- Archivos y carpetas: `snake_case` (`player.gd`, `street_01.tscn`)
- Nodos: `PascalCase` (`KickHitbox`)
- `class_name`: `PascalCase`
- Variables y funciones: `snake_case`
- Constantes: `MAYÚSCULAS`
- Señales en pasado: `goal_scored`, `ball_touched`
- Acciones de input: `p1_left`, `p1_kick`

**Reglas no negociables:**
1. Una escena = una cosa. Su script raíz se llama igual y vive en la misma carpeta.
2. Llamadas hacia abajo, señales hacia arriba. Nunca `get_node("../../Algo")`.
3. Sin números mágicos: velocidades, fuerzas y rebotes van como `@export var` o en `data/`.
4. Un solo autoload (`GameManager`) hasta que el equipo apruebe otro por escrito.
5. Si un script pasa de ~150 líneas, propón dividirlo antes de seguir.
6. Identificar cosas por grupos (`"ball"`, `"players"`), no por nombre de nodo.
7. Comentario de cabecera en cada script: qué hace, de qué depende, qué señales emite.
8. **No crees archivos, carpetas, nodos ni autoloads que no te pidieron.** Si crees que hacen falta, propónlo y espera.
9. La pelota solo guarda y emite eventos (toque, piso, atajada, fuera, gol, reinicio de cadena). Las reglas del juego son módulos aparte que escuchan esos eventos.

## Cómo trabajar
- **Una mecánica por tarea.** Si te piden varias, propón el orden y hazlas de a una.
- Al terminar, entrega:
  1. Qué cambiaste y por qué, en palabras simples.
  2. Nodos que hay que crear y dónde van en el árbol.
  3. Valores `@export` sugeridos y cómo regularlos a mano en el Inspector.
  4. Cómo probarlo (F5 o F6) y qué se debería ver.
- Si algo se rompe, propón volver al último commit en vez de parchar sobre el parche.
- Actualiza `MECANICAS.md` de la carpeta `EL25/` cuando una mecánica entra o cambia de lugar.

## Definición de "terminado"
- [ ] Funciona con F5/F6 sin errores en consola.
- [ ] Respeta carpetas y nombres.
- [ ] Valores ajustables en `@export`.
- [ ] Script con comentario de cabecera.
- [ ] Registrada en `MECANICAS.md`.
- [ ] Revisada por otro integrante (si va a la base).
- [ ] Commit hecho (con confirmación), mensaje tipo `feat(ball): rebote contra el muro`.
