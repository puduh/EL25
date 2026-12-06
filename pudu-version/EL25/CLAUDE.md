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
  - Jugador (verde, nodo `pj` en la escena): **instancia** de `escenas/pruebas/jugador/jugador.tscn`. Persona de 1,70 m (cilindro delgado). `Cuerpo/Zonas` (zonas_toque.gd) calcula y dibuja las zonas de toque: pies, rodilla, pecho (rojo, no se domina) y cabeza (solo encima). Teclas: WASD según la cámara, Espacio, K dominar (también levanta), L pase, U remate. Hijos: `Control` (control_teclado_mando.gd), `Golpes` (Dominar, Pase, Remate: un script cada uno en `jugador/golpes/`), `Feedback` (contador de dominadas, `escenas/pruebas/feedback/`), `Pies` y `CuerpoFisico` (empujan la pelota). La cámara 1A cuelga de él.
  - `pj2` (bloque, amarillo): `CharacterBody3D` quieto, sin script, en el grupo `"bloque"` (destino del pase).
  - `arquero` (azul): **instancia** de `escenas/pruebas/arquero/arquero.tscn`, quieto, con zona de atajada en la cara.
  - `Arco`: **instancia** de `escenas/pruebas/arco/arco.tscn`, pegada a la cara del muro del arco (x = −4,5, z = −14,78). Área de gol 3 × 2 m y área de fuera en todo el muro.
  - La raíz tiene el script `escenas/pruebas/partida/partida_prueba.gd` (árbitro de prueba: gol, fuera, atajada, salida de cancha → reinicia la pelota) y el panel `PanelDebug/Texto` con altura, rapidez y último evento.
  - Capas de choque (Ajustes del proyecto → Nombres de capas): 1 mundo, 2 jugador, 3 pelota, 4 personajes_quietos, 5 pies, 6 cuerpo_jugador. La pelota choca con los pies y el cuerpo del jugador (cuenta como toque), no con su choque de mundo (capa 2).
  - Colisiones del piso y de todos los muros: `BoxShape3D`.
  - `pelota`: **instancia** de `escenas/pruebas/pelota/pelota.tscn` (para cambiar la pelota se edita esa escena, no la principal). Roja, **0,22 m de diámetro** (tamaño real), colisión esférica de radio 0,11. Los scripts leen el radio con `radio()`. Los colores de `pj2` y `arquero` son materiales internos de la escena.
  - Los números de cámara de `docs/ANALISIS_CAMARA.md` asumen otra cancha (20 × 10, arco en x = +10). **No se copian tal cual.**
  - Tres cámaras; se elige cuál se usa con la casilla **Current** (solo una marcada):
    - **cámara 1A** (antes `pj/Camera3D`): pegada al jugador.
    - **cámara 4** (antes `vision4/Pivot/Camera3D`): lateral respecto al arco, mira hacia −X desde x ≈ +10, z = −6, a ~3 m de alto, inclinada ~6° hacia abajo, FOV 40.
    - **cámara 3** (antes `vision 3/Pivot/Camera3D`): aérea trasera, inclinada ~38° hacia abajo, FOV 61, mira de frente al arco con la pared a la izquierda.
- `pj.gd` (raíz) — script viejo del jugador (plantilla de Godot). **Ya no lo usa ninguna escena**; se reemplazó por `escenas/pruebas/jugador/jugador.gd`.
- `escenas/pruebas/<tema>/` — **escenas de testeo** (decisión de Pudú para esta versión, en vez de `entities/` de la arquitectura). Hoy: `jugador/`, `feedback/`, `arco/`, `arquero/`, `partida/` y `escenas/pruebas/pelota/` con `pelota.tscn` + `pelota.gd` (señales `toco_piso` y `toco_cuerpo`, frenado al rodar, tecla R para reiniciar; los pisos deben estar en el grupo `"piso"`), `cemento.tres` (material físico) y `prueba_rebote.tscn` + `prueba_rebote.gd` (banco de pruebas: tecla 1 suelta la pelota desde 2 m y mide los botes, 2 la hace rodar a 5 m/s, 3 la dispara contra `MuroDelgado`; barra negra de 2 m como referencia).
- `TAREAS.md` — **lista ordenada de tareas y decisiones de esta versión.** Se trabaja una tarea a la vez, preguntándole a Pudú en cada paso.
- `material/` y `piso.tres` — materiales de prueba.

Cuando se decida la cámara, el código definitivo se re-implementa siguiendo la arquitectura (regla de prototipos).
