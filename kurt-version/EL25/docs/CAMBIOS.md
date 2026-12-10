# Registro de cambios

## 2026-12-03 — Prototipo 0.2 (IA más amistosa + quemar con puntería)
- Dificultad de la IA con F2: Fácil / Normal / Difícil (`scripts/ai/ai_difficulty.gd`). Normal es más amistosa que la 0.1.
  Cambia: error de remate, atajadas, estiradas, ganas de rematar, cuánto te pasan la pelota, cuánto te dejan ir a la pelota,
  reacción para esquivar y puntería del arquero IA al quemar.
- La IA ya no se queda quieta: cambia de posición cada pocos segundos para buscar espacio.
- Cuando el arquero tiene la pelota y se puede quemar, la IA se aleja, se mueve más y esquiva lanzamientos (con tiempo de reacción).
- Arquero humano: apunta con el stick (flecha en el suelo + anillo sobre el jugador apuntado), J = saque,
  K mantenido = carga fuerza, soltar = lanza/quema. Sin auto-adelanto: hay que anticipar al que corre.
- El arquero IA ya no quema con puntería perfecta (error y adelanto variables).

## 2026-12-03 — Prototipo 0.1 (Fase 1 + bucle mínimo del 25 + prueba de estilo)

**Arte (provisional de calidad "prueba de estilo", hecho por código en Blender 5.3):**
- `tools/build_character.py` → `assets/characters/base/character_base.glb`: personaje low-poly (~1.700 triángulos
  sin peinados), esqueleto de 21 huesos, 4 peinados (corto, afro, rapado, gorra) y 19 animaciones
  (quieto, trote, correr, sprint, tiro, pase, volea, cabezazo, chilena, taco, arquero x5, lanzar, celebrar, lamentar, golpe).
- `tools/gen_character_textures.py`: 6 camisetas, 6 shorts, 6 caras, zapatillas.
- `tools/build_court.py` + `tools/gen_env_textures.py` → cancha "Barrio": cemento con líneas gastadas, muros,
  grafitis originales, rejas, arco con red, edificios, postes de luz, cables y utilería.

**Código:**
- Reglas: `RuleSet` (recurso editable) + `RuleEngine` (lógica pura) + 30 pruebas automáticas.
- `PlayerCommand`: el futbolista no sabe si lo controla un humano o la IA (preparado para online).
- `Player`: juego a un toque con "memoria" del botón; remates según altura (raso, volea, cabezazo, chilena);
  pases dirigidos, centros, taco; arquero con atajada/rechazo/estirada/caño y saque o quemada.
- `Ball`: física arcade sobre Jolt (CCD, curva Magnus, estado "en manos").
- `AIController`: juego cooperativo (busca la pelota quien mejor llega y no la tocó último; los demás se ubican
  alrededor del arco); arquero con posicionamiento, estiradas y quemadas.
- `MatchManager`: saque → juego → evento → resolución; doble toque, afuera, atrapada sin bote, quemada, victoria.
- `CameraDirector`: broadcast 3/4 y lateral (tecla C), encuadre ponderado, zoom automático y suavizado.
- `HUD`: marcador del equipo, arquero actual, valores del próximo gol, quemar activo, avisos y pantalla final.

**Pendiente / provisional:**
- Escena de penitencia (Fase 4). Selección de personajes/menús (Fase 8). Multijugador local (Fase 6).
- Animaciones hechas por código: sirven para la prueba de estilo; la chilena y los regates necesitarán pulido.
- Balance: en partidas solo-IA se llega a 25 en ~1,5 minutos; con humanos será más largo. Se ajusta en la Fase 5.

## v0.3 — Fase C: escena demo de calidad (gráficos)
- Nueva escena `scenes/demo/demo_calidad.tscn` (no toca el juego): cancha de barrio remasterizada con materiales PBR reales (Poly Haven, CC0), cielo HDR, SDFGI/SSAO/SSIL, decals y sombras del techo.
- Héroe nuevo `assets/characters/hero/hero_nico.glb` (MakeHuman/MPFB, CC0): esqueleto compatible Mixamo, camiseta roja a rayas con el 10, ~32k triángulos.
- Shaders: `painted_concrete`, `worn_paint_metal`, `plaster_wall`.
- Herramientas para regenerar todo: `tools/hero/*.py` y `tools/demo/*.py` (Blender como módulo de Python).
- Las mecánicas, reglas y controles del juego no cambiaron.

## v0.4 — Fase D: la calidad de la demo llega al juego
- **6 jugadores nuevos** (MakeHuman/MPFB, CC0) con esqueleto Mixamo: Nico #10, Tomi #7, Benja #23, Coke #5, **Feña #11 (jugadora)** y Pato #9. Cada uno con su cuerpo, piel, pelo y camiseta propia (rayas, franja, sol estampado, gastada, cuello, banda).
  - Se generan con `bash tools/hero/build_squad.sh` desde `tools/hero/squad.json` (cambiar un color o una camiseta = editar ese archivo y volver a correr).
  - Las 19 animaciones del modelo anterior se pasaron al esqueleto nuevo con los MISMOS nombres y cuadros de contacto: el juego se siente igual. Las de Mixamo las podrán reemplazar una por una.
- **Cancha "Barrio" remasterizada** con las mismas medidas y colisiones: losa pintada gastada, muro con revoque caído y grafitis, rejas oxidadas, muro bajo, mural del sol de 25 rayos detrás del arco, vigas que dibujan franjas de sombra, faroles y edificios (`tools/court/`).
- **Luz y cielo** de la demo (HDRI, AgX, SSAO, SSIL, SDFGI) en `scripts/visual/street_look.gd`.
- **Calidad gráfica Alta / Media / Baja** (tecla F3 o `-- --calidad=media`). Los personajes se ven igual en las tres.
- Pelota con costuras en relieve.
- Reglas, controles, física, IA y cámaras: sin cambios (30 pruebas de reglas pasan).

## v0.5 — Animaciones reales (Mixamo)
- 16 de las 19 animaciones ahora son de captura de movimiento real (Mixamo + "Soccer Game Pack"): quieto, trote, carrera, sprint, tiro, pase, volea, cabezazo, chilena (scissor kick), arquero esperando, con la pelota, atajando, estiradas a ambos lados y lanzamiento para quemar.
- Cada animación se ajustó por tramos para que el contacto con la pelota caiga en el MISMO cuadro que antes (el juego se siente igual). El avance por la cancha lo sigue haciendo el juego.
- Siguen con la animación anterior: regate (skill), lamento, quemado (hit) y celebración. El `celebrate.fbx` descargado es una animación SENTADA (se vería sentado en el aire); el script la rechaza sola.
- Script: `tools/hero/mixamo_hero.py` (lo llama `build_squad.sh` si existe `_externos/mixamo`). La tabla de qué archivo va a qué animación y sus cuadros está al principio del script.

