# Feeling de la pelota — pudu-version/EL25

> Documento aparte para **la sensación de control de la pelota** ("feeling"): qué se busca, qué valores la deciden, dónde están en el Inspector y cómo se miden.
> Se actualiza cada vez que se ajusta un valor de sensación. Las reglas del juego están en `MECANICAS_A_CONSEGUIR.md`; las tareas, en `TAREAS.md`.
> Última revisión: 2026-12-06 (segunda ronda: salto vertical, zona frontal, anti-spam, control por calidad).
> **"script X · escena Y"** = el valor por defecto en el script es X, y Pudú lo dejó en Y en la escena (perillas).

---

## 1. Qué queremos sentir

1. **La pelota solo se mueve fuerte cuando YO le pego con un botón** (dominar, pase, remate). Un roce sin querer con el pie o el cuerpo la mueve poco y la deja cerca.
2. **Dominar caminando se siente natural**: la pelota avanza conmigo, no me quedo atrás ni la atropello.
3. **Mi cuerpo amortigua**, no es una pared que la lanza. Si la pelota me cae encima, muere y cae cerca.
4. **Nada de pelota pegada al pie (magnetismo).** El control sale de acomodarse y del punto dulce, no de una ayuda invisible. **Sin timing** (decisión 2026-12-06): el momento justo lo da la física.
5. **No se conduce la pelota corriendo.** En el 25, tocar → piso → tocar = doble toque = al arco. Por eso no hay mecánica de conducción ni de "correr con la pelota".

---

## 2. Qué aprendimos de otros juegos (investigación 2026-12-06)

| Juego | Idea que tomamos |
|---|---|
| **Rematch** (Sloclap) | "La pelota solo se mueve por un toque visible de un jugador". Quitaron el magnetismo porque se sentía falso. → Principios 1 y 4. |
| **FIFA / EA FC** | La distancia de la pelota al pie es un valor que se ajusta a mano, no un resultado de la física. → Todo valor de sensación es `@export`. |
| **PES / eFootball** | Moverse más rápido = menos control. → Idea a futuro (ver sección 6). |
| **Foros de desarrollo** (Unity / Godot) | Física pura de pie contra pelota casi nunca se siente bien; lo común es un híbrido: física cuando la pelota está libre y toques calculados cuando el jugador le pega. → Así funciona hoy: los golpes calculan la velocidad; los roces se amortiguan. |

