# Mecánicas a conseguir — versión de Pudú (pudu-version/EL25)

> Fecha: 2026-12-05 · Rama: `pudu/dev` · Godot 4.7.2 stable, física Jolt.
> Este documento reúne **todas las decisiones de Pudú** sobre golpes, zonas, cámara, arquero, reglas e IA, y el **orden de trabajo** para Claude Code.
> ⏳ = falta decidir · ✅ = decidido · 💡 = propuesta de Claude, no decisión.

---

## 0. Instrucciones para Claude Code (leer primero)

1. Trabajas **solo** en `pudu-version/EL25/` y en la rama `pudu/dev`. Reglas generales: `CLAUDE.md` de la raíz. Estado de la carpeta: `pudu-version/EL25/CLAUDE.md` y `TAREAS.md`.
2. **Modo plan primero.** Antes de crear o cambiar algo, explicas el plan en lenguaje simple y esperas el "sí" de Pudú.
3. **Una fase a la vez** (sección 13). Al terminar cada fase: Pudú prueba con F5/F6, y recién con su "sí" se hace el commit. **Nunca subes (push) nada sin que te lo pida.**
4. **Nombres fáciles de reconocer**, en español, siguiendo la sección 12. Si una escena se renombra o se mueve, se hace **desde el panel FileSystem de Godot** (o actualizando bien las rutas y `uid`) para no romper referencias.
5. **Cada script con notas**: comentario de cabecera (qué hace, de qué depende, qué señales emite) y un comentario corto sobre cada `@export` explicando qué cambia al moverlo en el Inspector.
6. **Todo número ajustable es `@export`**, agrupado con `@export_group` para que en el Inspector se vea ordenado.
7. Las pruebas se ven: zonas de toque visibles (semitransparentes, con interruptor) y panel de debug con todo lo que pasa.
8. Si algo de este documento está marcado ⏳, **pregúntale a Pudú antes de inventarlo**.

---

## 1. Decisiones de organización ✅

| Tema | Decisión |
|---|---|
| Escenas de prueba | Todo junto en la escena de partida, **pero con funciones claras**. Cada pieza en su escena (`jugador`, `pelota`, `arquero`, `arco`…). |
| Golpes | **Cada tipo de golpe en su propio script** (nodo hijo del jugador). |
| Largo de scripts | En esta versión se acepta pasar de ~150 líneas si el código es claro. Igual se separa por función. |
| Remates al centro | Se quedan **hasta que toque probar la desviación del remate**. Van detrás de un interruptor `apuntar_al_centro` (`# TEMPORAL`). |
| `pj.gd` viejo de la raíz | No lo usa ninguna escena. Se puede borrar (desde Godot, con su `.uid`). ⏳ confirmar con Pudú en el momento. |

---

## 2. Controles ✅

**Botones de golpe (mando y teclado a la vez):**

| Botón | Qué hace |
|---|---|
| **Levantar** | Levanta la pelota desde el piso (con timing). |
| **Dominar** | Toque de dominio con la zona donde está la pelota: pies, pecho (control) o cabeza. |
| **Pase** | Pase con fuerza regulable (mantener). Con la pelota atrás = **taco**. |
| **Remate** | Tiro al arco (mantener para cargar). Con la pelota atrás = **taco**. |
| **Salto** | **Solo agrega altura.** En el aire se usan los mismos botones con la zona donde quede la pelota: cabeza → cabezazo; por encima de la cabeza + Remate → chilena. |
| **Globo** | **Mantener Pase y, al momento de golpear, apretar Levantar.** Recibiendo: mantienes Pase y aprietas Levantar cuando llega la pelota. Yendo hacia una pelota: mantienes Pase al acercarte, lo sueltas y aprietas Levantar justo después. Sirve como pase alto o para tirar por sobre el arquero. |

- **El golpe se hace según la zona del cuerpo donde está la pelota** y con **timing** (sección 4).
- **Dos esquemas de control, en dos scripts distintos** (se cambia cuál está conectado):
  - `control_teclado_mando.gd` — teclado o mando; la cámara se mueve sola.
  - `control_mouse_mando.gd` — teclado + mouse o mando; el mouse / stick derecho mueven la cámara del jugador.