## v0.5.1 — Jugadores tranquilos al esperar
- La animación "quieto" de los jugadores de campo ahora es **offensive idle** (del Soccer Game Pack), cuadros 1–129: de pie, cambiando el peso de un pie a otro. Antes era `Idle.fbx`, que levantaba los pies hasta 31 cm y hacía "jueguitos" (parecía que bailaban).
- Los bucles (quieto, arquero, etc.) funden sus últimos 12 cuadros con el primero: no hay salto al repetirse.

## v0.6 — Transiciones y contador de rendimiento
- **Contador de FPS (F4)**: FPS promedio, FPS del peor 1 % (los "tirones"), milisegundos por cuadro, calidad gráfica y resolución. También `-- --fps`.
- **Transiciones más suaves** (solo visual: los tiempos del juego no cambian):
  - quieto ↔ trote ↔ carrera ↔ sprint se mezclan en 0,28 s y no "tiritan" cuando la velocidad está justo en el límite (espera 0,12 s antes de cambiar);
  - al volver de un tiro o pase se mezcla en 0,22 s;
  - la velocidad de las piernas cambia de a poco (no a saltos);
  - el cuerpo **se inclina al girar** (hasta 12°) y **hacia adelante o atrás al acelerar o frenar** (hasta 7°).
- Preparado para 4 animaciones nuevas de Mixamo (se usan solas cuando estén en `_externos/mixamo`): `run_to_stop.fbx` (frenar), `hit.fbx` (quemado), `lament.fbx` (el que pierde), `celebrate.fbx` de pie.

## v0.6.1 — Frenar, quemado, lamento y celebración (Mixamo)
- Nuevas animaciones reales: **frenar** (Run To Stop; solo visual, se corta si vuelves a correr), **quemado** (Hit Reaction, ajustada a los mismos 0,6 s de antes), **lamento** (Defeated) y **celebración de pie** (reemplaza la sentada).
- Arreglo en `mixamo_hero.py`: ahora funciona con animaciones bajadas con CUALQUIER personaje de Mixamo (antes solo con el nuestro). Cada hueso se alinea con el que lo sigue en el cuerpo (cadera→columna→cuello…), no con "el primer hijo", que cambia entre esqueletos y torcía el torso.

## v0.7 — Fase H: rendimiento
Medido en el PC de Kurt (RTX 3050 6 GB, ventana 1600x900) ANTES de esta versión: Alta 63 FPS · Media 90 · Baja 113.
- **Alta: luz rebotada horneada (VoxelGI)** en vez de calcularla cada cuadro (SDFGI). Se ve casi igual y cuesta ~23 % menos.
  El horneado está en `assets/environments/barrio_v2/court_gi.res`; si cambia la cancha, volver a correr
  `godot --headless --path . -s tools/court/bake_voxelgi.gd` (tarda menos de 1 segundo).
- **Cancha unida por material**: de ~110 piezas a 15. Las llamadas de dibujo bajan de 501 a 298 (Alta) y de 344 a 219 (Baja).
- **Perfiles en una tabla** (`StreetLook.PROFILES`): luz indirecta, SSIL/SSAO a media resolución, sombras del sol hasta donde
  llega la cámara (40/36/32 m), tamaño del sol más chico en Alta (sombras blandas más baratas).
- **Baja: sombras sin "serrucho"** (misma resolución de sombras que Media).
- **Contador F4** ahora muestra también: GPU ms (tarjeta de video), CPU ms (procesador), dibujos, objetos y triángulos.
- **F11**: pantalla completa.
- Modo medición para pruebas: `-- --autoplay --bench` juega 12 s y escribe el promedio en la consola.
- Los personajes se ven igual en las tres calidades.

## v0.7.1 — Fase H, parte 2 (medido con el Perfilador Visual en el PC de Kurt)
Medición en Alta (RTX 3050 6 GB **Laptop**, 1600x900): ~16,4 ms de GPU. Lo más caro: pasada sólida 5,0 ms,
**pre-pasada de profundidad 3,6 ms** (inflada), transparentes 1,7 ms, SSIL 1,3 ms, MSAA 1,0 ms.
- **Causa principal encontrada: las 31 texturas de la cancha estaban sin mipmaps y sin comprimir.** La tarjeta leía
  imágenes 2K completas incluso para el piso o la reja a 15 m. Ahora: mipmaps + compresión de video (VRAM) en las
  grandes; las finas (líneas de la cancha, máscara de pintura) con mipmaps sin comprimir; rejas y red sin mipmaps
  a propósito (con mipmaps el alambre "desaparece" de lejos).
- **Rejas y red sin alpha-to-coverage** (era caro en planos tan grandes). El pelo lo conserva.
- **Grafitis y mural**: mezcla simple, sin pre-pasada ni sombra propia.
- **Alta sin SSIL**: la luz horneada ya hace ese trabajo.
- **Contador F4**: el "peor 1 %" ahora mide los últimos 10 segundos (con 1 s era muy ruidoso).
- Costo relativo medido aquí (emulador): Alta 893 → 588 (−34 %), Media 454 → 415, Baja 347 → 327.

## v0.7.2 — Resultado de la Fase H y pantalla completa
Medido por Kurt (RTX 3050 6 GB Laptop, 1600x900, juego dentro del editor):
| Calidad | Antes de la Fase H | Ahora | GPU |
|---|---|---|---|
| Alta | 63 FPS | **113** (peor 1 %: 109) | 7,4 ms |
| Media | 90 | **144** | 5,1 ms |
| Baja | 113 | **143** | 4,5 ms |
(Media y Baja llegan al tope de 144: probablemente la frecuencia de la pantalla.)
- F11 dentro del editor ahora avisa en pantalla: la pantalla completa solo funciona con el juego en su propia
  ventana (instrucciones en `docs/COMO_PROBAR.md`).

## v0.8 — Efectos visuales (solo se ven: no cambian reglas, física ni tiempos)
Todo vive en `scripts/visual/street_vfx.gd` (nodo "Efectos" en `scenes/main/match.tscn`). Los números para afinar
a ojo están arriba del script (`sprint_speed`, `brake_decel`, `strong_kick_speed`, `dive_land_delay`).
1. **Polvo**: los pies levantan polvo al correr rápido, un golpe de polvo al frenar en seco y cuando el arquero
   cae de una estirada.