Fuentes: [Rematch Dev Blog](https://www.playrematch.com/post/dev-blog-core-gameplay) · [EA FC 26 Pitch Notes](https://www.ea.com/en/games/ea-sports-fc/fc-26/news/pitch-notes-fc26-gameplay-deep-dive) · [eFootball 2022 Patch Notes](https://www.konami.com/efootball/en/page/2022/season1_patch-notes_v1-0-0) · [PES 2019 manual](https://dds.konami.com/games/manual/pes2019/PC/en/control_player.html) · [Unity: dribbling with physics](https://forum.unity.com/threads/dribbling-a-soccer-ball-with-physics.112728/)

---

## 3. Los valores que deciden la sensación

### 3.1 La pelota sola — `escenas/pruebas/pelota/pelota.tscn` (nodo `pelota`)
| Valor (Inspector) | Hoy | Qué cambia |
|---|---|---|
| Mass | 0,45 kg | Peso real de una pelota. |
| Physics Material → Bounce | 0,6 | Rebote en el piso (rebota al ~66 % de la altura sobre cemento). |
| Physics Material → Friction | 0,5 | Agarre al rodar y al chocar. |
| Linear Damp | 0,1 | Roce del aire. Los golpes lo compensan solos para caer donde apuntan. |
| Angular Damp | 0,3 | Cuánto deja de girar. |
| **Frenado Rodando** | 1,0 m/s² | Cuánto rueda: a 5 m/s recorre ~6 m. Más alto = rueda menos. |
| **Gracia Piso Tras Toque** | 0,15 s | Tiempo tras un toque en que el piso todavía no cuenta (para el doble toque). |

### 3.2 Roce con el cuerpo del jugador — `pelota.tscn`, grupo **"Toque con el cuerpo de un jugador"**
| Valor | Hoy | Qué cambia |
|---|---|---|
| **Rapidez Maxima Toque Cuerpo** | script 1,2 · **escena 1,0** m/s | Velocidad máxima con que sale la pelota al chocar SIN QUERER con los pies o el cuerpo. Más bajo = amortigua más. **Es el valor principal del feeling de roce.** |
| **Rebote Toque Cuerpo** | 0,22 | Cuánto rebota hacia arriba al chocar con un jugador (0 = muere, 1 = rebota entera). |
| **Gracia Tras Golpe** | 0,06 s | Después de un golpe con botón no se amortigua, para que un pase con la pelota pegada al pie salga entero. |

**Grupo "Toque con el pecho"** (mismo nodo `pelota`): el pecho amortigua más que el resto del cuerpo.

| Valor | Hoy | Qué cambia |
|---|---|---|
| **Rapidez Salida Pecho** | 0,6 m/s | Con qué rapidez el pecho la deja caer hacia afuera. Sin esto cae sobre tus propios pies (otro toque). Más alto = cae más lejos. Hoy cae a ~0,9 m delante. |
| **Rebote Toque Pecho** | 0,05 | Cuánto rebota hacia arriba en el pecho (0 = cae muerta). |

Cuenta como pecho cuando la pelota choca con `CuerpoFisico` estando en la zona roja del pecho (`Cuerpo/Zonas`). Más abajo (rodilla) es un toque de "cuerpo" normal.

**Taco:** si la pelota choca con los `Pies` estando DETRÁS del jugador, el toque se llama "taco" y sale "¡TACO!" en grande. Lo decide `jugador.gd` → `tipo_de_toque()`.

Además, `Pies` y `CuerpoFisico` (en `jugador.tscn`) tienen un material físico **absorbente** que anula el rebote de la pelota contra ellos.

### 3.3 El cuerpo — `escenas/pruebas/jugador/jugador.tscn`
| Pieza | Medida | Qué cambia |
|---|---|---|
| `Pies` → CollisionShape3D | radio 0,3 m · alto 0,25 m | Hasta dónde la pelota "choca con los pies". Más grande = la tocas sin querer más seguido. |
| `CuerpoFisico` → CollisionShape3D | radio 0,2 m · alto 1,45 m | El cuerpo (de los pies a la cabeza). |
| `jugador` → **Velocidad** | script 5 · **escena 3** m/s | Velocidad al caminar. |
| `jugador` → **Control En El Aire** | 0,3 | Cuánto avance se conserva al saltar y cuánto te mueves en el aire. Más bajo = salto más vertical. |

### 3.4 Los golpes — `jugador.tscn` → `Golpes/…`
| Golpe | Valor | Hoy | Qué cambia |
|---|---|---|---|
| Dominar | **Altura Maxima Piso** | 0,18 m | Pelota en el piso (centro a esta altura o menos y casi quieta): K la "levanta". |
| Dominar | **Altura Desde Piso** / **Avance Desde Piso** | 1,6 m / 0,6 m | Cuánto sube y qué tan adelante cae al sacarla del piso. |
| Dominar | **Altura Dominar** / **Avance Dominar** | script 1,0 / 0,5 · **escena 0,7 / 0,5** m | Cuánto sube y qué tan adelante cae cada dominada **con control perfecto**. |
| Dominar | **Herencia Movimiento** | script 1,0 · **escena 0,555** | 1 = la pelota avanza contigo al dominar caminando. 0 = cae donde estabas. |
| Dominar | Anti-spam → **Enfriamiento** | 0,35 s | Después de apretar K no se puede volver a golpear por este tiempo. |
| Dominar | Anti-spam → **Castigar Apretar En Falso** | encendido | Apretar sin pelota al alcance también activa el enfriamiento: spamear no sirve. |
| Dominar | Cabeza → **Altura Dominar Cabeza** / **Avance Cabeza** | 0,5 / 0,05 m | Cuánto sube y dónde cae la dominada de cabeza (casi recta, para volver a cabecear). |
| Dominar | Carga → **Altura Cargada** | 1,5 m | Cuánto sube una dominada de pie o rodilla con carga máxima (desde la rodilla llega sobre la cabeza). |
| Dominar | Carga → **Rectitud Cargada** | 1,0 | Con carga, qué tan recta sube: 1 = cae donde la tocaste (te metes debajo para cabecearla), 0 = cae delante como una dominada normal. |
| Control | **Toque Corto** / **Tiempo Carga Max** (nodo `Control`) | 0,12 s / 0,5 s | K golpea al **soltar**. Menos de *Toque Corto* = dominada normal; mantener *Tiempo Carga Max* = carga completa. |
| Dominar | Calidad… → **Altura Ideal Pies / Rodilla / Cabeza** | 0,2 / 0,55 / 1,95 m | Altura ideal de la pelota al tocarla en cada zona. |
| Dominar | Calidad… → **Tolerancia Altura** | 0,25 m | Cuánto te puedes alejar de la altura ideal antes de que el toque valga 0. |
| Dominar | Calidad… → **Distancia Ideal** / **Tolerancia Distancia** | 0,45 / 0,35 m | Punto ideal delante del jugador (pies y rodilla; en la cabeza es justo encima) y cuánto te puedes alejar. |
| Dominar | Calidad… → **Peso Ultimo Toque** | 0,5 | Qué tan rápido cambia el control con cada toque. |
| Dominar | Calidad… → **Variacion Altura** | 0,5 | Con control 0, la altura varía ±50 %. |
| Dominar | Calidad… → **Desvio Maximo** | 0,8 m | Con control 0, la pelota cae hasta 0,8 m desviada hacia cualquier lado. |

**Cómo funciona el control al dominar:** cada toque recibe una **calidad** (0–100 %) según qué tan cerca de la *altura ideal* y del *punto ideal* tocaste la pelota. El **control** es un promedio que se mueve con cada toque (*Peso Ultimo Toque*). Con control 100 % la pelota sube *Altura Dominar* y cae a *Avance Dominar*. Con menos control, la altura y el lugar de caída varían al azar (*Variacion Altura*, *Desvio Maximo*). Sacar la pelota del piso devuelve el control al 100 %. Sobre la cabeza se ve "toque X % · control Y %" (verde = bien, rojo = mal).
| Pase | **Rapidez Pase** / **Angulo Pase** | script 11 · **escena 9** m/s / 15° | Fuerza y altura del pase con punto dulce perfecto (ver sección 8). |
| Remate | **Rapidez Remate** / **Angulo Remate** | 16 m/s / 8° | Fuerza y altura del remate con punto dulce perfecto (ver sección 8). |

### 3.5 Proyecto
| Valor | Hoy | Por qué |
|---|---|---|
| Physics Ticks per Second | 120 | Más precisión y menos pelotas que atraviesan cosas. |

---

## 4. Mediciones (prueba automática en Godot, 2026-12-06)

| Prueba | Antes | Ahora |
|---|---|---|
| Caminar contra la pelota en el piso y parar | sale a ~5–8 m/s y se va lejos | sale a **1,1 m/s** y queda a **0,8 m** |
| Dominar caminando (5 seguidas) | el cuerpo la atropellaba: 2 toques extra en cada dominada | **5 dominadas, 0 toques extra** |
| Pelota lanzada al cuerpo a 6 m/s | rebotaba fuerte | sale a **1,6 m/s** |
| Pelota que cae sobre la cabeza desde 1 m | rebotaba | **no rebota**, cae |
| Pase con la pelota pegada al pie | 11 m/s | **10,8 m/s** (no se frena) |

**Segunda ronda (con los valores de Pudú en la escena):**

| Prueba | Resultado |
|---|---|
| Saltar caminando | avanza **1,0 m** en el aire (caminando serían 2,8 m) |
| Pelota al costado (0,5 m) o detrás (0,45 m) | **no** se puede golpear; delante sí |
| Apretar K en cada ciclo durante 3 s (spam) | salen solo **2 golpes** |
| Robot con toques buenos (a 0,45 m de altura) | control se mantiene entre **55 y 95 %**, 10 dominadas seguidas |
| Robot con toques malos (a 1 m de altura) | control baja **50 → 25 → 13 → 6 %** y la pelota se descontrola |

⚠️ Si apretas K **parado** y recién después empiezas a caminar, igual alcanzas la pelota: la pelota no sabe que vas a moverte. El cuerpo la amortigua (no la lanza), pero el roce cuenta como toque.

---

## 5. Cómo ajustar a mano (receta)

1. Corre `Testing3d.tscn` con **F5**.
2. Prueba de a un valor por vez, en este orden:
   - **El roce se siente muy muerto** → sube *Rapidez Maxima Toque Cuerpo* (1,2 → 1,8).
   - **El roce la manda lejos** → bájala (1,2 → 0,8).
   - **Dominar caminando se queda atrás o se adelanta** → mueve *Herencia Movimiento* (0,8 – 1,0) o *Avance Dominar*.
   - **Rueda demasiado** → sube *Frenado Rodando*.
3. Anota en la sección 4 el valor nuevo y qué se sintió.

---

## 6. Ideas para después (no decididas)
- Correr con la pelota en el aire podría dar menos precisión (como en PES). Hoy no hay botón de correr.
- Comba (efecto) en pases y remates.

---

## 7. Zonas de toque — `jugador.tscn` → `Cuerpo/Zonas` (script `jugador/zonas_toque.gd`)

Las zonas se **ven** en pantalla y la que tiene la pelota **se ilumina**. Lo que ves es lo que vale. Alturas = desde los pies al centro de la pelota.

| Zona | Color | Dónde | Dominar (K) | Pase (L) / Remate (J) |
|---|---|---|---|---|
| **Pies** | azul | delante, 0–0,35 m | Sí (en el piso, la **levanta**) | Sí, hacia donde miras |
| **Taco** | morado | **detrás**, 0–0,35 m | No | Sí, **hacia tu espalda** |
| **Rodilla** | celeste | delante, 0,35–0,75 m | Sí | Sí (el remate es volea) |
| **Pecho** | rojo | delante, 0,75–1,45 m | No | No: **solo recibe y amortigua** |
| **Frente** | naranja | delante de la cara, 1,45–2,3 m, hasta 0,6 m | No | Pase de cabeza y cabezazo |
| **Cabeza** | amarillo | **encima** de la cabeza, 1,6–2,3 m, radio 0,3 m | Sí | No |
| **Volea** | rosado | delante, **más allá del alcance** (0,6–1,0 m), 0,2–0,9 m | No | Solo **remate de volea** |

| Perilla | Hoy | Qué cambia |
|---|---|---|
| Alcance → **Alcance** | script 1,2 · **escena 0,6** m | Largo de pies, rodilla, pecho y taco. |
| Alcance → **Angulo Zona** | 60° | Ancho hacia cada lado de donde miras (y de tu espalda, para el taco). |
| Alcance → **Alcance Frente** | 0,6 m | Hasta dónde delante de la cara llega el cabezazo. |
| Alcance → **Alcance Volea** | 1,0 m | Hasta dónde llega la volea (empieza donde termina el Alcance). |
| Alturas → **Altura Min / Max Volea** | 0,2 / 0,9 m | Alto de la zona de volea. |
| Alturas → **Altura Max Pies / Rodilla / Pecho** | 0,35 / 0,75 / 1,45 m | Dónde termina cada zona. |
| Alturas → **Altura Min Cabeza / Altura Max Cabeza** | 1,6 / 2,3 m | Alto de la zona de cabeza (y techo de frente). |
| Alturas → **Radio Cabeza** | 0,3 m | Qué tan "justo encima" tiene que estar la pelota para dominar de cabeza. |
| Ayudas visuales | | Mostrar zonas, opacidades y colores. |

## 8. Punto dulce del pase y el remate — `Golpes/Pase` y `Golpes/Remate` (script `golpes/golpe_dirigido.gd`)

Cada pase o remate tiene una **calidad** (0–100 %) según qué tan cerca del **punto ideal** estaba la pelota. Con 100 % sale entera y recta. Con menos, sale **más débil** y **más desviada** (al azar). Con 0 % casi no la empuja. Sobre la cabeza se ve "PASE PIES · toque 80%".

| Perilla | Hoy | Qué cambia |
|---|---|---|
| Punto dulce → **Distancia Ideal** | 0,5 m | Distancia ideal del centro del jugador a la pelota (delante o detrás). Menos de 0,41 no se puede: ahí están los pies. |
| Punto dulce → **Altura Ideal** / **Altura Ideal Rodilla** | 0,11 / 0,55 m | Con el pie (0,11 = en el piso) y con la rodilla. |
| Punto dulce → **Distancia / Altura Ideal Cabeza** | 0,3 / 1,7 m | Punto dulce de la cabeza (pase y remate). |
| Punto dulce → **Tolerancia Distancia** | 0,25 m | **Tamaño del punto dulce.** Más chico = más difícil. Hoy, 10 cm fuera = 60 %. |
| Punto dulce → **Tolerancia Altura** | 0,35 m | Lo mismo para la altura. |
| Si fallas → **Fuerza Minima** | 0,75 | Con calidad 0 sale con el 75 % de la fuerza: fallar castiga poco la potencia. |
| Si fallas → **Desvio Maximo** | 40° | Con calidad 0 se desvía hasta 40° hacia un lado: **el castigo principal es la dirección**. |
| Carga → **Fuerza Sin Carga** | 0,45 | Toque corto de L / J: sale con el 45 % de la rapidez. Mantener 0,8 s = 100 %. |
| Carga → **Error Carga** | 12° | Con carga máxima, desvío extra al azar: **más fuerza = más error**. |
| `Control` → **Tiempo Carga Tiro** | 0,8 s | Segundos manteniendo L o U para la fuerza máxima. |
| Remate → Salida → **Rapidez / Angulo Cabezazo** | 9 m/s / 0° | Fuerza y altura del remate de cabeza. |
| Pase → Salida → **Rapidez / Angulo Pase Cabeza** | 7 m/s / 15° | Pase de cabeza. |
| Remate → Volea → **Rapidez / Angulo Volea** | 17 m/s / 6° | Remate de volea. |
| Remate → Volea → **Distancia / Altura Ideal Volea** | 0,8 / 0,5 m | Punto dulce de la volea (en el medio de la zona rosada). |

**Mediciones (2026-12-06, con los valores de hoy):** pelota en el piso a 0,5 m delante → pase 100 %. A 0,6 m → 60 % (sale con 90 % de fuerza, hasta ±16° desviada). Detrás a 0,5 m → taco 100 %, hacia atrás. A la rodilla o al pecho → no sale ("rodilla: ahí no se golpea"). Delante de la cara → solo remate (cabezazo).