- En el **Mapa de entrada**, cada acción tiene su tecla **y** su botón de mando (los dos funcionan a la vez).
- **2 jugadores en la misma PC** (por ejemplo un mando + teclado): acciones con prefijo `p1_` y `p2_`. El online se analiza más adelante.
- Mostrar los botones en pantalla: se ve después.
- **Guardado del botón (buffer) ✅**: si aprietas un poco antes de tiempo, el golpe igual sale cuando la pelota llega (~0,1 s, `@export`).

---

## 3. Cuerpo y zonas de toque ✅

- **Altura 1,70 m**, modelo **parecido a una persona** donde **se vea el movimiento de los pies**. Por ahora low poly simple (puede armarse con piezas: cabeza, torso, piernas separadas para que los pies se muevan). Más adelante se pasa a modelos 3D animados de internet.
- **Cinco zonas** (`Area3D`, hijas del cuerpo para que giren con él):

| Zona | Para qué sirve |
|---|---|
| `ZonaCabeza` | Dominar de cabeza, pase de cabeza, remate de cabeza. |
| `ZonaPecho` | Recibir el pase y **controlar** (la pelota baja a los pies). |
| `ZonaRodilla` | Dominar y levantar con la rodilla (altura 2). |
| `ZonaPiesDelante` | Levantar, dominar, pase, remate. |
| `ZonaPiesDetras` | **Taco**: pase o remate. Sale **hacia atrás**. No sirve para dominar. |

- La pelota está **en una sola zona a la vez**: si toca dos, gana **la más cercana**.
- Las zonas **se ven** en las pruebas (semitransparentes, con interruptor en el Inspector).

---

## 4. Timing (regla común a todos los golpes) ✅

- Cada zona tiene un **punto dulce**. El timing lo dan **las físicas de la pelota**: tienes que apretar cuando la pelota, al caer o subir, pasa por el punto dulce dentro de la zona.
- Calificación de cada toque (valores `@export` para ajustar a mano):

| Calificación | Ventana inicial |
|---|---|
| Perfecto | ± 0,05 s |
| Bueno | ± 0,12 s |
| Malo | fuera de eso |

- 💡 Programación: al apretar, se calcula **cuánto le falta (o le sobró) a la pelota para llegar al punto dulce**, usando su posición y su velocidad. Eso da el error en segundos y la calificación.
- **Guardado del botón ✅** (~0,1 s, `@export`): si apretaste justo antes de que la pelota entre a la zona, el golpe sale igual.

---

## 5. Golpes

### 5.0 Las 4 alturas del jugador ✅
| # | Altura | Uso |
|---|---|---|
| 1 | Pies | Tocar (levantar, dominar, pase, remate) |
| 2 | Rodilla | Tocar (dominar, levantar) |
| 3 | Pecho | **Solo control** (recibir el pase), no se usa para dominar |
| 4 | Cabeza | Tocar (dominar de cabeza, cabezazo) |

- Para dominar se usan **3 alturas: pies, rodilla y cabeza** (cada una con su zona).

### 5.1 Regla de alturas: Levantar y Dominar ✅ (muy importante)
- **Solo dos botones deciden la altura:**
  - **Dominar** = la pelota rebota en esa parte del cuerpo y **vuelve a la misma altura** (pie → pie, rodilla → rodilla, cabeza → cabeza).
  - **Levantar** = la pelota **sube una altura**: pies → rodilla → cabeza.
  - **Bajar** = no hay botón: **no le pegas, esperas que caiga por gravedad** y la golpeas con la parte del cuerpo que corresponde (por ejemplo, la dejas pasar la rodilla y la tomas con el pie, como una dominada normal).
