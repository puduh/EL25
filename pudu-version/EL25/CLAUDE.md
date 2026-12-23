# Notas de esta versión — pudu-version/EL25

> Las **reglas del equipo** están en el `CLAUDE.md` de la raíz del repo (Claude Code lo lee solo). Este archivo dice **cómo trabaja Pudú con Claude** en esta carpeta y **dónde está cada cosa**. Complementa la raíz: si algo choca, manda la raíz y se le avisa a Pudú. Un ajuste ya acordado con él, mientras el equipo decide la raíz: un script de más de ~150 líneas puede quedarse en el prototipo si se justifica en su cabecera.
> Documentos del equipo: `docs/` en la raíz (GDD, arquitectura, análisis de cámara). No hay copias aquí.

## Quién trabaja aquí
Pudú (Yerko): coordinación y level design. Es novato en programación y en Godot: explícale en lenguaje simple y dile dónde va cada nodo y cada valor.

**Desde el 2026-12-10 los tres trabajan aquí, en la rama `mixto-kurt`:** Pudú, Kurt (gameplay) y Dani (director artístico desde el 2026-12-16: concept art e ideas creativas). En el PC de Pudú esta carpeta está en el worktree `Documents\GODOT\EL25-mixto` (no en `Documents\GODOT\EL25`, que sigue en `pudu/dev`).

**Flujo del equipo (reunión 2026-12-16):** Pull antes de empezar · **avisar por WhatsApp antes de abrir un `.tscn`** · commit + **push al terminar cada sesión** y avisar · `ui/menu_inicio/menu_inicio.tscn` y `ui/tema.tres` no se suben si aparecen cambiados (Godot los recrea; por qué: `MECANICAS_A_CONSEGUIR.md` §19) · `mixto-kurt` pasa a `main` cuando el juego sea jugable de punta a punta · reunión semanal los miércoles a las 10:00. Varios hilos de Claude comparten la carpeta del PC: revisar `git status` antes y nunca hacer pull ni stash encima de cambios sin commit de otro.

## Cómo trabajamos (Pudú + Claude)

**Respuestas**
- **Formularios, agendas y listas de opciones para Pudú: siempre de selección múltiple**, no de una sola opción (pedido de Pudú, 2026-12-16).
- Cada respuesta empieza con **"Para confirmar"** (lista numerada, corta). Solo cosas **nuevas**: lo que sigue pendiente va a `MECANICAS_A_CONSEGUIR.md` §14 y no se repite en cada respuesta.
- Pudú muchas veces escribe desde el **celular** y no ve Godot: Claude prueba por él (Godot 4.7.2 sin pantalla, `C:\Users\InsumosRMC\Downloads\Godot_v4.7.2-stable_win64.exe`) y le manda el resultado o una captura.

**Tamaño de la tarea**
| Tipo | Qué hace Claude |
|---|---|
| **"corta y fome"** | Hace el cambio al tiro, sin plan ni preguntas, y después informa en pocas líneas. |
| Tarea chica (un valor, un arreglo) | La hace y la informa. |
| Tarea grande (mecánica, varias piezas) | Explica el plan en 3–5 líneas y, con el visto bueno, trabaja **solo hasta terminar**: programa, prueba y entrega con capturas. |

**Siempre se pregunta antes de:** cambiar una regla del juego o una decisión de diseño · agregar un archivo, nodo, parámetro o función nuevos · editar un `.tscn` (avisar: Godot debe recargarla sin guardar encima) · borrar algo · commit y push.

**Respetar lo que existe.** En cada ajuste (sobre todo de feeling) primero se cambian los **valores** de lo que ya hay. Solo se agrega algo nuevo si es una mecánica que de verdad no existía, y antes se le pregunta a Pudú. Al terminar, se informa qué se **agregó** y qué se **modificó**.

**Principio de diseño: FLUIDEZ.** El ciclo levantar → pase → el que recibe levanta → pase o remate → al arco o gol → repetir tiene que sentirse fluido. Levantar y pasar son generosos (zona amplia, buffer, resultado mínimo garantizado); la dificultad está en hacerlo mejor (punto dulce), no en lograrlo. Toda mecánica nueva se revisa contra este ciclo.