2. **Patadas**: un estallido chico en la pelota al patear; en los tiros fuertes (no en los pases), una estela blanca que sigue a la
   pelota (una "cinta", no partículas sueltas: así no se ve cortada a alta velocidad). Quemada: estela roja.
3. **La red se infla** donde entra la pelota y rebota unas veces hasta quedarse quieta (~1,6 s). Se mueven los
   vértices de la red desde el script (676 puntos: barato). La red de la cancha ahora está dividida en grilla para
   poder doblarse. Se probó primero con un shader propio, pero colgaba el emulador de pruebas: se descartó para no
   arriesgar.
4. **Chilena**: chispas doradas, destello (luz + brillo que crece y se apaga) y estela dorada más larga y ancha
   (la cámara lenta ya existía).
- `MatchManager` tiene una señal nueva que solo avisa: `goal_scored(posición, velocidad, tipo de patada)`.
- `PlayerVisual.current_anim()`: devuelve la animación actual (la usa el polvo de la estirada).
- Contador F4: la resolución ahora es la de la ventana real.
- Prueba visual: `tools/vfx_test/vfx_test.tscn` (instrucciones dentro del script).

## v0.8.1 — La pelota en las manos del arquero
- Antes la pelota se dibujaba en un punto fijo (1,05 m de alto, 32 cm adelante), aunque las manos de la animación
  estuvieran más abajo: parecía flotando. Ahora la pelota **se dibuja entre las palmas** (huesos de las manos de
  Mixamo), también durante la atajada y la estirada. Al lanzar, vuelve suave a su punto real en ~0,1 s.
- Solo se mueve la malla de la pelota: el punto de juego (`get_hold_point`) no cambia, así que lanzamientos,
  quemadas y reglas quedan iguales. (`Ball._process`, `PlayerVisual.hands_point()`)
- Prueba visual: `tools/vfx_test/vfx_test.tscn -- --vfx_mode=hold`.

## v0.9 — Elegir cámara (tecla C)
La tecla C ahora recorre 4 cámaras: **3/4** (transmisión) → **lateral** → **3ª persona** → **arquero en 1ª persona**.
La elección se mantiene al reiniciar (R) y aparece en pantalla al cambiarla. También: `-- --camera=3/4|lateral|tercera|primera`.
- **3ª persona**: detrás de tu jugador, mirando hacia la pelota. W va hacia donde mira la cámara (los controles ya
  seguían a la cámara, no se tocaron). Cuando la pelota está en tus pies, la cámara se acomoda detrás de ti sin
  apuro. No atraviesa los muros. Se esconde tu "TÚ" para que no tape la vista (el anillo del piso queda).
- **Arquero en 1ª persona** (por ahora solo al arco, como acordamos): por los ojos del arquero, mirando la
  pelota. Con la pelota en las manos mira hacia la cancha (si siguiera la puntería, la vista giraría sin parar).
  Si estás jugando de campo, se ve en 3ª persona y cambia sola cuando te toca ir al arco.
- Partidas solo-IA (`--autoplay`): la 3ª persona sigue al más cercano a la pelota; la 1ª persona, al arquero.
- Ajustes a ojo en `scripts/camera/camera_director.gd` (`tp_distance`, `tp_height`, `tp_fov`, `tp_turn`, `fp_fov`, `fp_turn`).

## v0.9.1 — Cámara con mouse, arquero caminando con la pelota, 1ª persona sin ver la cabeza
- **Cámaras cercanas con mouse**: la 3ª persona ya no sigue a la pelota; la giras tú con el **mouse**, el **stick
  derecho** o **Q/E** (arriba/abajo también). En la 1ª persona del arquero se mira igual. El mouse queda atrapado en
  la ventana mientras usas estas cámaras; **Esc** (pausa) lo suelta y un **clic** lo vuelve a atrapar. Al entrar a
  la cámara (o al llegar al arco en 1ª persona) mira hacia donde mira el jugador / hacia la cancha.
  Ajustes: `mouse_sens` y `stick_turn` en `scripts/camera/camera_director.gd`.
- **1ª persona sin ver la cabeza por dentro**: antes la cámara "se quedaba atrás" al avanzar y quedaba dentro de la
  cabeza. Ahora va pegada al cuerpo (solo se suaviza el movimiento de la cabeza, no el avance), justo delante de la
  cara, y no dibuja lo que está a menos de 12 cm.
- **El arquero camina con la pelota**: antes se deslizaba con los pies quietos (pose de "sostener").
  Ahora usa `keeper_carry`, que se arma al cargar el modelo: piernas del trote + brazos y tronco sosteniendo la
  pelota (`PlayerVisual._make_carry`). Solo cambia la animación: la velocidad y las reglas son las mismas.
- Prueba visual: `tools/vfx_test/vfx_test.tscn -- --vfx_mode=carry --autoplay --camera=primera`.

## v0.9.2 — Quemar apuntando libre, paso lateral del arquero, mirar los pies en 1ª persona
- **Apuntar libre con el arquero** (la flecha en el piso al sacar o quemar). Antes, con teclado solo había
  8 direcciones (recto, de lado o diagonal). Ahora:
  - **Teclado**: la flecha *gira* hacia la tecla que aprietas (130° por segundo) y se queda donde la sueltas.
    Para apuntar fino: toques cortos. (`KEY_AIM_TURN` en `player.gd`.)
  - **Mouse**: la flecha apunta hacia el puntero (cámaras 3/4 y lateral) o hacia donde mira la cámara
    (3ª y 1ª persona). Gana el último que usaste: mouse o teclas.
  - **Stick**: igual que antes, directo en cualquier ángulo.
  - Solo cambió cómo se apunta: la fuerza, la puntería del lanzamiento y las reglas de quemar son las mismas.
  - `PlayerCommand` tiene dos datos nuevos: `aim` (dirección exacta) y `move_digital` (si viene de teclas).
- **Paso lateral del arquero** (`goalkeepersidestep.fbx` → `keeper_side`): al acomodarse despacio sin pelota
  ya no se desliza. De lado = paso lateral (hacia la derecha se reproduce al revés); adelante/atrás = trote.
  Los 6 modelos se regeneraron (23 animaciones cada uno). En `mixamo_hero.py` cada animación puede decir
  cuántos cuadros fundir al repetirse (5º valor); el paso lateral usa 2 porque es un ciclo corto y exacto.
- **1ª persona mirando hacia abajo**: ahora se ven los pies, no la polera. Al bajar la vista, la cámara se
  adelanta hasta quedar delante del pecho (hueso Spine2), aunque el arquero esté agachado. Se puede mirar más
  abajo (hasta 85°).