- **Desde la cabeza, Levantar está bloqueado.** Solo se puede dominar de cabeza; para bajarla, se deja caer.
- **Solo vale golpear la pelota cuando va BAJANDO** (movimiento descendente). Con la pelota subiendo, el toque no sale. 💡 Cuenta como apretar a destiempo.
- Ejemplo: pie (Levantar) → sube a rodilla → rodilla (Levantar) → sube a cabeza → cabeza (Dominar) → rebota → la dejas caer → pie (Dominar)…

### 5.1b Levantar ✅
- **Sin carga y sin barra.** Solo timing (un toque con el botón Levantar, con la pelota bajando).
- Sube **una altura** con más o menos desvío según el timing.
- Mal timing → sale **para cualquier lado**. Demasiado pronto → **fallas** (no la tocas).

### 5.2 Dominar ✅
- Con el botón **Dominar**, en la zona donde esté la pelota (pies, rodilla o cabeza; en el pecho = **control**). La pelota vuelve a la **misma altura** (ver 5.1).
- Perfecto → sube casi recta. Bueno → se desvía un poco (**~0,3 m**, hay que dar un paso). Malo → **sale lejos y descontrolada**.
- **Cargas (añadido, con interruptor `usar_cargas`)**:
  - Máximo **4 cargas**. Cada toque perfecto suma una.
  - Se pierden si la pelota **toca el piso**.
  - **Qué dan (se testea, una o varias a la vez, cada una con su interruptor):**
    - **A.** Con **4 cargas la chilena sale buena**; sin ellas sale fallo (ver 5.7).
    - **B.** **Tiro espectacular** con más efectos visuales.
    - **C.** **Menos error de potencia** en el remate muy fuerte.
- Se prueba **con y sin cargas** usando el interruptor.

### 5.3 Control de pecho ✅
- La pelota en `ZonaPecho` + **Dominar** = controla: la pelota pierde fuerza y cae a los pies. Con timing igual que el resto.

### 5.4 Pase ✅
- **Fuerza regulable**: mantener el botón. **Leve asistencia** de dirección.
- **Cono de asistencia: 30°** (`@export`). Si el compañero está dentro del cono, la dirección se corrige un poco hacia él.
- **Mientras más fuerte el pase, menos asistencia.**
- Si el cuerpo mira para otro lado, el pase sale peor. **Excepción:** de espaldas, con la pelota en `ZonaPiesDetras`, sale **taco**.
- **Globo**: mantener Pase + Levantar al golpear (ver sección 2). La fuerza sale de cuánto mantuviste Pase.

### 5.5 Remate ✅
- Se apunta con la **dirección** (stick / WASD).
- **Mantener para cargar**: más fuerza = **más error**.
- Lo que más castiga: **pelota fuera del rango de golpe de los pies**. Después, la **orientación** del cuerpo. Correr **no** castiga por sí solo (solo si te deja mal orientado o fuera de rango).
- **Volea** (pelota en el aire): misma regla de timing en el área de golpeo.
- 💡 Programación: el error es un **cono** alrededor de donde apuntas. Ancho = base + fuerza × factor + castigo por rango + castigo por orientación. Dentro del cono se elige un punto al azar.
- **Por ahora todo sale al centro** (`apuntar_al_centro = true`) hasta que toque probar la desviación.

### 5.7 Chilena ✅ (se construye al final, pero se deja planificada)
- **No es automática ni de un solo botón:** se hace con **Salto** y, en el aire, **Remate**, con la **pelota por encima de la cabeza** y **bajando**.
- **No importa hacia dónde mira el jugador** (no hace falta estar de espaldas al arco).
- **Siempre se puede intentar**, también **desde un pase alto** (no solo dominando).
- **Con 4 cargas sale buena.** **Sin las 4 cargas sale fallo**: no cuenta como golpe o la pelota sale mal.
- **El fallo tiene probabilidad de lesión**: el jugador se mueve más lento por un tiempo. Valores `@export`: `probabilidad_lesion`, `duracion_lesion` (s), `velocidad_lesionado` (%).
- Ideas que **no** se eligieron por ahora: aviso visual de chilena disponible, cámara lenta, tijera.
- Programación: script propio **`golpe_chilena.gd`**; revisa los requisitos cuando aprietas Remate en el aire.

