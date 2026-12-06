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
  - Jugador: **instancia** de `escenas/pruebas/jugador/jugador.tscn` (antes `pj`; en `Testing3d.tscn` el nodo de la instancia todavía se llama `pj`, se puede renombrar a mano). Persona de 1,70 m: se ve el **modelo 3D** `Cuerpo/Modelo` (hombre pelado, polera azul); el cilindro verde `Cuerpo/Malla` y la `Nariz` siguen ahí pero ocultos. `Cuerpo/Zonas` (zonas_toque.gd) calcula y dibuja 7 zonas: pies, taco (detrás), rodilla, pecho (rojo: solo amortigua), frente (cabeza delante), cabeza (encima) y volea (rosada). Teclas (Mapa de entrada, según la cámara): **P1** WASD, Espacio salta, K dominar (también levanta), L pase, J remate · **P2** flechas, Num0 salta, Num1 dominar, Num2 pase, Num3 remate · **P3** T F G H, Y salta, V dominar, B pase, N remate · **Atajar** (al arco): P1 I, P2 Num5, P3 C. Los golpes salen al **soltar** (mantener = carga). `p1_levantar` (U) existe pero ningún script la usa. Hijos: `Control` (control_teclado_mando.gd), `Golpes` (Dominar, Pase, Remate en `jugador/golpes/`; pase y remate comparten `golpe_dirigido.gd`), `Feedback` (dominadas y último golpe arriba a la izquierda, `escenas/pruebas/feedback/`), `Pies` y `CuerpoFisico` (empujan la pelota). La cámara 1A cuelga de él.
  - **Modelos 3D** (`escenas/pruebas/jugador/modelo/`, Quaternius, CC0): `modelo_persona.gd` carga hombre o mujer, pelo (pelado/corto/moño), barba, polera y zapatillas de color (`polera.gdshader`, pinta según los huesos) y anima quieto / trotar / en el aire según la velocidad de su `cuerpo`. Solo es visual: la física (Pies, CuerpoFisico, zonas) no cambió. Las animaciones gratis **no traen patada**. El nodo `Modelo` va a la altura de los pies y su −Z es "adelante".
  - `pj2` = **PLAYER 2** y `pj3` = **PLAYER 3**: otras **instancias** de `jugador.tscn` (los tres pueden ser jugador o arquero). pj2: `Control.prefijo = "p2_"`, mujer con moño y polera naranja, contador en y = 262. pj3: `prefijo = "p3_"`, empieza al arco (`al_arco`), pelo corto, barba y sin polera, contador en y = 319. pj2 sigue en el grupo `"bloque"`.
  - **Al arco** (`jugador.gd` → `al_arco`, `poner_al_arco()`; manos en `ZonaAtajada` = `jugador/zona_atajada.gd`, esfera de 0,9 m en el torso): se mueve y golpea libre como cualquiera, puede tocarla las veces que quiera (sin doble toque), **mantener atajar** la toma con las manos; con la pelota en las manos, pase = **saque** y remate = **quemar** (solo con el marcador en 20–24; si no, saque). Tomarla directo de un tiro de otro (sin pique) = falta del que tiró. Quemar: si le pega en el cuerpo a otro jugador antes de picar, ese va al arco; si pica o sale, no pasa nada. Cuando alguien hace falta, `partida_prueba.gd` reinicia el nivel (todos a su lugar; el marcador no) y el culpable va al arco **con la pelota en las manos**. `escenas/pruebas/arquero/` (el arquero viejo) ya no se usa.
  - `Arco`: **instancia** de `escenas/pruebas/arco/arco.tscn`, pegada a la cara del muro del arco (x = −4,5, z = −14,78). Área de gol 3 × 2 m y área de fuera en todo el muro.
  - La raíz tiene el script `escenas/pruebas/partida/partida_prueba.gd` (árbitro de prueba: gol, fuera, atajada, salida de cancha → reinicia la pelota; faltas "[nombre] AL ARCO" + razón), el panel `PanelDebug/Texto` con altura, rapidez y último evento, y crea por código el **marcador del 25** arriba al centro (`marcador_25.gd`).
  - Capas de choque (Ajustes del proyecto → Nombres de capas): 1 mundo, 2 jugador, 3 pelota, 4 personajes_quietos, 5 pies, 6 cuerpo_jugador. La pelota choca con los pies y el cuerpo del jugador (cuenta como toque), no con su choque de mundo (capa 2).
  - Colisiones del piso y de todos los muros: `BoxShape3D`.
  - `pelota`: **instancia** de `escenas/pruebas/pelota/pelota.tscn` (para cambiar la pelota se edita esa escena, no la principal). Roja, **0,22 m de diámetro** (tamaño real), colisión esférica de radio 0,11. Los scripts leen el radio con `radio()`. Los colores de `pj2` y `arquero` son materiales internos de la escena.
  - Los números de cámara de `docs/ANALISIS_CAMARA.md` asumen otra cancha (20 × 10, arco en x = +10). **No se copian tal cual.**
  - Tres cámaras; se elige cuál se usa con la casilla **Current** (solo una marcada):
    - **cámara 1A** (antes `pj/Camera3D`): pegada al jugador.
    - **cámara 4** (antes `vision4/Pivot/Camera3D`): lateral respecto al arco, mira hacia −X desde x ≈ +10, z = −6, a ~3 m de alto, inclinada ~6° hacia abajo, FOV 40.
    - **cámara 3** (antes `vision 3/Pivot/Camera3D`): aérea trasera, inclinada ~38° hacia abajo, FOV 61, mira de frente al arco con la pared a la izquierda.
- `pj.gd` (raíz) — script viejo del jugador (plantilla de Godot). **Ya no lo usa ninguna escena**; se reemplazó por `escenas/pruebas/jugador/jugador.gd`.
- `escenas/pruebas/<tema>/` — **escenas de testeo** (decisión de Pudú para esta versión, en vez de `entities/` de la arquitectura). Hoy: `jugador/`, `feedback/` (incluye `anillo_carga`: barra circular de carga en los pies, nodo `AnilloCarga` del jugador), `escenarios/` (`escenario_pase.tscn`: instancia Testing3d como `Nivel` y a los 2 s P2 le pasa a P1; se abre y F6), `arco/`, `arquero/`, `partida/` y `escenas/pruebas/pelota/` con `pelota.tscn` + `pelota.gd` (señales `toco_piso` y `toco_cuerpo`, frenado al rodar, tecla R para reiniciar; los pisos deben estar en el grupo `"piso"`), `cemento.tres` (material físico) y `prueba_rebote.tscn` + `prueba_rebote.gd` (banco de pruebas: tecla 1 suelta la pelota desde 2 m y mide los botes, 2 la hace rodar a 5 m/s, 3 la dispara contra `MuroDelgado`; barra negra de 2 m como referencia).
- `TAREAS.md` — **lista ordenada de tareas y decisiones de esta versión.** Se trabaja una tarea a la vez, preguntándole a Pudú en cada paso.
- `material/` y `piso.tres` — materiales de prueba.

Cuando se decida la cámara, el código definitivo se re-implementa siguiendo la arquitectura (regla de prototipos).
