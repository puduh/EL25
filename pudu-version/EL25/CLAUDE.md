# Notas de esta versión — pudu-version/EL25

> Las **reglas de trabajo** están en el `CLAUDE.md` de la raíz del repo (Claude Code lo lee solo). Este archivo solo describe **el estado de esta carpeta**.
> Documentos: `docs/` en la raíz del repo (GDD, arquitectura, análisis de cámara). No hay copias de los docs dentro de esta carpeta.

## Quién trabaja aquí
Pudú (Yerko): coordinación y level design. Es novato en programación y en Godot: explícale en lenguaje simple y dile dónde va cada nodo y cada valor.

## Estado actual de la carpeta
Es un **greybox de prueba de cámaras** (prototipo). Todavía no sigue la estructura de carpetas de la arquitectura.

- `Testing3d.tscn` — escena principal. 1 unidad = 1 m.
  - **Piso** `piso`: 30 × 30 m, de x = −15 a +15 y de z = −15 a +15.
  - Dos muros de 30 m de largo, 10 m de alto y 1 m de grosor:
    - **Arco = muro de z = −15** (nodo `StaticBody3D`). Los jugadores atacan hacia −Z.
    - **Pared = muro de x = −15** (nodo `StaticBody3D2`).
    - ⚠️ Los nombres de las mallas estaban cruzados: la del arco se llamaba `muro` y la de la pared `arco`. Si todavía tienen esos nombres, guíate por la posición, no por el nombre.
  - Los bordes x = +15 y z = +15 están cerrados con **paredes invisibles** (solo colisión, sin malla): `paredlateral` (x = +15.5, 1 × 10 × 32 m) y `paredfondo` (z = +15.5, 32 × 10 × 1 m).
  - Jugador `pj` (verde), `pj2` (bloque, amarillo), `arquero` (azul). Los tres son `CharacterBody3D`; `pj2` y `arquero` no tienen script: quedan quietos, apoyados en el piso (y = 1,25).
  - Colisiones del piso y de todos los muros: `BoxShape3D`.
  - `pelota`: **instancia** de `escenas/pruebas/pelota/pelota.tscn` (para cambiar la pelota se edita esa escena, no la principal). Roja, **0,6 m de diámetro**, colisión esférica de radio 0,3. Los colores de `pj2` y `arquero` son materiales internos de la escena.
  - Los números de cámara de `docs/ANALISIS_CAMARA.md` asumen otra cancha (20 × 10, arco en x = +10). **No se copian tal cual.**
  - Tres cámaras; se elige cuál se usa con la casilla **Current** (solo una marcada):
    - **cámara 1A** (antes `pj/Camera3D`): pegada al jugador.
    - **cámara 4** (antes `vision4/Pivot/Camera3D`): lateral respecto al arco, mira hacia −X desde x ≈ +10, z = −6, a ~3 m de alto, inclinada ~6° hacia abajo, FOV 40.
    - **cámara 3** (antes `vision 3/Pivot/Camera3D`): aérea trasera, inclinada ~38° hacia abajo, FOV 61, mira de frente al arco con la pared a la izquierda.
- `pj.gd` — movimiento básico del jugador (plantilla de Godot).
- `TAREAS.md` — **lista ordenada de tareas y decisiones de esta versión.** Se trabaja una tarea a la vez, preguntándole a Pudú en cada paso.
- `material/` y `piso.tres` — materiales de prueba.

Cuando se decida la cámara, el código definitivo se re-implementa siguiendo la arquitectura (regla de prototipos).