- Prueba visual: `--vfx_mode=side` (paso lateral + mirar abajo).

## v0.9.3 — 1ª persona: sin cabeza propia
- Al mirar muy abajo se veía la propia cabeza desde arriba. Ahora, en 1ª persona, la cabeza del arquero
  (con pelo, cejas y pestañas) se achica a cero **después** de la animación (`scripts/player/head_hider.gd`,
  un `SkeletonModifier3D`). Se ven el cuerpo, las piernas y los pies, como en la vida real. Solo se ve:
  al salir de la 1ª persona o cambiar de arquero, la cabeza vuelve.

## v0.10 — Fase 8: menús y opciones
**Decisión de Kurt para la Fase 4:** el castigo al perdedor será **el paredón** (el que pierde se para contra el
muro y cada uno le tira un pelotazo desde una marca; puede esquivar).

- **Menú principal** (`scenes/menus/main_menu.tscn`, ahora es la escena con la que parte el juego): "EL 25" con
  la cancha de verdad de fondo, los 6 del barrio esperando cerca del arco y la cámara dando vueltas.
  Jugar · Opciones · Cómo se juega · Salir. Los modelos se cargan en segundo plano: el menú aparece al tiro.
- **Arma tu partido**: tu jugador (en 3D, con barras de velocidad, tiro, puntería y arquero), dificultad de la
  IA, quemar desde 15 / desde 20 / sin quemar, y cámara inicial. Se arma una **copia** de `partida_6.tres` con lo
  elegido (`GameManager.apply_choices`): el archivo del proyecto no cambia. Reglas y física, iguales.
- **Opciones** (desde el menú y desde la pausa): calidad gráfica, pantalla completa, cámara, sensibilidad del
  mouse y contador de FPS (`scripts/ui/options_panel.gd`).
- **Se guarda todo** en `user://ajustes.cfg`: lo de arriba + F2 (dificultad), F3 (calidad), C (cámara) y F4.
  Las partidas de prueba (`--autoplay`, `--bench`, `--shot`...) no guardan nada y se saltan el menú.
- **Pausa** con menú (Esc / P / Start): Continuar · Reiniciar · Opciones · Menú principal. Suelta el mouse.
- **Pantalla final** con botones **Revancha** y **Menú** (antes había que apretar R).
- Estilo común de menús: `scripts/ui/street_ui.gd` (paneles y botones como el marcador) y `scripts/ui/choice_row.gd`
  (fila "◀ valor ▶": mouse, flechas o cruceta). Todo se maneja con mouse, teclado o mando.
- Opciones nuevas para revisar: `-- --partido`, `--jugador=pato`, `--pausa-en=5`, `--final-en=5`,
  `--menu_capturas=carpeta` (recorre el menú y guarda capturas).

## v0.10.1 — Logo del menú = grafiti del muro
- El título del menú ahora es el mismo grafiti "EL25" que está pintado en el muro de la cancha
  (`assets/ui/logo_el25.png`). Sale del mismo generador y con la misma semilla (letras idénticas), pero sin el
  desgaste del spray para que se vea nítido (`gen_demo_textures.py`, opción `wear=False`).

## v0.11 — Fase 4: el paredón
Como lo decidió Kurt: el que pierde se para **de frente contra el muro del fondo, delante del grafiti EL25**,
y cada uno de los que se salvaron le tira **un pelotazo desde unos 7 m**, por turno.
- **Si perdiste tú**: te mueves de lado (paso lateral, A/D o stick) y te puedes **tirar** con la estirada del
  arquero (I + dirección; 1 s de espera entre estiradas).
- **Si perdió otro**: en tu turno (vas segundo) apuntas con el mouse, A/D o el stick y **mantienes K** para cargar
  (como la quemada: más fuerza = más rápido pero menos preciso; la mira se agranda). Los demás tiran solos.
- La IA que pierde mira la pelota y a veces se tira a tiempo (más seguido si es buena al arco o la IA es difícil).
  La IA que tira a veces "lee" la estirada y apunta a un lado: tirarse no es seguro.
  Con reflejos perfectos, en las pruebas te dan 1 a 3 de 5.
- Avisos en cada tiro ("¡LE DIERON! 2 de 3", "¡LA ESQUIVÓ!") y al final: "Pierde Pato · Paredón: le dieron 3 de 5",
  con **Revancha** y **Menú**. R reinicia y Esc pausa en cualquier momento.
- Se puede apagar en *Arma tu partido* ("Paredón al que pierde: Sí/No"); se guarda.
- Pasa **después** del partido: no cambia ninguna regla del 25. El código está en `scripts/gameplay/paredon.gd`
  (todos los números para afinar están arriba del archivo). `MatchManager` lo arranca tras la celebración.
- Prueba: `tools/vfx_test/vfx_test.tscn -- --vfx_mode=paredon --vfx_perdedor=ia|humano`.

## v0.11.1 — Paredón: de espaldas, quieto, sin atajar
Pedido de Kurt después de probarlo: el que pierde no debe poder atajar (la estirada parecía una atajada).
- El perdedor se para **de espaldas**, mirando el grafiti EL25, y **no se mueve**: sin paso lateral, sin estirada.
  La IA que pierde tampoco esquiva. Solo aguanta.
- **Si perdiste tú**: la cámara queda en **3ª persona detrás de ti**, mirando al muro. Los que tiran quedan atrás
  y no los ves: solo el aviso "¡Ahí va Nico!" y el pelotazo (con un sacudón de cámara si te dan).
- Si perdió otro, todo igual: en tu turno apuntas y cargas con K.

## v0.12 — Fase 6: multijugador local (hasta 6 en el mismo PC)
- **Unirse**: en *Arma tu partido*, cada uno aprieta **START / OPTIONS** en su mando (PlayStation o Xbox).
  Con su mando: **L1 / R1** (LB / RB) cambia de jugador y **SELECT / SHARE** sale. Si dos quieren el mismo
  personaje, se intercambian.
- **El teclado**: es J1 por defecto (con mouse). Si juegan solo con mandos, en la fila "Teclado" elijan
  "No juega" y J1 pasa a ser el primer mando. Con **un solo jugador**, teclado y primer mando sirven a la vez
  (como siempre).
- **En la cancha**: cada humano tiene su color (J1 amarillo, J2 celeste, J3 rosado, J4 verde, J5 naranjo,
  J6 lila) en el anillo y en la etiqueta ("J2 Feña"); los avisos dicen "Feña (J2) al arco".
  Con un solo jugador sigue diciendo "TÚ".