**Pruebas automáticas** (`pruebas_auto/`, aisladas: nada del juego depende de ellas; ahí también está `fluidez_ia.tscn`, que mide qué tan fluido juegan las IA). Antes de cada commit se corren (`Godot --headless res://pruebas_auto/pruebas_auto.tscn`, ~1 min; en dos mitades a la vez, ~35 s: `-- --parte=1` y `-- --parte=2`) y el informe dice cuántas pasaron. Pudú también puede correrlas: abrir `pruebas_auto/pruebas_auto.tscn` y F6. Si una regla cambia **a propósito**, se cambia también su prueba. Siempre van en su propio commit (`test: …`). **Para quitarlas:** borrar la carpeta `pruebas_auto/` desde Godot y este párrafo.

**Commits y push (por paquetes)**
- **Un commit por paquete de cambios relacionados** (una mecánica con sus ajustes, un arreglo, un orden de documentos). No se mezclan paquetes en un commit.
- Mensaje: `tipo(tema): qué cambió`, en español. Tipos: `feat` (mecánica nueva), `fix` (arreglo), `docs` (documentos), `chore` (orden y limpieza), `test` (pruebas).
- Antes del commit: pruebas en verde + lista de archivos + el **"sí"** de Pudú. Un solo "sí" puede cubrir varios commits si se le muestran juntos.
- **Push al terminar cada sesión** (decisión del equipo, 2026-12-16), también con el "sí" de Pudú, y se avisa al equipo.
- Nunca a `main`. Rama: `mixto-kurt` (desde el 2026-12-10; antes `pudu/dev`).

**Scripts largos.** ~150 líneas es una guía. Si un script la pasa, lo justifica en la **segunda línea de su cabecera** (`# LARGO (~N líneas): …`) y dice cómo se dividirá en la versión base.

**Documentos de esta carpeta: tres, cada cosa en un solo lugar**
| Documento | Qué tiene |
|---|---|
| `CLAUDE.md` (este) | Cómo trabajamos y el mapa de la carpeta (cancha, teclas, capas, cámaras). |
| `MECANICAS_A_CONSEGUIR.md` | El plan y **todas las decisiones** de diseño, la sensación de la pelota (§7), las fases **con su estado** (§13), los **pendientes de Pudú** (§14) y lo de después (§16). |
| `MECANICAS.md` | Registro de mecánicas: escena, script y función de cada una (lo pide el `CLAUDE.md` de la raíz). |

Los valores de cada perilla **no se copian a los documentos**: están en el Inspector, cada uno con su comentario.

## Mapa de la carpeta
Prototipo (greybox). Todavía no sigue la estructura de carpetas de la arquitectura: lo que funcione se rehace para la versión base. Qué hace cada pieza: `MECANICAS.md`.

