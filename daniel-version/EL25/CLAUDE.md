# CLAUDE.md — 25 Street Soccer

Instrucciones para Claude Code en este repositorio. Las lee al empezar cada sesión.

## Quiénes somos
Equipo de 3 personas, 8 horas a la semana entre todos:
- **Coordinador — Yerko, apodo "Pudú"** (dueño de este PC y de esta cuenta de Claude): level design, orden del proceso, supervisa a la IA. Es novato en programación y en Godot: **explícale en lenguaje simple** y dile dónde va cada nodo y cada valor.
- **Kurt**: game feel y jugabilidad. Trabaja en una pista paralela (spike).
- **Daniel**: el que más programa (Python, R, física computacional). Historia, arte y música.

Responde siempre en **español**.

## Documentos del proyecto (leer antes de proponer cambios)
- `docs/GDD_25_Street_Soccer.md` — qué es el juego, los 3 golpes, reglas, plan de greybox, decisiones.
- `docs/ARQUITECTURA_Y_REGLAS_IA.md` — carpetas, nombres, reglas de arquitectura, plantilla de prompt, Git.
- `docs/ANALISIS_CAMARA.md` — análisis de cámaras 2D / 2.5D / 3D y valores iniciales.

Si una tarea contradice estos documentos, **avisa antes de hacerla**.

## Datos técnicos
- Motor: **Godot 4.7.2 stable**, exactamente esa versión para los tres (esto reemplaza el "⏳ confirmar versión" de la arquitectura).
- Renderer: GL Compatibility. Física 3D: Jolt.
- La perspectiva final (2D / 2.5D / 3D) **todavía no está decidida** (GDD sección 11). La plantilla de prompt de la arquitectura dice "2D lateral": ignora esa parte hasta que se decida.

## Estado actual de la carpeta
Es un **greybox de prueba**, no sigue todavía la estructura de carpetas de la arquitectura:
- `Testing3d.tscn` — escena de prueba de cámaras (es la escena principal del proyecto). 1 unidad = 1 m.
  - **Piso** `piso`: 30 × 30 m, de x = −15 a +15 y de z = −15 a +15.
  - Dos muros de 30 m de largo, 10 m de alto y 1 m de grosor: uno es el **arco** (hacia ahí apuntan los jugadores y ahí va el arquero) y el otro la **pared** (simula un borde de la cancha).
    - **Arco = muro de z = −15** (nodo `StaticBody3D`). Los jugadores atacan hacia −Z.
    - **Pared = muro de x = −15** (nodo `StaticBody3D2`).
    - ⚠️ Los nombres de las mallas estaban cruzados (confirmado por Pudú): la del arco se llamaba `muro` y la de la pared se llamaba `arco`. Si el archivo todavía tiene esos nombres, guíate por la posición, no por el nombre.
  - Los otros dos bordes (x = +15 y z = +15) están abiertos. Más adelante se cerrarán con paredes invisibles; por ahora no, porque la etapa actual es elegir la cámara.
  - Jugador `pj`, `pj2` (bloque), `pj3` (arquero), `pelota`.
  - Los números de cámara de `docs/ANALISIS_CAMARA.md` asumen otra cancha (20 × 10, arco en x = +10). **No se copian tal cual** a esta escena.
  - Tres cámaras. Se elige cuál se usa con la casilla **Current** (solo una marcada a la vez). Pudú les está cambiando el nombre en Godot; si el archivo todavía tiene el nombre viejo, es el mismo nodo:
    - **cámara 1A** (antes `pj/Camera3D`): pegada al jugador.
    - **cámara 4** (antes `vision4/Pivot/Camera3D`): **lateral respecto al arco** (mira hacia −X, paralela al arco, desde x ≈ +10, z = −6), a ~3 m de alto (un poco sobre la cabeza del jugador), inclinada ~6° hacia abajo, FOV 40. Está al lado derecho del arco mirado de frente, en el lado contrario a la pared. El nombre "visión 4" viene del documento de pruebas de puntos de vista de Pudú.
    - **cámara 3** (antes `vision 3/Pivot/Camera3D`): aérea cenital "trasera", inclinada ~38° hacia abajo, FOV 61. Mira de frente al arco, con la pared a la izquierda.
- `pj.gd` — movimiento básico del jugador (plantilla de Godot).
- `Testing3d.tscn.bak` — respaldo de la escena antes de agregar las cámaras.

Cuando se decida la cámara, el código definitivo se re-implementa siguiendo la arquitectura (regla de spikes, sección 8).

## Reglas de trabajo (resumen; el detalle está en la arquitectura)
1. **Una mecánica por tarea.** Un prompt, un commit.
2. **No crear archivos, carpetas ni autoloads que no se pidieron.** Proponer y esperar respuesta.
3. Valores ajustables en `@export`, nunca números sueltos en el código.
4. Llamadas hacia abajo, señales hacia arriba. Nunca `get_node("../../Algo")`.
5. Scripts de menos de ~150 líneas, con comentario de cabecera.
6. Antes de editar un `.tscn`, avisa: **dos personas no deben editar la misma escena a la vez** (Git no mezcla bien esos archivos).
7. Si el Godot del coordinador tiene la escena abierta, después de editar el `.tscn` recuérdale recargarla sin guardar la versión vieja encima.
8. Después de cada cambio, di **qué se movió, dónde y cómo regularlo a mano** en el Inspector.

## Git
- Para Git y GitHub se usa **solo GitHub Desktop** (con interfaz gráfica). Explica los pasos con sus botones y menús, no con comandos de terminal.
- Pudú crea el repositorio en GitHub, invita a Kurt y a Daniel, y guarda las versiones de `main`.
- `main` siempre abre y corre. Ramas: `pudu/...` (Pudú), `kurt/...`, `daniel/...`.
- Mensajes de commit: `feat(ball): rebote contra paredes`.
- Si algo se rompe: volver al último commit, no parchar sobre el parche.