- **Cada mando maneja solo a su jugador** (`InputManager.configure_players`). El mouse es solo del jugador del
  teclado (apuntar del arquero y paredón).
- **Cámara**: con 2 o más humanos se usa la de transmisión (3/4 o lateral); la 3ª/1ª persona sigue a uno solo,
  así que queda para cuando juegas solo.
- **Paredón**: cada humano tira su turno con su propio mando; la mira tiene su color.
- Reglas, física e IA: sin cambios. Lo que eliges se mantiene mientras el juego está abierto (los mandos
  pueden cambiar de número entre una vez y otra, por eso no se guarda la sala).
- Para probar sin mandos: `-- --humanos=3` (teclado + mandos 0 y 1, entra directo al partido).

## v0.13 — Fase 5 (balance), parte 1
Kurt ordenó lo que se ve raro de más fácil a más difícil: 1) flecha del arquero, 2) cámara cercana que siga la
pelota, 3) atajar más "humano" (tipo FIFA), 4) más canchas (pasto sintético, calle con autos).
- **1. Sin flecha del arquero**: al apuntar con la pelota en las manos ya no aparece la flecha ni el anillo del
  compañero elegido: delataban a todos dónde iba a lanzar. Solo se ve hacia dónde se gira el arquero.
  (`Player.SHOW_KEEPER_AIM`, por si algún día se quiere de vuelta.)
- **2. La 3ª y 1ª persona siguen la pelota solas** para no perder el hilo. Con el mouse, stick derecho o Q/E
  la corriges; al soltar, en 1,5 s vuelve a seguir la pelota (`follow_turn`, `manual_hold` en
  `camera_director.gd`). Con la pelota en tus manos mira a la cancha.
- **3. Atajar como persona (tipo FIFA)** — decidido por Kurt: botón + estirada para el humano; la IA ataja
  menos en el aire según la dificultad.
  - **Arquero humano**: ya no ataja solo. **J / ✕ = atajar**: hay que apretarlo justo antes de que llegue la
    pelota (lo mejor, ~0,1 s antes). **I + dirección = estirada** hacia donde va la pelota.
    Si no hace nada (o muy a destiempo), **la pelota le rebota en el cuerpo**: no la agarra.
    Un poco a destiempo = la desvía. Tiros rápidos o altos piden más precisión. Las pelotas lentas que
    ruedan las recoge solo (como en FIFA).
  - Prueba (12 tiros por caso): sin hacer nada 0 atajadas · a tiempo 10 · muy temprano 0 · estirada al lado
    correcto a tiempo 8. (`tools/vfx_test/arquero_prueba.tscn`)
  - Se corrigió de paso un error de cálculo: el arquero se penalizaba como si toda pelota pasara al borde de
    su alcance; ahora cuenta a qué distancia de él pasa de verdad (solo en el arquero humano).
  - **Arquero IA**: una pelota en el aire (sin bote, la que manda al que tiró al arco) la agarra menos:
    Fácil ×0,6 · Normal ×0,78 · Difícil ×0,95 de lo que la agarraba antes (`Player.AI_AIR_CATCH`).

## v0.14 — Fase 5, parte 2: cancha de PASTO SINTÉTICO (de noche)
Primera cancha nueva (Kurt eligió empezar por esta). Decisiones tomadas por mí mientras Kurt prueba
(se pueden cambiar): **de noche con focos**, como la típica cancha de arriendo; **mismas medidas y reglas**
que el barrio (20 x 13, arco igual): solo cambia lo que se ve.
- **Se elige en *Arma tu partido*** → fila "Cancha" (Barrio de día / Pasto sintético de noche). El fondo del
  menú cambia a la cancha elegida. Se guarda. Para probar: `-- --cancha=sintetico`.
- **La cancha**: pasto con franjas de corte y desgaste frente al arco, líneas blancas, tablas de 1,1 m con
  publicidad inventada ("CANCHAS EL 25", "ARRIENDO POR HORA", "KIOSKO DON TITO", "VAMOS QUE SE PUEDE"),
  reja alta atrás y en los extremos (del lado de la cámara solo tablas, para no tapar el juego), 4 torres de
  focos, camarín con kiosko, edificios con ventanas prendidas. ~10.000 triángulos, 13 objetos (liviana).
  `tools/court/build_court_sintetico.py` (Blender) + `tools/court/gen_sintetico_textures.py` (texturas).
- **Luz de noche**: cielo oscuro con resplandor de ciudad, luna suave sin sombras y **4 focos** con sombras
  según la calidad (Alta: 4 · Media: 2 · Baja: ninguna). En Alta, un poco de neblina que atrapa la luz.
  (`StreetLook.make_night_environment`, `Court._add_floodlights`.)
- **En el pasto no hay polvo**: al correr saltan **granitos de caucho negro** que caen.
- El marcador dice la cancha ("EL 25 · SINTÉTICO"). El paredón se hace contra las tablas del fondo.
- `court.gd` ahora tiene una lista de canchas (`Court.COURTS`): agregar la de la calle será sumar una entrada.
- Pendiente: hornear la luz rebotada (VoxelGI) de esta cancha para Alta; por ahora va sin ella.

## v0.15 — Fase 5, parte 3: cancha CALLE (pasaje chileno, con autos)
Pedido de Kurt: arco = portón de garaje, ambientado en una calle de Chile; que a ratos pasen autos con aviso
y que te puedan atropellar si no te sales; mismas reglas. Decisiones mías (se pueden cambiar): **de día**,
**un pasaje de villa cerrado con reja en un extremo**, y una **calle que lo cruza** por donde pasan los autos.
- **Se elige en *Arma tu partido*** → "Cancha" → Calle (pasaje chileno). Para probar: `-- --cancha=calle`.
- **El arco**: el portón verde de lata de la casa del fondo ("NO ESTACIONAR — SALIDA DE VEHÍCULOS", con marcas
  de pelotazos). Delante tiene una cochera techada: los dos pilares son los palos, la viga es el travesaño y las
  rejas de los lados son los costados (calzan con las colisiones de siempre: el arco no cambió). Con el gol,
  **el portón se sacude**.
- **El pasaje**: asfalto con parches, grietas y manchas de aceite, veredas de palmetas, líneas de PARE, paso de
  cebra, área y marcador "25" dibujados con tiza, un luche en la vereda. Casas pareadas de colores con
  antejardín y reja, protecciones en las ventanas, techos de teja o zinc, el **almacén de la esquina**
  ("ALMACÉN LA ESQUINA · PAN AMASADO · BEBIDAS"), letrero "SE VENDE", señales PARE y "NIÑOS jugando",
  letreros azules de calle (PJE. LOS AROMOS / CALLE LAS ACACIAS), postes y cables (solo en la vereda del
  fondo, para no tapar la cámara), árboles y, al fondo de la calle, **la cordillera nevada**. Nada de marcas reales.
  ~19.000 triángulos, 26 objetos. `tools/court/build_court_calle.py` + `tools/court/gen_calle_textures.py`.