#### Cálculo del timing de la chilena 💡
1. **Zona de chilena**: una franja **por encima de la cabeza** (💡 de cabeza +0,1 m a cabeza +0,6 m, `@export`), que **sube y baja con el salto**.
2. **Al apretar Remate en el aire** se calcula **cuántos segundos le faltan (o le sobraron) a la pelota para pasar por el punto dulce** de esa zona:
   - Se usa la **altura de la pelota relativa al jugador** y su **velocidad relativa**.
   - Si jugador y pelota caen con **la misma gravedad**, su diferencia de altura cambia a ritmo constante → el cálculo es una **división simple**: `t = (diferencia_altura − altura_punto_dulce) / velocidad_relativa`.
   - Si el jugador tiene **otra gravedad** (más "pesado" para que el salto se sienta mejor), se resuelve con una ecuación de segundo grado. Code lo implementa.
3. **También en horizontal**: se predice dónde estará la pelota en ese momento (`posición + velocidad × t`) y tiene que quedar **dentro del alcance** del jugador.
4. **La pelota tiene que ir bajando** en ese momento.
5. **Retraso de la animación** (`@export`, 💡 ~0,15 s): la pierna tarda en llegar arriba, así que el punto dulce se calcula para "ahora + retraso".
6. **Calificación** con ventanas más chicas que un toque normal (💡 perfecto ±0,04 s, bueno ±0,08 s, `@export`).
7. **Resultado**: perfecto o bueno + 4 cargas → chilena buena. Cualquier otro caso → fallo (+ tirada de lesión).
8. **Debug**: una esfera fantasma muestra **dónde se predijo el contacto**, y el panel muestra el **error en milisegundos**, para ajustar a mano.

### 5.6 Cabeza y taco ✅
- **Cabezazo**: el Salto solo sube al jugador (y sus zonas). Con la pelota en `ZonaCabeza`, los botones normales cabecean (Dominar, Pase o Remate de cabeza), con o sin salto.
- **Dominar de cabeza**: botón Dominar con la pelota en `ZonaCabeza`.
- **Taco**: sirve para **pase y remate**, no para dominar.

---

## 6. Feedback y debug ✅
- Toque **perfecto** → **sonido + destello**.
- **Vibración** del mando en golpes y atajadas.
- **Panel de debug** con todo: zona actual de la pelota, calificación del último toque (y su error en segundos), cargas, fuerza cargada, altura y rapidez de la pelota, último evento (gol, fuera, atajada, doble toque), quién está al arco, puntaje.

---

## 7. Física de la pelota ✅
- **Achicar la pelota ahora** a tamaño real (**~0,22 m** de diámetro, radio 0,11) y reajustar alturas, fuerzas y frenados, para trabajar desde ya con la pelota final.
- **Probar la física a 120 ciclos por segundo** (Ajustes del proyecto → Physics → Common → Physics Ticks per Second) y **comparar con 60**: precisión del timing, rebotes, pelota que atraviesa cosas.
- **Comba (efecto)**: al final.

---

## 8. Arquero ✅
- Puede **moverse**, **salir a achicar** y **atajar**.
- **Atajar con el botón en el momento justo** → la **atrapa** = "directo al arquero".
- Si no aprieta, aprieta a destiempo o la pelota solo le pega → **rechaza**.
- **El rol de arquero va rotando** entre jugadores, según las reglas (sección 9).
- **IA del arquero**: varios **perfiles de inteligencia** (por ejemplo `torpe`, `normal`, `bueno`: retraso de reacción, error, cuánto sale a achicar), asignados **al azar** a los bots.
- 💡 Programación: el arquero recibe órdenes ("moverse", "achicar", "atajar") desde un componente de **control humano** o de **IA**. Se cambia cuál está conectado y el resto del arquero no cambia.
- Ojo: un `CharacterBody3D` se mueve con `velocity` + `move_and_slide()`, así la pelota choca bien con él.