- **Arranque (F5):** `ui/menu_kurt/menu_kurt.tscn` (pantalla inicial, estilo Barrio Pro; el menú viejo `menu_inicio` se borró el 2026-12-13). Para probar la cancha directo: abrir `Testing3d.tscn` y **F6** (queda tal como está en el editor).
- `systems/game_manager.gd` — **`GameManager`**, el único autoload: la partida armada en el menú (quiénes juegan, con qué mando) y las opciones guardadas.
- `ui/` — una carpeta por pantalla: `menu_kurt/` (el menú), `menu_inicio/` (solo queda su `fondo.png`, que usan otras pantallas), `elegir_jugadores/` (también la usa la partida custom), `personajes_custom/` (custom: armar el personaje de cada uno), `tutorial/` (custom: una página por golpe con imagen y botones, después de las dominadas; imágenes en `imagenes/`), `pausa/`, `opciones/` (con `controles.tscn`), `como_jugar/`, `creditos/`, `pantalla_final/`; `tema.tres` = colores, letras y botones de todos los menús. `default_bus_layout.tres` = buses de sonido Master, Musica y Efectos.
- `Testing3d.tscn` — la partida. 1 unidad = 1 m.
  - **En el juego** la cancha se cambia por la elegida en el menú: las 4 de Kurt (`cancha_barrio`, `cancha_sintetico`, `cancha_calle`, `cancha_valparaiso`, todas con `cancha_kurt.gd`), completas. La Calle tiene autos, transeúntes y un perro. Lo que sigue es la del editor (F6).
  - **Cancha** (instancia de `escenas/pruebas/cancha/cancha_baby.tscn`): cancha de baby fútbol de cemento pintado, **16 × 28 m**, con líneas, rejas, postes y casas alrededor. **Se juega en la mitad del arco: 16 × 14 m** (x de −8 a +8, z de −7 a +7). **Arco = muro de z = −7** (se ataca hacia −Z); **rejas en x = ±8**; **pared invisible en la mitad de la cancha (z = +7)**. La otra mitad solo se ve.
  - **Jugadores** (instancias de `escenas/pruebas/jugador/jugador.tscn`, cualquiera puede ir al arco): `pj` = P1 (la cámara 1A cuelga de él) · `pj2` = P2 · `pj3` = P3 (empieza al arco) · `pj4` = P4, con los personajes de Kurt. **P2, P3 y P4 juegan con IA** (nodo `IA` → casilla **Activa**; apágala para jugarlos con teclado).
  - ⚠️ **Hijos editables:** los ajustes de P2, P3 y P4 (prefijo del `Control`, `Modelo`, `IA` activa) son cambios a nodos **de adentro** de la instancia. Por eso `pj2`, `pj3` y `pj4` tienen **"Hijos editables"** (clic derecho en el nodo → *Editable Children*; en el archivo, las líneas `[editable path=...]` del final). Sin eso, Godot los borra al guardar y salen 3 "Player 1". No la apagues.
  - `Arco` (instancia de `arco/arco.tscn`, x = 0, z = −7; gol de **5 × 2,1 m** (`Ancho` y `Alto` puestos por Pudú en la instancia)), `pelota` (instancia de `pelota/pelota.tscn`, roja, 0,22 m), y los nodos de la partida: `Arbitro` (`Limite Cancha` = 10), `Puntos`, `Marcador`, `PanelDebug`, `Pausa` y `PantallaFinal` (instancias de `ui/`). La raíz tiene la casilla `Mostrar Ayudas` (o **Retroceso**, la tecla de borrar).
- **Teclas** (los golpes salen al **soltar**; mantener = carga):
  | | Mover | Correr (mantener) | Saltar | Dominar | Pase | Remate | Atajar |
  |---|---|---|---|---|---|---|---|
  | P1 | WASD | Shift izq. | Espacio | K | L | J | I |
  | P2 | flechas | Shift der. | Num0 | Num1 | Num2 | Num3 | Num5 |
  | P3 | T F G H | X | Y | V | B | N | C |
  | Mando (P1 = 1.º, P2 = 2.º, P3 = 3.º, **P4 = 4.º: P4 solo tiene mando**) | stick izq. o cruz | RT o RB | Y | A | X | B | LT o LB |

  **Globo:** mantener Pase y, sin soltarlo, apretar Dominar · **Taco directo:** mantener Pase o Remate y apretar Atajar (flecha morada) · **Mantener Remate + Saltar** (P1: J + Espacio; mando: B + Y) = chilena, desde el piso (necesita **3 dominadas seguidas = 3 cargas**, 1 en Pudú++ y ninguna en +turbo; patada asistida, perdona el timing: luces sobre la cabeza, doradas + aro + "ding" cuando está lista; sin ellas o sin pelota no le pega, cae y se puede lesionar 10 s (cruz roja sobre la cabeza, disco rojo en el piso y cojea); pelota sobre la cabeza al patear: sale fuerte hacia la espalda, al arco si está detrás) · **Fulgor** (solo con las cargas): la pelota brilla en remates (naranja, salen 25 % más fuertes) y chilenas (magenta); el taco deja estela morada · **Atajar al arco** = apretar justo al impacto (ventana corta y enfriamiento; si no, el arquero la rechaza lejos) · **Atajar fuera del arco** (mantener) = caminar sin girar (taco) · Correr gasta **estamina** (anillo en los pies) · el mando **vibra** con los toques · **Al arco, salto + lado** = tirarse · R reinicia la pelota · **Esc o Start = pausa** · **Retroceso (borrar) = ayudas visuales** (apagadas: se ve como juego, sin textos ni zonas) · **F2 o Select (Back) del mando = cambiar de cámara**.