- **Los autos** (`scripts/gameplay/traffic.gd`, modelos en `tools/court/build_autos.py`): sedán, hatchback,
  **colectivo** negro con letrero de techo y **furgón escolar** amarillo. El primero viene a los 12-20 s de juego
  y después cada 18-32 s (solo mientras la pelota está en juego).
  1. **Aviso**: el auto aparece al fondo de la calle, el HUD grita "¡AUTOOO! ¡Sálganse de la calle!" y la calle
     se pinta con **franjas amarillas y rojas** que pestañean. Hay ~3,3 s para salirse.
  2. **Pasa** a ~40 km/h. Al que sigue en la franja **lo pasa a llevar**: sale disparado de lado, cae y queda
     **2,4 s en el suelo**. No cambia el puntaje (mismas reglas). A la pelota la manda lejos.
  - La IA se sale sola, pero a veces alguno **no escucha** el aviso (Fácil 22 %, Normal 10 %, Difícil 3 %).
  - En el fondo del menú también pasan autos (sin aviso ni atropellos).
- El paredón en esta cancha se hace contra la cortina del almacén.
- Para probar el tráfico rápido: `-- --cancha=calle --auto-en=3` (el primer auto a los 3 s).
- Pendientes: no hay sonido en el juego todavía (bocina, motor); luz rebotada horneada (VoxelGI) para Alta.

## v0.15.1 — Arreglos de la Calle (lo que vio Kurt)
- **El juego se quedaba pegado cuando venía el auto.** Lo reproduje: Godot se trababa para siempre preparando
  el material de los letreros del colectivo y del furgón (textura con brillo propio + dos caras). Ese material
  ahora es simple (solo la textura) y ya no se traba. Además, los 4 autos se arman una sola vez al cargar la
  cancha y se dibujan unos cuadros escondidos bajo el suelo, para que la tarjeta de video prepare sus
  materiales antes de jugar (sin tirones); después se reutilizan.
- **El letrero del almacén atravesaba el techo.** El almacén ahora tiene la fachada típica de negocio de barrio:
  sube como frontón sobre un techo plano de zinc y el letrero va pintado ahí. Letrero nuevo rojo con letras
  amarillas: "ALMACÉN LA ESQUINA — PAN AMASADO · BEBIDAS · WEAS PAL PAN".
- **Caballete en la vereda** (inspirado en la foto que mandó Kurt): ALMACÉN LA ESQUINA, con la lista
  PAN CALIENTITO, MARRAQUETA, HALLULLA, WEAS PAL PAN, ABARROTES, CECINAS, LÁCTEOS, HUEVOS, CONFITES,
  BEBIDAS HELADAS y "HAY PAN". Está en la vereda de la calle que cruza, fuera de la cancha (no estorba).

## v0.15.2 — Paredón: el que pierde se queja, se repone y puede esquivar (pedido de Kurt)
- Antes, si te daban un pelotazo, el personaje quedaba **pegado para siempre en la pose del golpe**. Ahora:
  golpe (0,6 s) → se queja del dolor (~1,6 s, animación de lamento) → se repone y vuelve a estar parado.
- **El que perdió ahora se puede mover de lado a lado, pegado al muro**, para que no le lleguen los
  pelotazos: A/D o el stick (sigue de espaldas, mirando el muro; no ataja ni se tira). Mientras se queja no
  se puede mover. La IA que pierde también se mueve (más rápido en Difícil: 1,2 / 1,8 / 2,4 m/s).
- Los que tiran apuntan a donde está el que perdió cuando patean: si te mueves a tiempo, te salvas.
- `scripts/gameplay/paredon.gd` (solo el paredón; el partido y las reglas no cambian).