---

## 9. Reglas del 25 ✅

### 9.1 Puntos por gol
| Tipo de gol | Puntos |
|---|---|
| Chilena | 15 |
| Cabeza | 10 |
| Volea | 5 |
| Taco | 5 |
| Con el pie (normal) | 1 |

- 💡 Si un gol cumple dos tipos (una chilena también es volea), **cuenta el de más valor**.

### 9.2 Del 20 al 25
- En los **últimos 5** (de 20 a 25), **solo cuentan los goles especiales** (cabeza, chilena, volea, taco) y **valen 1 cada uno**. Los goles normales **no cuentan**.
- **Quemar ✅**: el arquero tira la pelota **fuerte con las manos** buscando pegarle a otro jugador. **Si le pega, ese jugador "se queda"** (va al arco). **Si no le pega, no pasa nada.**
  - Solo cuando el marcador está en **20, 21, 22, 23 o 24**.
  - Puede quemar **siempre que tenga la pelota en las manos**: la tomó del piso, rebotó y corrió a buscarla, o entró al arco con ella.
  - Si la atrapa **directo de un tiro**, el que tiró "se queda" (directo al arquero) y pasa al arco; **ese caso no es oportunidad de quemar** para el arquero que sale.
  - Sobre los 20, **el nuevo arquero inicia la jugada quemando**.
  - **Antes de los 20: saque normal** con las manos, sin efecto especial.
  - **El lanzamiento del arquero (quemar o saque) reinicia la cadena de toques.**

### 9.3 Quién va al arco
- **Al inicio ✅**: **minijuego de dominar**; el que hace menos toques va al arco.
- **Durante el juego va al arco quien**: tira **fuera**, hace **doble toque** (tocar → piso → tocar) o tira **directo al arquero**.
- **La única pena de una falta es ir al arco.**

### 9.4 Final
- Al llegar a **25**, **pierde el que está al arco**.
- **Castigo**: todos le pegan (patadas o pelotazos), **machacando botones**.

### 9.5 Cómo se programa
- Primero, el **registro de eventos de la pelota** (GDD sección 5): toque, piso, atajada, fuera, gol, reinicio de cadena, con quién, qué zona del cuerpo y qué golpe.
- Después, un **árbitro** (`arbitro_25.gd`) que **solo escucha** esos eventos, lleva los puntos, decide quién va al arco y avisa el final. La pelota no sabe nada de reglas.

---

## 10. IA de jugadores ✅
- La IA **levanta, domina, da pases y remata**.
- **Se equivoca** (porcentaje de error ajustable).
- Usa los mismos **perfiles de inteligencia** que el arquero (asignados al azar).
- 💡 Programación: la IA "aprieta los mismos botones" que un humano a través de un componente de control, así usa los mismos golpes y no hay código duplicado.

---

## 11. Cámara (escena aparte, solo para mostrar y analizar) ✅
- **Escena separada** con su propio jugador y script, para **no mezclar** botones ni jugabilidad con la partida.
- **Tercera persona**: la cámara **sigue sola** al jugador. `SpringArm3D` para que no atraviese muros.
- **Primera persona**: **se puede mirar los pies**.
- **Cambiar de cámara** con una tecla (F1 / F2 / F3), solo si no complica el código ni la jugabilidad.
- En esta escena el movimiento es **relativo a la cámara** (W = hacia donde mira la cámara).

---

## 12. Organización propuesta 💡 (Code la confirma con Pudú antes de mover nada)