- **Capas de choque:** 1 mundo, 2 jugador, 3 pelota, 4 personajes_quietos (sin uso), 5 pies, 6 cuerpo_jugador. La pelota choca con pies y cuerpo (cuenta como toque), no con el choque de mundo del jugador. Piso y muros: `BoxShape3D`.
- **Cámaras** (empieza la de la casilla **Current**; **F2 o Select del mando** pasa a la siguiente, en este orden): **1A** pegada al jugador (se mira con **stick derecho** o **mouse**; la pausa suelta el mouse) · **3.ª persona** (`Camara3aPersona`, cuelga de P1: detrás y arriba de él, se ven la pelota y hacia dónde va el remate; el stick derecho o el mouse la giran alrededor de él) · **4** lateral baja (`vfifa23`) · **3** detrás de la mitad de cancha, alta (`vopuesta`, la que va prendida: se ve toda la media cancha) · y 3 rigs según `docs/ANALISIS_CAMARA.md` (todos `Rig → Pivot → Camera3D`, FOV 40, mirando al centro de la media cancha): **`CamaraDiagonal`** (opción C recomendada: Pivot −38° / −25°, brazo 18 m) · **`CamaraLateralTV`** (opción B subida a ~11 m, tipo transmisión: Pivot −30° / 90°, brazo 23,2 m, FOV 27,5, ajustada por Pudú) · **`CamaraCenital`** (estilo Pixel Cup: Pivot −65°, brazo 22 m). El panel de debug dice cuál está activa.
- `escenas/pruebas/<tema>/` — todo lo de testeo: `jugador/` (con `golpes/` y `modelo/`: `modelo_kurt.gd` con los 6 personajes de Kurt (el muñeco Quaternius se borró el 2026-12-13); `modelo/mixamo/`: animaciones de Mixamo convertidas (`animaciones_mixamo_kurt.res`) y la herramienta `convertir_mixamo_kurt.gd` que las pasa al esqueleto de Kurt; los .fbx de Mixamo quedan solo en el PC, no se suben), `ia/` (IA y sus perfiles), `pelota/`, `arco/`, `partida/`, `feedback/`, `cancha/` (`cancha_baby.tscn`), `minijuegos/` (`dominadas/` = quién empieza al arco en la partida custom; `patadas/` = castigo al final, con `barras_patada.gd`; `paredon/` = "Pelotazo en la raja", el otro castigo a elegir; cada uno con F6). Los pisos van en el grupo `"piso"`.
- `escenas/pruebas/modos/` — **modos de juego**: `modo_pudu_mas_mas.gd` (los valores de Pudú++: rápido, de un toque, "pinball" de Kurt; y de +turbo, encima de esos; el Clásico es el de siempre). Se elige en ARMA TU PARTIDO → fila **Modo**.
- `systems/red.gd`, `ui/online/`, `escenas/pruebas/red/` — **online por Steam**: sala con fondo animado, selección de personaje de a uno, copia de la partida (`red_partida.gd`) y de los minijuegos (`red_minijuego.gd`). Probar sin Steam, dos ventanas: `-- --red-prueba=anfitrion` y `-- --red-prueba=invitado`.
- `escenas/pruebas/pelota/tipos_pelota.gd` — las **pelotas** (física y piel).
- `pruebas_auto/` — pruebas automáticas (ver arriba). `material/` — materiales en uso; `material/texturas/` — texturas CC0 de ambientCG (cemento, asfalto, muro, reja; ver su `LICENCIA.txt`).