## v0.16 — Fase 5, parte 4: cancha "LA JOYA DEL PACÍFICO, VALPARAÍSO"
Hecha con el documento de Kurt (estudio de Valparaíso) y la propuesta aprobada el 8-dic ("EL 25 — Propuesta
cancha Valparaíso"): investigación → propuesta → blockout aprobado → modelado definitivo. Decisiones de Kurt:
**atardecer**, **la bahía al costado** (pasado el arco), **arco de multicancha con red**, **ascensor que sube y baja
despacio**, la Calle se queda como está, nombre "La joya del Pacífico, Valparaíso".
- **Se elige en *Arma tu partido*** → "Cancha". Para probar: `-- --cancha=valparaiso`.
- **El juego no cambia**: mismas medidas (20 x 13), mismo arco y red en x = 9,6, mismos límites, cámara, reglas,
  jugadores, pelota e IA. El paredón se hace contra el mural del muro del fondo (en el mismo lugar de siempre).
- **La cancha**: multicancha de cemento pintada azul petróleo y gastada, sobre una terraza de hormigón colgada
  en el cerro, con muros de contención con chorreado de humedad, reja arriba, baranda al borde, muro bajo y
  gradas del lado de la cámara, y líneas propias con "LA JOYA DEL PACÍFICO".
- **Las casas porteñas** (≈60 con todo el detalle, el resto simplificadas a la distancia): calamina pintada de
  colores con su ondulado, óxido y chorreado (shader nuevo `painted_siding.gdshader`); zócalos, esquineros y
  cornisas blancas; ventanas de guillotina con marco, alféizar y cortinas; puertas con peldaño; miradores
  vidriados en voladizo; balcones con baranda; ampliaciones de zinc; techos de teja o zinc rojo/verde; azoteas
  con estanque; chimeneas, antenas y bajadas de agua; casas colgadas sobre pilares en la ladera; la casona
  oscura con torreón como punto de referencia.
- **Barrio vivo**: escalera de colores con baranda, postes de hormigón con muchos cables (solo atrás y a los
  costados: no cruzan la cámara), faroles prendidos (luz cálida chica en Media y Alta), árboles, el almacén
  "EL MIRADOR" (pan amasado, sopaipillas, weas pal pan), letrero "PJE. LAS GAVIOTAS".
- **Murales originales**: en el muro del paredón, la bahía al atardecer con un barco, cerros de casitas,
  gaviotas y "25 LA JOYA"; en una culata del cerro, una ballena sobre los cerros. Ninguno copia una obra real.
- **El ascensor "LA JOYA"** (inventado, inspirado en los históricos): caseta con letrero, vía inclinada sobre
  pilares y un carro rojo de madera que baja al plan, espera y sube (`scripts/visual/valparaiso_ambience.gd`).
- **La bahía al costado**: la ladera cae al plan; muelle con grúas pórtico, contenedores, tres barcos, el mar
  (shader barato `bahia.gdshader`) y los cerros de Viña del Mar al otro lado.
- **Luz de atardecer** propia de esta cancha (`StreetLook.make_sunset_environment` / `add_sunset_lights`):
  sol bajo y naranjo desde el mar, cielo generado (sin edificios en el horizonte) y bruma marina suave.
  Las otras canchas no cambian.
- ~57.000 triángulos y ~60 objetos (todo unido por material). Herramientas: `tools/court/build_court_valparaiso.py`,
  `tools/court/gen_valparaiso_textures.py`; capturas: `tools/vfx_test/valpo_vistas.tscn`.

## v0.16.1 — Valparaíso, segunda pasada (lo que vio Kurt)
- **Calles de verdad, no tierra.** Los cerros de Valparaíso se habitan ganándole suelo a la pendiente con
  terraplenes y muros de contención, con calles que siguen el cerro y escaleras que las unen. Así quedó:
  - Cerro del fondo: **6 calles en terrazas** (las 2 de abajo de adoquín, las de arriba de asfalto), con vereda
    y solera; cada fila de casas se para al lado de arriba de su calle; **muros de contención** con pretil entre
    una calle y la siguiente; **escaleras** entre las casas que unen cada calle con la de arriba.
  - La escalera de colores ahora llega a la **Calle Subida** (adoquín), que baja hacia la cámara con casas a un lado.
  - Junto a la cancha (−X), casas paradas sobre los muros mirando la cancha; abajo, una plazuela de adoquín.
  - Hacia la bahía (+X), **5 terrazas** que bajan al plan, cada una con su calle y su fila de casas mirando al mar.
  - Del lado de la cámara, dos calles más abajo con casas de un piso (no tapan el juego).
  - La caseta del ascensor quedó en la calle de atrás; la vía baja por una quebrada.
- **El mar**: olas de verdad (dos capas de normales que se mueven, generadas en Godot), más calmas a lo lejos,
  reflejo del cielo y el **camino de luz del sol** sobre el agua.
- **El sol se pone en el horizonte**, justo sobre un barco fondeado, con su resplandor. Es una segunda luz que solo
  dibuja el sol en el cielo: el sol que ilumina la cancha sigue más alto (si no, el cerro la dejaba a la sombra).
  Al oeste quedó mar abierto (los cerros de Viña quedaron solo hacia el norte).
- **El barco que aparecía y desaparecía**: tenía las caras al revés (se veía solo desde algunos ángulos). Ahora
  todas las mallas hechas a mano se arreglan solas (normales hacia afuera).
- **Árboles con forma**: tronco torcido con ramas y copa de varios racimos con hojas (tarjetas con textura de
  hojas que dejan pasar el sol), y **palmeras**. Solo se plantan donde no hay casas (antes había uno sobre un edificio).
- Las casas lejanas siempre tienen techo o azotea (antes algunas mostraban la fachada estirada arriba).

## v0.16.2 — Valparaíso: ascensor, horizonte de mar y carga fluida (lo que vio Kurt)
**Valparaíso** (`tools/court/build_court_valparaiso.py`, `scripts/visual/street_look.gd`):
- Ascensor: ya no atraviesa muros. El carro ahora es como los de verdad (piso plano y base escalonada que sigue la
  pendiente) y se despejó su camino: la fila de casas 0 termina antes de la caseta (caseta corrida 0,8 m), la estación
  de abajo corrida 0,6 m, sin edificios del plan en la llegada y sin los 2 cables bajos que lo cruzaban. El constructor
  ahora REVISA solo el recorrido completo del carro y avisa si algo lo toca (`ASCENSOR_CHOQUES 0`).
- Se quitaron los árboles y la palmera del corredor del ascensor (uno quedaba flotando).
- Horizonte: todo mar. Sin los cerros de Viña; el agua llega hasta la línea del horizonte con un "borde" lejano de
  mar (a 3,5 km), y el cielo bajo el horizonte tiene color de mar. El sol quedó tocando el horizonte (el mar tapa
  su parte de abajo: se está escondiendo).
- El sol se pone un poco más a la derecha (≈ 20° desde el arco): antes la caseta del ascensor lo tapaba desde la
  cancha. El barco rojo, más cerca (≈ 250 m) y justo en el camino de luz bajo el sol: se ve a contraluz.

**Carga sin trabas** (`scripts/ui/loading_screen.gd` nuevo, `autoload/game_manager.gd`, `scripts/ui/main_menu.gd`):
- Pantalla de carga (EL 25 + nombre de la cancha + barra + pelota girando) al entrar al partido y al volver al menú:
  carga el modelo de la cancha y su luz horneada en otros hilos, luego la escena; después sigue tapando hasta que los
  cuadros salen parejos (la tarjeta de video preparando los sombreadores) y se desvanece.
- Al abrir el juego también tapa el menú mientras su cancha se prepara.
- Menú, "Cancha": ya no carga cada cancha por la que pasas con las flechas. Espera 0,35 s a que dejes de cambiar,
  carga en segundo plano ("Cargando cancha..." abajo a la derecha) y recién ahí cambia.
- El menú deja cargando de fondo todas las canchas; quedan guardadas (GameManager.keep), así que cambiar de cancha
  y jugar después es casi inmediato. (La escena del partido no se carga en otro hilo: probado, junto con la carga
  de los personajes podía trabar el juego para siempre.)
- Materiales de las canchas guardados por cancha y calidad (`StreetLook._mat_cache`): volver a una cancha no vuelve
  a cargar texturas ni a compilar sombreadores.
- Las partidas de prueba (--autoplay, --shot...) cambian de pantalla directo como antes; `--pantalla-carga` la activa.
- Herramienta: `tools/vfx_test/carga_tiempos.tscn` mide cuánto tarda cada parte de cargar cada cancha.

## v0.17 — Valparaíso hasta el horizonte + SONIDO (lo que vio Kurt)
**Por qué no se veía el mar lejano ni el barco en el juego** (en las capturas sí): la cámara del partido dibuja
solo hasta 200 m (`match.tscn`, far = 200; bien para las otras canchas). Más allá no se dibujaba nada y se veía el
color del cielo como una "pared"; el barco (a ~250 m) aparecía a pedazos al acercarse. No era la tarjeta de video.
- `scripts/visual/valparaiso_ambience.gd`: SOLO en Valparaíso la cámara activa ve hasta 4,5 km (VIEW_FAR). No se
  tocó la cámara ni las otras canchas. La herramienta de capturas ahora usa far = 200 como el juego, para que esto
  no vuelva a pasar sin verse.

**Cerro vecino y costado** (`tools/court/build_court_valparaiso.py`): hacia el lado de la cámara (+Z) el terreno
se acababa y se veía vacío. Ahora, al otro lado de la quebrada sube el CERRO VECINO lleno de casas (filas mirando
a la cancha), con un SEGUNDO ASCENSOR por el medio (vía, pilares, estaciones arriba y abajo; el carro sube y baja
solo, con su propio ritmo). También más casas en el costado -X y más arriba en el cerro del fondo; el plan y la
costanera siguen hacia el norte. El terreno lejano usa una malla más gruesa (barato). ~97.000 triángulos en total.

**Sonido** (nuevo: `scripts/audio/sound_board.gd`, `tools/audio/gen_sounds.py`, `assets/audio/*.wav`):
- Todos los sonidos están sintetizados por código (no hay grabaciones de terceros). Son de calidad "prueba":
  cualquier archivo de `assets/audio/` se puede reemplazar por una grabación real con el mismo nombre.
- Pelota: patada (normal/fuerte), pase, cabezazo, bote, golpe en el muro, reja que tiembla, red en el gol,
  atajada, pelotazo a una persona. Los choques se detectan por el cambio brusco de velocidad de la pelota: la
  física y el juego no cambian.
- Partido: pito cuando se puede quemar, triple pitazo al final, aplausos del barrio en los goles y en las
  jugadas lindas, bocina y motor del auto que pasa en la Calle (el sonido va pegado al auto).
- Ambiente por cancha (también de fondo en el menú, más bajo): barrio (ciudad, pajaritos, un perro lejos),
  Sintético de noche (grillos), Calle (ciudad, pajaritos, perro), Valparaíso (mar, gaviotas, sirena de barco a lo
  lejos, motor y campana de los dos ascensores).
- Menú: "tic" al moverse y al elegir.
- Opciones -> "Volumen" (Sin sonido / 25 / 50 / 65 / 80 / 100 %), se guarda.
- `--sonido-log` escribe cada sonido en la consola (pruebas).

## v0.17.1 — El cerro de enfrente, como el del fondo (pedido de Kurt)
El lado de la cámara (+Z) ahora es un CERRO DE VERDAD, espejo del cerro del fondo (`build_court_valparaiso.py`):
- 5 terrazas que SUBEN (calle + fila de casas cada 10,5 m, +4,6 m por fila; la 1ª calle queda a -2,4, detrás
  de las casas bajas del lado de la cámara), con muros de contención, pretiles, veredas y adoquín abajo/asfalto
  arriba. Las dos primeras filas con casas porteñas detalladas (ventanas, balcones, calamina de colores, techos);
  más arriba casas simples, y el cerro sigue lleno de casas lejanas.
- Escaleras entre las calles en x = -16 (la primera tramada de colores) y x = 12, con barandas.
- El segundo ascensor ahora sube por un corredor entre las terrazas (de la 1ª calle a la 5ª), con alero en la
  parada de abajo y caseta con letrero arriba. Control automático: `ASCENSOR2_CHOQUES 0`.
- Postes con cables por la 1ª y 2ª calle, y 4 faroles más (con su luz en Media/Alta).
- No tapa la cámara del partido: las casas empiezan detrás (z ≥ 34) y más abajo de donde va la cámara.
- ~113.000 triángulos en total (antes ~97.000).

## v0.17.2 — Reposo pasivo de los personajes (pedido de Kurt)
Antes, quietos, todos hacían el mismo "quieto de fútbol" (rebotando con piernas y brazos), todos a la vez.
Ahora se quedan como gente esperando en la cancha (nuevo `scripts/player/idle_poses.gd` + `player_visual.gd`):
- 7 versiones de reposo: respirando y cambiando el peso de pie mirando alrededor, brazos cruzados, manos en la
  cintura, inflando un chicle (con globo rosado que crece y revienta), mirando por encima del hombro, estirándose
  con los brazos arriba y rascándose la nuca.
- Cada personaje elige al azar, a su propio ritmo (velocidad ±12 %) y partiendo en un momento distinto: nunca
  van sincronizados. Primero respira un rato; los gestos vienen después.
- En el partido: recién detenido solo respira; los gestos aparecen si se queda quieto más de 3 s
  (`GESTURE_DELAY_MATCH`). Apenas se mueve, vuelve a trotar/correr como siempre. El arquero en el arco sigue con
  su postura de arquero (para que se lea que está atajando).
- En el menú, el jugador del fondo que antes esperaba "de arquero" ahora también está en reposo.
- No hay animaciones nuevas en los modelos: se arman al cargar (una vez por personaje, ~70 ms) diciendo dónde
  van manos, pies y cabeza, sobre el esqueleto Mixamo. No cambia nada del juego, solo cómo se ve.
- Prueba visual: `tools/vfx_test/reposo_prueba.tscn` (los 7 reposos lado a lado; `--cerca` para verlos de cerca).

## v0.17.3 — Reposos de Mixamo (los que bajó Kurt)
Los reposos hechos por código tenían brazos que se metían en el cuerpo. Ahora son animaciones reales de Mixamo:
- 10 reposos (en `_externos/mixamo/reposo/`, no se suben a Git): respira, aburrido, bostezo, cintura, contento,
  3 estiramientos distintos, mirar y cambiar el peso de pie; más "chicle" (respirar + el globo rosado).
- `tools/hero/reposo_mixamo.gd` los pasa al esqueleto de cada jugador (mismo método que `mixamo_hero.py`: pose T
  de Mixamo -> pose A nuestra, cadera proporcional al tamaño, dedos relajados, ciclos sin salto) y guarda
  `assets/characters/players/<id>_reposo.res` (~360 KB cada uno). No hubo que regenerar los modelos.
  Para agregar más: dejar el .fbx en `_externos/mixamo/reposo/`, abrir Godot (importa el .fbx) y correr
  `godot --headless --path . -s tools/hero/reposo_mixamo.gd`. El nombre del archivo es el nombre del reposo.
- `player_visual.gd` los carga y los elige al azar como antes: tranquilos (respira, peso) y gestos (los demás)
  después de un rato; cada personaje a su ritmo y desfasado. Si falta el .res, usa los reposos por código.