```
pudu-version/EL25/
├── MECANICAS_A_CONSEGUIR.md   ← este documento
├── TAREAS.md · MECANICAS.md · CLAUDE.md
└── escenas/pruebas/
    ├── partida/
    │   ├── partida_prueba.tscn      escena principal de prueba (hoy Testing3d.tscn)
    │   ├── partida_prueba.gd        arma la partida y reinicia
    │   └── arbitro_25.gd            reglas del 25 (solo escucha eventos)
    ├── jugador/
    │   ├── jugador.tscn             (hoy pj.tscn)
    │   ├── jugador.gd               solo moverse, saltar y girar
    │   ├── zonas_toque.gd           en qué zona está la pelota + punto dulce + timing
    │   ├── control_teclado_mando.gd
    │   ├── control_mouse_mando.gd
    │   └── golpes/
    │       ├── golpe_levantar.gd
    │       ├── golpe_dominar.gd     (incluye control de pecho y cargas con interruptor)
    │       ├── golpe_pase.gd        (incluye globo y taco)
    │       ├── golpe_remate.gd      (incluye volea y taco)
    │       ├── golpe_cabezazo.gd    (salto + pase/remate de cabeza)
    │       └── golpe_chilena.gd     (salto + remate, de espaldas, pelota arriba)
    ├── pelota/
    │   ├── pelota.tscn · pelota.gd  física + registro de eventos
    │   └── cemento.tres · prueba_rebote.tscn
    ├── arquero/
    │   ├── arquero.tscn · arquero.gd
    │   ├── control_arquero_humano.gd
    │   └── ia_arquero.gd
    ├── arco/
    │   └── arco.tscn · arco.gd      gol y fuera
    ├── ia/
    │   ├── ia_jugador.gd
    │   └── perfiles/  torpe.tres · normal.tres · bueno.tres
    ├── camaras/
    │   ├── prueba_camaras.tscn      escena aparte (1ª y 3ª persona)
    │   └── camara_jugador.gd
    ├── feedback/
    │   └── sonidos y destello del toque perfecto
    └── debug/
        └── panel_debug.tscn · panel_debug.gd
```

**Árbol de nodos del jugador (`jugador.tscn`):**
```
jugador (CharacterBody3D) ........ jugador.gd
├── Cuerpo (Node3D) ............... gira hacia donde mira
│   ├── Muneco (low poly 1,70 m: Cabeza, Torso, PiernaIzq, PiernaDer)
│   └── Zonas (Node3D) ............ zonas_toque.gd
│       ├── ZonaCabeza (Area3D)
│       ├── ZonaPecho (Area3D)
│       ├── ZonaRodilla (Area3D)
│       ├── ZonaPiesDelante (Area3D)
│       └── ZonaPiesDetras (Area3D)
├── CollisionShape3D
├── Control (Node) ................ control_teclado_mando.gd o control_mouse_mando.gd
├── Golpes (Node)
│   ├── Levantar .... golpe_levantar.gd
│   ├── Dominar ..... golpe_dominar.gd
│   ├── Pase ........ golpe_pase.gd
│   ├── Remate ...... golpe_remate.gd
│   ├── Cabezazo .... golpe_cabezazo.gd
│   └── Chilena ..... golpe_chilena.gd
└── Feedback (Node3D) ............. sonido + destello + vibración
```

**Cómo se hablan (llamadas hacia abajo, señales hacia arriba):**
- `Control` lee botones → le dice a `jugador` "muévete" y a `Golpes/<golpe>` "golpea".
- Cada golpe le pregunta a `Zonas` "¿dónde está la pelota y qué tan buen timing es?" → llama a `pelota.golpear(...)`.
- `pelota` emite eventos (toque, piso, gol…) → `arbitro_25` y `panel_debug` escuchan.
- La IA usa un `Control` propio que "aprieta los mismos botones".

---

## 13. Orden de trabajo para Code (una fase a la vez, con el sí de Pudú)

| # | Fase | Cómo se prueba |
|---|---|---|
| 1 | Pelota a 0,22 m + reajustar valores. Comparar física a 60 y 120 ciclos. | `prueba_rebote.tscn`: rebote creíble; anotar diferencias 60 vs 120. |
| 2 | Registro de eventos en la pelota + panel de debug ampliado. | Cada toque, piso, gol aparece en el panel. |
| 3 | Dividir el jugador: `jugador.gd` + `Control` (dos esquemas) + nodo `Golpes` con un script por golpe (copiando lo que ya funciona). | Todo funciona igual que antes. |
| 4 | Muñeco 1,70 m + 5 zonas visibles + `zonas_toque.gd` (zona más cercana, punto dulce, calificación). | Panel muestra zona y calificación al apretar. |
| 5 | Levantar con timing. | Perfecto sube bien; malo sale a cualquier lado; muy pronto falla. |
| 6 | Dominar con timing y desvío; control de pecho; cargas con interruptor. | Dominar seguido exige timing y moverse; con/sin cargas. |
| 7 | Pase semi-asistido (fuerza, cono 30°, orientación) + taco + globo. | Pase al bloque; más fuerte = menos ayuda. |
| 8 | Remate (carga y error, volea, taco) con `apuntar_al_centro` activado. | Goles al centro; después se apaga y se prueba el error. |
| 9 | Salto + cabezazo (pase y remate de cabeza). | Saltar y cabecear de pase y de remate. |
| 10 | Feedback: sonido, destello, vibración. | Se siente el toque perfecto. |
| 11 | Arquero: moverse, achicar, atajar con timing / rechazar; control humano. | Atrapa con buen timing; si no, rechaza. |
| 12 | IA del arquero con perfiles. | Bots distintos atajan distinto. |
| 13 | Árbitro del 25: puntos, del 20 al 25, quién va al arco, final. | Panel muestra puntaje y arquero. |
| 14 | IA de jugadores. | Bots levantan, dominan, pasan, rematan y se equivocan. |
| 15 | Castigo (machacar botones). | Al llegar a 25. |
| 16 | Escena aparte de cámaras (1ª y 3ª persona). | Solo para mostrar y analizar. |
| 17 | 2 jugadores (`p1_` / `p2_`). ⏳ misma PC o red. | Dos personas juegan a la vez. |

---

## 14. Pendientes de Pudú (⏳)
Sin pendientes por ahora. Lo que aparezca al probar se anota aquí.

## 15. Arte (para otro momento)
- Investigación de estilo pendiente. Referencia de tono: juego colorido de pegarle a la pelota con timing, estilo pelea (tipo *Lethal League*, ya en los referentes del GDD).
- Mientras tanto: **low poly simple**, que después se cambia por modelos tipo *FIFA Street*.

---

## Anexo — Análisis que respalda estas decisiones

### A. Estado del código actual (rama `pudu/dev`, commit `d6ddef9`)
- **`pj.gd` viejo de la raíz**: ninguna escena lo usa. Se puede borrar desde el panel FileSystem de Godot (así se va con su `.uid`).
- **Giro del cuerpo (`mirar_hacia`)**: el ángulo se saca con `atan2(-x, -z)` (los signos menos son porque en Godot el frente es −Z; la "Nariz" marca el frente). Gira el nodo hijo `Cuerpo`, no la raíz, para que la cámara 1A no dé vueltas. El giro es **instantáneo** (💡 se puede suavizar con `lerp_angle` y una `velocidad_giro`). Pase y remate también giran el cuerpo de golpe hacia el objetivo. La dirección en que miras decide dónde cae la pelota al levantar y dominar.
- **Zona de toque actual**: no es un `Area3D`, es un cálculo (`pelota_en_zona()`): la pelota está a menos de 1,2 m del centro (`alcance`) y entre −0,1 y 2,2 m de altura (`altura_maxima_toque`). Es un **círculo alrededor** del jugador, no solo delante: hoy se puede golpear una pelota que está detrás.
- **Golpes actuales** (cada uno fija la velocidad para que la pelota llegue a un punto exacto):
  - J levantar: pelota ≤ 0,8 m; sube 1,6 m y cae 0,6 m delante.
  - K dominar: pelota ≥ 0,45 m; sube 1,0 m y cae 0,5 m delante.
  - L pasar: 15° hacia el bloque más cercano con fuerza calculada para llegar exacto; si no hay bloque, 10 m hacia adelante.
  - U rematar: 16 m/s, 8°, al centro del arco (temporal).
- **No hay cooldown, ventana de timing ni guardado del botón**. Cada apretón con la pelota en la zona golpea, y siempre igual de "perfecto". Por eso hoy dominar es apretar y listo. Este documento lo reemplaza por la regla de timing (sección 4).
- **Tiro bajo al cuerpo del arquero que rebota**: no es error. La zona de atajada es una esfera de 0,7 m solo en la cara; el tiro bajo choca con el cilindro del cuerpo. Ahora queda resuelto con atajar/rechazar (sección 8).
- **Arquero en movimiento**: es `CharacterBody3D`, así que conviene moverlo con `velocity` + `move_and_slide()` y no con un Tween, para que la pelota choque bien. El arco está centrado en x = −4,5 y el arquero en z ≈ −11,3.

### B. Cámara en primera y tercera persona: qué cambia en los controles
- **Mover según la cámara, no según el mundo**: hoy W siempre va hacia el arco. Con la cámara pegada al jugador, W = hacia donde mira la cámara. Por eso va en escena aparte, con su propio movimiento.
- **La cámara necesita una mano**: con teclado solo no queda mano libre (hace falta el mouse). Con mando, el stick derecho queda ocupado en la cámara y no sirve para trucos o apuntar.
- **El giro del cuerpo cambia**: en tercera persona mira hacia donde caminas; en primera persona, hacia donde apunta la cámara.
- **Primera persona no ve los pies** (por eso el GDD la descartó para jugar). Se decidió que se pueda mirar hacia abajo.
- **Tercera persona**: la cámara se mete en los muros (solución: `SpringArm3D`) y el jugador puede tapar la pelota.
- **La altura de la pelota** se lee mal desde atrás: la sombra vertical sigue siendo obligatoria.

### C. Cómo lo hacen los juegos de referencia
- **Pase en FIFA**: en modo **manual**, la dirección que apuntas es la del pase y mientras más mantienes el botón, más fuerte sale. En **semi**, el juego ayuda con la fuerza y solo un poco con la dirección. En **asistido**, ayuda con las dos.
- **Pase en PES**: apuntas al compañero y cargas fuerza; la precisión y la velocidad del pase **bajan si te mueves en dirección contraria a la que mira el jugador**. De ahí sale la regla de orientación del pase (5.4).
- **Remate en FIFA (semi)**: tienes que apuntar hacia el arco para que el tiro vaya dentro. De ahí sale el cono de error (5.5).
- **Levantar**: mantener para cargar es el estándar en los juegos de fútbol, pero se decidió **solo timing** para levantar (sección 5.1).

### D. Dominar con cargas y sin cargas
- **Sin cargas**: aciertas el timing y sigues; fallas y se cae. Es simple y se entiende al tiro, pero puede volverse monótono.
- **Con cargas**: cada toque perfecto suma impulso. Encaja con el pilar "lucirse paga" y conecta con la chilena. El costo: hay que mostrar las cargas en pantalla y balancear.
- **Unión de ideas**: la calidad del timing decide el desvío (perfecto = casi recta; tarde = se va y hay que acomodarse). Así el timing y el "acomodarse" son una sola mecánica.

### E. Zonas: cómo se elige el golpe
- El **botón** decide la intención (levantar, dominar, pase, remate) y la **zona donde está la pelota** decide la variante (pie, rodilla, cabeza, pecho, taco). Así no se multiplican los botones.

### F. Trabajo con Claude Code
- **Modo plan**: Code lee y conversa, pero no cambia nada hasta que apruebas el plan. En la app del celu, las sesiones en la nube tienen un menú de modo con **Plan**. En la terminal se activa con Shift+Tab.
- **Sesión en la nube**: si ejecuta, hace los cambios en una copia y los sube a una rama de GitHub. Después se bajan con GitHub Desktop y se prueban con F5 (Godot no corre en la nube).
- **Chats largos**: cada chat tiene una memoria de trabajo limitada. Cuando se llena, Code resume lo antiguo y se pueden perder detalles. Por eso el plan vive en este documento, y si el chat se alarga mucho, se abre uno nuevo y se le pasa el documento.
