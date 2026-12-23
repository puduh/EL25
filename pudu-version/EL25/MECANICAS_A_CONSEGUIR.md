# Mecánicas a conseguir — versión de Pudú (pudu-version/EL25)

> Actualizado: 2026-12-23 (lo de la reunión del 16 y lo programado el 23) · Rama: `mixto-kurt` · Godot 4.7.2 stable, física Jolt a 120 ciclos.
> **El plan del juego y todas sus decisiones:** golpes, zonas, sensación de la pelota (§7), arquero, reglas e IA; las 17 fases **con su estado** (§13), los **pendientes de Pudú** (§14, la única lista de preguntas abiertas) y lo que queda para después (§16).
> Cuando una decisión cambia, se reescribe aquí mismo: no se guardan versiones viejas (para eso está el historial de Git).
> ⏳ = falta decidir · ✅ = decidido · 💡 = propuesta de Claude, no decisión.
> **Cómo se trabaja** (cuándo preguntar, commits, pruebas): `CLAUDE.md` de esta carpeta. No se repite aquí.

---

## 1. Decisiones de organización ✅

| Tema | Decisión |
|---|---|
| Escenas de prueba | Todo junto en la escena de partida (`Testing3d.tscn`), **pero con funciones claras**. Cada pieza en su escena (`jugador`, `pelota`, `arco`…). |
| Golpes | **Cada tipo de golpe en su propio script** (nodo hijo del jugador). Pase y remate comparten `golpe_dirigido.gd`. |
| Largo de scripts | Se acepta pasar de ~150 líneas si el código es claro y se justifica en la cabecera. |
| Principio | **FLUIDEZ** y **respetar lo que existe** (ver `CLAUDE.md`). |
| Reuniones (2026-12-16) | **Semanales, los miércoles a las 10:00.** Lo que se decide ahí se escribe en este archivo (y lo que queda por hacer, en §19). |
| Modos de juego | **Clásico (por defecto)**, **Pudú++** y **+turbo** ✅ (2026-12-23: el Pudú++ más rápido). Cada modo tiene su condición de chilena (§5.7) y puede tener su regla de doble toque (§9.3: +turbo se juega a **un toque**). |

---

## 2. Controles ✅

| Botón | Qué hace |
|---|---|
| **Dominar** | Toque con la zona donde está la pelota (pies, rodilla, cabeza; pecho = control). **Con la pelota en el piso, la levanta** (no hay botón Levantar, decisión 2026-12-06). |
| **Pase** | Pase con fuerza regulable (mantener). Con la pelota atrás = **taco**. |
| **Remate** | Tiro al arco (mantener para cargar). Con la pelota atrás = **taco**. |
| **Correr** | Mantener mientras te mueves: de 3 a **5,5 m/s** (`jugador` → **Velocidad Correr**). Elegido mirando juegos y partidos reales: correr ≈ 1,3–1,8 veces el trote. **Estamina ✅**: alcanza para ~1,3 s de carrera (un pique corto, ~7 m; antes 4 s), se recarga en 5 s sin correr (quieto, el doble de rápido); vacía, vuelve a caminar hasta recargar un 30 %. El anillo de los pies la muestra (grupo **Estamina** en `jugador`). No es conducción: los roces siguen amortiguados. La IA corre si le faltan más de 3 m. |
| **Salto** | **Solo agrega altura.** En el aire se usan los mismos botones con la zona donde quede la pelota: delante de la cara → pase o remate de cabeza. No hay doble salto. **Chilena = mantener Remate + apretar Saltar**, desde el piso (§5.7). **Al arco, salto + izquierda o derecha = tirarse** (estirada, §8). |
| **Atajar** | Al arco: mantener para tomar la pelota con las manos (§8). **Fuera del arco: mantener = caminar sin girar** (fijar mirada): para acomodarse y dar la espalda a la pelota (taco). |
| **Globo** | **Mantener Pase y, sin soltarlo, apretar Dominar** cerca de la pelota: pase alto que **siempre pasa sobre la cabeza** de cualquier jugador (sube 3,3 m); la carga de Pase elige **qué tan lejos cae** (3 a 9 m). El que recibe tiene que acomodarse para dominar o cabecear. Si la pelota no llegó, espera como el buffer. |

- **Taco directo ✅ (2026-12-23):** mantener Pase o Remate y apretar **Atajar** = taco al tiro hacia atrás (la flecha se pone **morada** cuando saldría taco).
- **El golpe se hace según la zona del cuerpo donde está la pelota** y su **punto dulce** (§4).
- Los golpes salen **al soltar** el botón (mantener = carga).
- **Buffer ✅**: si sueltas antes de que llegue la pelota, el golpe espera hasta **0,4 s** y sale solo (`Control` → `buffer`). Es para la FLUIDEZ, no es timing.
- **Movimiento según la cámara activa** (W = fondo de la pantalla), para jugar con cualquier cámara.
- **Giro suave ✅**: el jugador gira de a poco hacia donde camina (media vuelta en 0,25 s, `jugador` → **Rapidez Giro**), igual las IA. Los golpes salen hacia donde mira en ese momento.
- Hoy hay un esquema, `control_teclado_mando.gd` (teclado o mando; la cámara se mueve sola). El esquema con mouse va con la escena de cámaras (fase 16).
- En el **Mapa de entrada**, cada acción tiene su tecla **y** su botón de mando ✅ (P1 = mando 1, P2 = mando 2, P3 = mando 3; botones en `CLAUDE.md`).
- **Varios jugadores en la misma PC**: acciones con prefijo `p1_`, `p2_`, `p3_` (teclas en `CLAUDE.md`). **Online por Steam** ✅: cada uno en su PC (§13, fase 17).
- Mostrar los botones en pantalla: se ve después.

---

## 3. Cuerpo y zonas de toque ✅

- **Altura 1,70 m**, los personajes de Kurt con gestos al golpear; la **dominada con el pie** y la **chilena** usan **animaciones de Mixamo** (§6).
- **Siete zonas calculadas** (no son `Area3D`; `zonas_toque.gd` las calcula y dibuja, giran con el cuerpo). Alcance 0,9 m y 80° a cada lado (generoso, por FLUIDEZ):

| Zona | Para qué sirve |
|---|---|
| Pies | Levantar, dominar, pase, remate. |
| Taco (detrás) | Pase o remate hacia atrás. No sirve para dominar. |
| Rodilla | Dominar; pase y remate de volea. |
| Pecho | Solo **amortigua** (sin botón): la pelota cae delante. |
| Frente (cabeza delante) | Pase y remate de cabeza. |
| Cabeza (encima) | Dominar de cabeza. |
| Volea (rosada, más adelante) | Remate de volea. |

- La pelota está **en una sola zona a la vez**: si toca dos, gana **la más cercana**.
- Las zonas **se ven** con las ayudas visuales (tecla Retroceso).

---

## 4. Sin timing: el "momento justo" lo da la física ✅ (decisión 2026-12-06)

- **No hay ventana de tiempo** (perfecto / bueno / malo en segundos). Pudú lo probó y se descartó como mecánica: queda como **sensación**.
- Hay que golpear cuando la pelota **está en el punto dulce** de la zona (posición), no medir un reloj.
- Cada toque tiene una **calidad** (0–100 %) según qué tan cerca del punto dulce estaba la pelota (distancia y altura). Dominar: calidad → control → desvío. Pase y remate: calidad → desvío (castigo principal) y un poco de fuerza.
- **Excepción: +turbo** ✅ (decisión de Pudú 2026-12-23). Ahí manda el **timing**: soltar Pase o Remate justo cuando la pelota llega a tu alcance (±0,08 s) = perfecto (destella y vibra fuerte); a 0,35 s de error, antes o después, sale floja y chueca. Con la pelota lenta o quieta sigue mandando el punto dulce. Clásico y Pudú++ no cambian.
- Anti-spam de Dominar: enfriamiento de 0,35 s. Apretar en falso no castiga (`castigar_apretar_en_falso` apagado).

---

## 5. Golpes

### 5.0 Las 4 alturas del jugador ✅
| # | Altura | Uso |
|---|---|---|
| 1 | Pies | Levantar, dominar, pase, remate |
| 2 | Rodilla | Dominar, pase y remate de volea |
| 3 | Pecho | **Solo control** (amortigua), no domina |
| 4 | Cabeza | Dominar (pelota encima); pase y remate de cabeza (pelota delante de la cara) |

### 5.1 Levantar ✅ (FLUIDEZ)
- Es **Dominar con la pelota en el piso**. Zona amplia y resultado mínimo garantizado: **siempre llega al menos al pecho**; en el punto dulce o cargado, **sobre la cabeza**.
- ⏳ La regla vieja de alturas (pie → rodilla → cabeza con un botón Levantar) y "solo golpear la pelota bajando" quedan en §14.

### 5.2 Dominar ✅
- Con el botón **Dominar**, en la zona donde esté la pelota. La pelota vuelve a la **misma altura** (pie → pie, cabeza → cabeza).
- Buen toque (punto dulce) → sube casi recta. Regular → se desvía un poco (hay que dar un paso). Malo → **sale lejos y descontrolada**.
- Sonido en cada dominada (`audio/efectos/dominada_1.wav`).
- **Cargas ✅ (decisión de Pudú 2026-12-07)**: cada **dominada seguida** suma una carga, hasta **3** en el Clásico, **1** en Pudú++ y **0** en +turbo (nodo `Cargas`, `jugador/cargas.gd`, valor **Maximo**). Con todas se enciende **tiene_4_cargas**: la chilena puede pegarle (§5.7). Se **pierden todas** si la pelota toca el piso, se reinicia, la toca otro o él da otro golpe (pase, remate). La chilena las gasta al intentarla.
- **Indicador ✅** (`IndicadorCargas`, `feedback/indicador_cargas.gd`, es parte del juego): una luz celeste sobre la cabeza por carga; con todas, se ponen **doradas y laten**, aparece un **aro dorado en los pies** y suena un **"ding"** de dos notas (armado en el script; se puede cambiar en **Sonido Lista**). Sin cargas no se ve nada.

### 5.3 Control de pecho ✅
- El pecho **solo recibe y amortigua** (sin botón): la pelota pierde fuerza y cae delante.

### 5.4 Pase ✅
- **Fuerza regulable**: mantener el botón.
- **Asistencia de pase ✅ (decisión 2026-12-06, cambia la anterior "sin asistencia")**: no es automática. Si apuntas a menos de 35° de un compañero **de cancha** (nunca al arquero), el pase se corrige un 85 % hacia él (antes 25° y 70 %; más fuerza también: **Rapidez Pase** 10,5 m/s, de cabeza 8; 2026-12-07); el error del punto dulce y de la carga se suma igual. `Golpes/Pase` → **Angulo Asistencia** y **Fuerza Asistencia** (0 = sin ayuda). **Asistencia de remate al arco ✅ (pedido de Pudú 2026-12-08, cambia el "sin asistencia en el remate")**: solo jugadores con teclado o mando (la IA apunta sola al palo libre). De frente es leve: si el arco está a menos de 25°, se corrige un 35 % hacia el centro del arco. De taco es fuerte: hasta 75° y un 90 %. `Golpes/Remate` → grupo **Asistencia al arco**. La mira (flecha) ya la muestra. **Taco fácil ✅ (decisión de Pudú 2026-12-08)**: mientras cargas Pase o Remate con la pelota detrás y cerca (`Control` → **Distancia Taco Facil**, 2,5 m), el jugador no gira; así la pelota queda a tu espalda y sale de taco.
- Si el cuerpo mira para otro lado, el pase sale peor. **Excepción:** con la pelota detrás sale **taco**.
- **Globo** ✅: ver §2. `Golpes/Pase` → grupo **Globo** (**Altura Globo** 3,3 m, distancias 3 y 9 m).

### 5.5 Remate ✅
- Se apunta con la **dirección** (stick / WASD).
- **Mantener para cargar**: más fuerza = **más error**.
- Lo que más castiga: **pelota fuera del punto dulce**; después, la **orientación** del cuerpo. Correr **no** castiga por sí solo.
- **Volea** (pelota en el aire): zona propia más adelante y a media altura (rosada), con su punto dulce.

### 5.6 Cabeza y taco ✅
- **Cabezazo**: el Salto solo sube al jugador (y sus zonas). Con la pelota en la zona **frente**, Pase o Remate cabecean; en la zona **cabeza** (encima), Dominar.
- **Taco**: sirve para **pase y remate**, no para dominar. Lo más fácil es el **taco directo** (§2); tiene su animación y deja una estela morada (2026-12-23). Para dar la espalda a la pelota: mantener **Atajar** (fijar mirada) y caminar hacia atrás o al lado.

### 5.7 Chilena ✅
- **Por modo (equipo, 2026-12-16):** cada modo tiene su propia condición para hacer la chilena; en **Pudú++ basta 1 dominada** ✅; en el Clásico hacen falta **3 seguidas**; en **+turbo no pide dominadas** (2026-12-23: dominar gastaría el único toque), va directo con el pase o el globo de otro. Lo de abajo es el Clásico.
- **Mantener Remate + apretar Saltar, desde el piso = chilena** ✅ (decisión de Pudú 2026-12-07; antes era saltar dos veces). El remate que se cargaba se cancela. El jugador **se agacha, salta, se voltea y patea por encima de su cabeza** en una **ventana** de la animación: la pelota que entre al alcance en ese rato sale (punto dulce **1,8 m** desde los pies, sobre la cabeza; zona generosa). Mientras dura no camina ni golpea.
- **Sale fuerte y baja hacia la espalda** ✅: si el arco está más o menos detrás (hasta 70°), **apunta DENTRO del arco** (a media altura y hacia el palo de su lado, compensando la caída). Antes salía hacia arriba porque la pelota rebotaba en la cabeza del propio jugador: ahora, durante la chilena, la pelota no choca con su cuerpo físico. Gol = "remate chilena" (puntos: §9).
- **No importa hacia dónde mira el jugador.** Se puede intentar también **desde un pase alto**.
- **Necesita todas las cargas ✅** (§5.2): con ellas le pega; **sin ellas no le pega y se cae** (como fallar: 2 s en el suelo y 50 % de lesión).
- **Fulgor ✅** (`Fulgor` en la pelota, `feedback/fulgor_pelota.gd`): con un **remate** (pie, volea, cabeza, taco) la pelota brilla **naranja** y deja una estela; con la **chilena**, **magenta**. Dura 0,9 s o hasta que otro la toque.
- **Siempre termina en el suelo**, de espaldas, y se para rodando: **toda la chilena dura ~2,3 s** (+0,4 s si falló). **Se ve con la tijera completa de Mixamo** (2026-12-07, pedido de Pudú: antes se tiraba de espaldas y se retorcía, caía "en el aire" y se paraba muy rápido): la animación marca los tiempos (despegue, patada, caída al piso, de pie) y la animación sube y baja el cuerpo ella misma, así que cae al nivel del piso (`convertir_mixamo.gd` pasa el movimiento de la cadera a los ejes del esqueleto Quaternius: antes quedaba flotando). Valores: `Golpes/Chilena` → grupo **Secuencia** (**Velocidad Animacion** más baja = todo más lento). **Sin pelota o sin cargas (falló): 50 % de lesión por 10 s**: camina al 60 %, no corre y no puede hacer chilenas. Se ve: **cruz roja que late sobre la cabeza con los segundos que quedan**, **disco rojo en el piso**, borde rojo abajo en la pantalla del que se lesionó (2026-12-23) y **cojea** al caminar (`IndicadorLesion`, `feedback/indicador_lesion.gd`). Valores: `Golpes/Chilena` → grupo **Lesión**.
- Ideas que **no** se eligieron: cámara lenta, tijera. (El aviso de chilena disponible sí entró: el indicador de cargas, §5.2.)
- Hecha en **`golpe_chilena.gd`** (nodo `Golpes/Chilena`). La IA también la hace (§10).

---

## 6. Feedback y debug ✅
- **Sonido en cada dominada** ✅. **Destello** en la pelota cuando un golpe sale con calidad ≥ 90 % ✅ (nodo `Destello`, `destello_toque.gd`).
- **Vibración ✅** del mando (`Control` → grupo **Vibración del mando**): golpe suave, toque casi perfecto fuerte (cuando destella), **roce sin querer** (avisa que ese toque cuenta para el doble toque) y atajada. Solo vibra el mando de un jugador humano.
- **Cargas ✅** (§5.2): una luz celeste sobre la cabeza por dominada seguida; con todas (chilena lista y remate más fuerte) se ponen **doradas y laten**, sale un **aro dorado en los pies** y suena un **"ding"** (`IndicadorCargas`). Sin cargas no se ve nada.
- **Fulgor ✅** (§5.7): solo con todas las cargas, la pelota brilla y deja estela: **naranja** en el remate, **magenta** en la chilena (`Fulgor` en la pelota). El taco deja una estela **morada** corta, con o sin cargas.
- **Lesión ✅** (§5.7): **cruz roja que late** sobre la cabeza con los segundos que quedan (10 s), disco rojo en el piso y **cojera** al caminar (`IndicadorLesion`).
- **Animaciones de Mixamo ✅** (2026-12-07): la **dominada con el pie** (pierna del lado de la pelota; la izquierda es la derecha en espejo) y la **chilena** (tijera completa con el giro de cadera: voltereta, patada, caída, rueda y se para; también si falla) usan animaciones de Mixamo pasadas al esqueleto Quaternius. `Cuerpo/Modelo` → grupo **Animaciones de Mixamo** (**Usar Mixamo** apagado = los gestos de antes). Los demás golpes siguen con gestos. Cómo agregar más: `modelo/mixamo/convertir_mixamo.gd`. **Los .fbx de Mixamo no se suben al repo** (decisión de Pudú 2026-12-07, por la licencia): solo la animación convertida (`animaciones_mixamo.res`).
- **Panel de debug** (`PanelDebug`, con las ayudas, tecla Retroceso): **un solo texto** arriba a la izquierda con altura y rapidez de la pelota, cadena de toques, último evento, **y por cada jugador** sus dominadas (récord) y su último golpe (zona, calidad, carga o control; verde = bien, rojo = mal). Cada `Feedback` arma sus líneas y el panel las junta (grupo `"feedback_jugador"`).

---

## 7. Pelota y sensación ("feeling") ✅
- Pelota de **0,22 m** de diámetro (radio 0,11; solo se cambia en `pelota.tscn`). Física a **120 ciclos por segundo** (más precisión, casi sin costo; se puede volver a 60 sin romper nada).
- Canchas de barrio, sin pasto: cemento de calle, cancha de cemento y de tierra, cada una con su material físico. **Hoy se juega en las 4 canchas de Kurt** (Barrio, Sintético, Calle, Valparaíso), completas (20 m de largo), para **hasta 4 jugadores**. (`cancha_baby.tscn` queda solo para abrir `Testing3d` con F6; `prueba_rebote`, `cancha_potrero` y `cancha_pasaje` se borraron el 2026-12-13.)

**Qué queremos sentir**
1. **La pelota solo se mueve fuerte cuando YO le pego con un botón.** Un roce sin querer con el pie o el cuerpo la mueve poco y la deja cerca (el cuerpo **amortigua**, no es una pared).
2. **Dominar caminando se siente natural**: la pelota avanza conmigo.
3. **Nada de pelota pegada al pie (magnetismo).** El control sale de acomodarse y del punto dulce.
4. **Sin conducción:** no se corre con la pelota (tocar → piso → tocar = doble toque = al arco).
5. **FLUIDEZ:** levantar y pasar son generosos; la dificultad está en hacerlo mejor.

**De dónde sale** (investigación 2026-12-06): *Rematch* quitó el magnetismo porque se sentía falso; en *FIFA* la distancia pelota-pie es un valor ajustado a mano; en *PES* moverse rápido quita control (idea a futuro); en foros de Unity/Godot lo común es un híbrido: física con la pelota libre y toques calculados al pegarle. Así funciona hoy.

**Dónde se ajusta** (los valores y su explicación están en el Inspector, cada uno con su comentario):
| Si se siente… | Mueve… |
|---|---|
| El roce la manda lejos / la deja muy muerta | `pelota` → **Rapidez Maxima Toque Cuerpo** (más bajo = amortigua más) |
| Al recibir con el pecho cae lejos o sobre los pies / no da tiempo de dominar | `pelota` → **Rapidez Salida Pecho** y **Rebote Toque Pecho** |
| La pelota se queda encima de la cabeza o pegada al cuerpo | `jugador.tscn` → `CuerpoFisico` → forma **cápsula** (punta redonda: la pelota resbala) y su **Radio** |
| Dominar caminando se queda atrás o se adelanta | `Golpes/Dominar` → **Herencia Movimiento** o **Avance Dominar** |
| Rueda demasiado | `pelota` → **Frenado Rodando** |
| Levantar sube poco | `Golpes/Dominar` → **Altura Desde Piso** (mínimo, hoy pecho) |
| Cuesta acertar las dominadas | `Golpes/Dominar` → **Tolerancia Altura / Distancia** |
| Cuesta pegarle a la pelota | `Cuerpo/Zonas` → **Alcance** (en `jugador.tscn`) y **Angulo Zona** |
| El golpe no sale si apreté antes | `Control` → **Buffer** |
| Pase o remate fallan mucho | `Golpes/Pase` o `Remate` → **Tolerancia Distancia** (tamaño del punto dulce) |

Se prueba de a un valor por vez con F5. Si se mueve una zona, revisar que el punto dulce de ese golpe siga dentro de ella (pasó con la volea).

**Físicas (equipo, 2026-12-16):** la física de la pelota actual **se deja** (es la "Clásica"). **Varias pelotas ✅ (2026-12-23)**, cada una con su física y su **skin**: Clásica, De cuero, Plástica y De playa (`pelota/tipos_pelota.gd`; fila **Pelota** del menú).

---

## 8. Arquero ✅
- **Cualquier jugador puede ir al arco** (`jugador.gd` → `al_arco`); el arquero separado se borró.
- Se mueve libre, puede tocarla las veces que quiera, **mantener Atajar** (mando: **LT** o LB) la toma con las manos (zona de manos). Si no aprieta, la rechaza con el cuerpo.
- **La pelota empieza en las manos del arquero** (al empezar, después de un gol y después de una salida; los demás no se mueven). **El arquero nunca hace falta por tirarla afuera, y si la tira fuera del arco (saque o quemar) no se reinicia: el juego sigue con el rebote** (pedido de Pudú 2026-12-08).
- Con la pelota en las manos: Pase = **saque**; Remate = **quemar** (desde los **15** puntos, §9.2).
- **Estirada ✅**: **salto + izquierda o derecha** = se tira hacia ese lado con las manos listas (la toma sola en el aire) y queda un momento en el suelo. Salto hacia adelante o atrás = salto normal. Se ajusta en `jugador` → grupo **Estirada**. La IA del arquero también se tira si un tiro le pasa lejos (`IA` → **Distancia Estirada**).
- **IA del arquero** ✅: `ia/control_ia.gd` con perfiles (`torpe`, `normal`, `bueno`: reacción, error, cuánto sale, cuánto espera para el saque), al azar si no se elige uno.
- 💡 El arquero recibe órdenes de un `Control` humano o de IA; el resto no cambia.

---

## 9. Reglas del 25 ✅

### 9.1 Puntos por gol
| Tipo de gol | Hasta los 20 | Desde los 20 |
|---|---|---|
| Chilena | 15 | **gana el juego** |
| Cabeza | 10 | 2 |
| Taco | 10 | 2 |
| Normal: con el pie, **de volea o de rodilla** (es el mismo gol; decisión de Pudú 2026-12-07) | 5 | 1 |

- Si un gol cumple dos tipos, **cuenta el de más valor**.

### 9.2 Llegar a 25 (regla de Pudú, 2026-12-23; reemplaza las del 7, 8 y 16 de diciembre)
- **El juego termina al llegar a 25**, con cualquier gol.
- **En 15**, el arquero ya quema y **cualquier gol vale 5** (queda en 20), **menos la chilena, que llega a 25** y gana.
- **Desde los 20**: normal 1, cabeza o taco 2, y **la chilena gana el juego**. Nunca se pasa de 25.
- **Quemar**: el arquero tira la pelota **fuerte con las manos** buscando pegarle a otro jugador. **Si le pega antes de picar, ese va al arco.** Si pica o sale, no pasa nada.
  - Desde los **15** puntos (hasta 24), y **siempre que tenga la pelota en las manos**. **Antes de los 15: saque normal.**
  - Si la atrapa **directo de un tiro**, el que tiró va al arco y el nuevo arquero empieza **con la pelota en las manos**.
  - **El lanzamiento del arquero (quemar o saque) reinicia la cadena de toques.** También la corta que la toque un transeúnte o el perro de la Calle.

### 9.3 Quién va al arco
- **Al inicio** (partida custom): **minijuego de dominadas** ✅ primera versión (2026-12-08): por turnos, el que hace **menos toques** antes de que la pelota toque el piso va al arco; si empatan en el número menor, repiten solo esos (un empate más arriba no importa: se empieza directo). Los CPU dominan de verdad, con sus animaciones: se acomodan bajo la pelota y la dejan caer al llegar a un número al azar de toques (o antes, si se les arranca). **Solo en este minijuego** la pelota es más difícil (se desvía un poco al azar después de cada dominada, y más si el toque fue malo; hay que moverse), y no hay pase, remate, chilena ni cargas. En la partida rápida empieza al arco el de la escena.
- **Durante el juego va al arco quien**: tira **fuera**, hace **doble toque** (tocar → piso → tocar, también con los pies) o tira **directo al arquero**.
- **Doble toque por modo (equipo, 2026-12-16):** la regla puede ser distinta en cada modo. En el **Clásico** queda como está (dominar varias veces seguidas vale). **Pudú++** usa la misma. En **+turbo** ✅ (decisión de Pudú 2026-12-23) vale la propuesta de Kurt: **nadie le pega dos veces seguidas**, haya picado o no; tiene que tocarla otro antes. Dominar también gasta el toque (sirve para levantársela a otro). Los roces sin botón no cuentan como golpe, y el arquero no hace faltas. El aro rojo aparece apenas le pegas. Los pases van más asistidos: buscan al compañero hasta 110° y se adelantan hacia donde corre. La IA también juega a un toque.
- **Fuera** = la pelota pasa por el lado del arco más de **0,5 m detrás** de la línea de gol (2026-12-23: antes, en la línea). Si sale de la cancha por otro lado, no es fuera: **solo se reinicia**.
- Al cobrar, un cartel chico dice quién va al arco y **el juego se congela un momento** (no recibe botones; 2026-12-23).
- **La única pena de una falta es ir al arco.** El nivel se reinicia; el marcador no.

### 9.4 Final
- Al llegar a **25**, **pierde el que está al arco**.
- **Castigo**: todos le pegan (patadas o pelotazos), **machacando botones** (fase 15).

### 9.5 Cómo se programa
- La pelota emite eventos (toque, piso, gol, fuera…). El **árbitro** (`arbitro_25.gd`) **solo escucha**, decide faltas y quién va al arco; `puntos_25.gd` suma. La pelota no sabe de reglas.

---

## 10. IA de jugadores ✅
- La IA **levanta, domina, recibe, da pases y remata**, y **se equivoca** según su perfil (llega mal ubicada, golpea antes del punto dulce, apunta corrido). Juega el que está más cerca de donde caerá la pelota (humano o IA); los demás esperan en su lugar. Nunca toca la pelota si fue el último y picó (no comete doble toque a propósito).
- **Goles primero ✅ (pedido de Pudú 2026-12-07)**: domina poco y **remata al palo que el arquero deja libre** (`IA` → **Apuntar Al Palo**); solo da un pase si está lejos del arco (más que la **Distancia Remate** del perfil) y un compañero está al menos **Ventaja Pase** m más cerca. Cerca del arco (**Distancia Lujo**) a veces busca un **gol de lujo**: **cabezazo** (una dominada cargada la sube a la frente; **Probabilidad Cabezazo**) o **chilena** (las dominadas que pida el modo, una más cargada que la sube recta, y mantener Remate + Saltar de espaldas al arco, calculando que la pelota llegue a la patada; **Probabilidad Chilena**). Si pierde las cargas o la pelota baja, remata normal. Medido (8 partidos): unas 2 chilenas por partido; goles de 0,1 a 1 por partido (con el arco de 5 × 2,1 m de Pudú y el arquero IA más torpe: **Cobertura** 0,7 y **Distancia Atajar** 3 m).
- Usa los mismos **perfiles** que el arquero (al azar).
- La IA "aprieta los mismos botones" que un humano: nodo `IA` del jugador (`ia/control_ia.gd`). Casilla **Activa**: prendida juega la IA y el teclado de ese jugador no hace nada. Hoy P2, P3 y P4 juegan con IA.
- **Fluidez de la IA** (medida con `pruebas_auto/fluidez_ia.tscn`, 8 partidos de 60 s con las 3 IA): de ~27 a ~42 golpes por minuto; el hueco más largo sin golpes, de ~9 s a ~5 s; la pelota quieta, de ~8 s a ~2 s por minuto. Qué la hizo fluir: el que no juega se ofrece de apoyo a 5 m de la pelota (`distancia_apoyo`); reacción más rápida; pase más suave (`vuelo_pase`); recibir de primera; rodear la pelota y no pararse encima de ella. Después: pies más chicos (`Pies` → radio 0,3 → 0,2 m, igual que el cuerpo): roces de pies −54 %, roces totales de ~4,4 a ~3,4 por minuto. Después: cuerpo en cápsula de radio 0,16 (antes cilindro 0,2 con tapa plana: la pelota se quedaba ~3 s sobre la cabeza) y pecho que la suelta un poco más arriba y adelante; de 5 juegos de valores probados fue el mejor: roces de ~3,6 a ~1,8 y faltas de ~1,2 a ~0,6 por minuto, y recibir al pecho deja la pelota a ~0,45 m para dominar antes del piso. **Cancha de baby (16 × 14 m, 4 jugadores, 2026-12-07):** 45 golpes por minuto (igual), pero pelota quieta ~3,6 s por minuto (antes ~0,9), hueco más largo ~5,8 s (antes ~4) y menos goles: falta ajustar la IA a la cancha chica.

---

## 11. Cámara (escena aparte, solo para mostrar y analizar) ✅
- **Escena separada** con su propio jugador y script, para **no mezclar** botones ni jugabilidad con la partida.
- **Tercera persona** ✅ (`Camara3aPersona`, cuelga de P1): detrás y arriba del jugador, mirando un poco hacia abajo; se ven el entorno, la pelota y hacia dónde va el remate. El stick derecho o el mouse la giran.
- **Primera persona**: **se puede mirar los pies**.
- **Primera persona** (cámara 1A de P1) ✅: se mira con el **stick derecho** del mando o con el **mouse** (el mouse queda atrapado en la ventana; Esc lo suelta, clic lo atrapa). Mirando hacia abajo **se ven los pies**. Valores: nodo `Control` del jugador → grupo **Mirar en primera persona**.
- En esta escena el movimiento es **relativo a la cámara** (W = hacia donde mira la cámara).
- **Regla de todas las cámaras (equipo, 2026-12-16): nunca se pierde de vista la pelota.** En las cámaras aéreas los muros la tapan: por eso hay una **flecha sobre la pelota** que se queda en el borde si sale de la pantalla (2026-12-23) y **muros que se vuelven transparentes** cuando la pelota queda detrás ✅.

---

## 12. Organización
El estado real de la carpeta (escenas, nodos, scripts y teclas) está en `CLAUDE.md` de esta carpeta. Cómo se hablan las piezas (llamadas hacia abajo, señales hacia arriba):
- `Control` lee botones → le dice a `jugador` "muévete" y a `Golpes/<golpe>` "golpea".
- Cada golpe le pregunta a `Zonas` en qué zona está la pelota, calcula la calidad con su punto dulce → llama a la pelota.
- La `pelota` emite eventos → `Arbitro`, `Puntos`, `Marcador` y `PanelDebug` escuchan.
- La IA usará un `Control` propio que "aprieta los mismos botones".

---

## 13. Fases (una a la vez) y su estado

✅ hecha · 🟡 a medias (dice qué falta) · ⬜ por hacer. **Este es el único lugar donde se lleva el estado.**

| # | Fase | Estado | Cómo se prueba |
|---|---|---|---|
| 1 | Pelota a 0,22 m + física a 120 ciclos. | ✅ | `prueba_rebote.tscn`: rebote creíble. |
| 2 | Registro de eventos en la pelota + panel de debug. | ✅ | Cada toque, piso, gol aparece en el panel. |
| 3 | Dividir el jugador: `jugador.gd` + `Control` + `Golpes` (un script por golpe). | ✅ | Todo funciona igual que antes. |
| 4 | Persona 1,70 m + zonas visibles + punto dulce y calidad. | ✅ | Se ven zona y calidad del toque. |
| 5 | Levantar = Dominar desde el piso (sin timing), generoso. | ✅ | Prueba automática: pecho siempre, cabeza en el punto dulce. |
| 6 | Dominar con calidad, control y desvío; pecho que amortigua; carga. | ✅ | Dominar seguido exige acomodarse. Prueba automática: 3 dominadas = chilena lista; al piso se pierden. |
| 7 | Pase (fuerza, orientación) + taco + globo. | ✅ | Prueba automática: el globo sube sobre la cabeza y es un solo golpe. |
| 8 | Remate (carga y error, volea, taco). | ✅ | Goles con error según calidad y carga. |
| 9 | Salto + cabezazo (pase y remate de cabeza). Chilena (mantener Remate + Saltar). | ✅ | Pruebas automáticas: cabecea saltando; chilena de espaldas al arco = gol; chilena sin pelota = cae y se lesiona. |
| 10 | Feedback: sonido, destello, vibración; cargas (luces, aro y "ding"), fulgor, lesión (cruz y cojera); animaciones de Mixamo (dominada con el pie, chilena). | ✅ | Se siente el toque perfecto. Pruebas automáticas: aro dorado con todas las cargas, fulgor solo con cargas, cruz roja al lesionarse. |
| 11 | Arquero: moverse, atajar / rechazar, saque y quemar; control humano. | ✅ | Prueba automática: saque y quemar. |
| 12 | IA del arquero con perfiles. | ✅ (primera versión) | Prueba automática: ataja un tiro recto y saca. |
| 13 | Árbitro del 25: puntos, del 20 al 25, quién va al arco, final. | ✅ (minijuego de dominadas al inicio, escena aparte, en la partida custom) | Pruebas automáticas: puntos, doble toque, quemar. |
| 14 | IA de jugadores. | ✅ levantar, dominar, recibir, pase, remate, evitar el doble toque, jugar la pelota pegada a un muro, goles primero (remate al palo libre), cabezazo y chilena con cargas (Pudú, 2026-12-09: queda así) | Prueba automática: levanta y pasa. Con P2 y P3 en IA el juego sigue solo. |
| 15 | Castigo (machacar botones). | 🟡 hecho: escena aparte `minijuego_patadas`, cada uno patea una vez en 2 fases (timing 3 veces + machacar 3 s); perfecta, media, débil o al aire; etiqueta "WEON PENCA" al perdedor en la partida siguiente; patadón animado (impulso atrás y golpe) y caída de verdad (se arquea, vuela, cae de guata, se arrastra y patalea), con sonido de golpe, quejido y caída · falta: quejido de verdad (hoy es el grito de esfuerzo más grave) | Al llegar a 25: botones "A partir rajas" y "Pelotazo en la raja". |
| 16 | Cámaras (1ª y 3ª persona y las del análisis de cámara). | 🟡 hecho: 7 cámaras en Testing3d (F2 o Select), mirar con stick o mouse · falta: ¿escena aparte? (⏳ §14) | Prueba automática: cambiar de cámara y mirar en 1ª persona. |
| 17 | Varios jugadores en la misma PC (`p1_` a `p4_`). | 🟡 hecho: hasta 4 en la misma PC (P4 solo con mando) y **online por Steam**: sala, selección de personaje de a uno, dominadas, partida, patadas o pelotazos y volver a la sala · falta: probarlo entre PCs por Steam con lo nuevo; los archivos de Steam para Linux y Mac | Dos o tres personas juegan a la vez. |
| 18 | Menús y opciones (§18). | 🟡 hecho: pantalla inicial, partida rápida (unirse con mando), pausa, opciones (sonido, video, controles) guardadas, cómo jugar, créditos, pantalla final · partida custom: armar personaje (camiseta o equipo sin repetir, cuerpo, peinado, barba, pelo, piel, guata) → minijuego de dominadas → partida → minijuego de patadas · falta: elegir cámara en la custom | F5 abre el menú. Probado en la nube con capturas de cada pantalla; pruebas automáticas siguen en verde. |

---

## 14. Pendientes de Pudú (⏳)
**La única lista de preguntas abiertas.** Cuando se decide una, se borra de aquí y la decisión se escribe en su sección. (Revisada en la reunión del 2026-12-16: se borraron las que quedaron decididas.)

1. **Doble toque en Pudú++**: +turbo ya tiene su regla (§9.3). ¿Pudú++ se queda con la del Clásico, como hoy?
2. **Minijuego al llegar a 25** (patadas y "Pelotazo en la raja"): quedó pendiente en la reunión. ¿Se mantienen los dos para elegir? ¿Qué le falta a las patadas (carrera, cámara, puntaje, quejido de verdad)?
3. **Idle** (quieto en la partida): se prueba más adelante. Hoy va A (gestos de dominadas); alternativas B (la cabeza sigue la pelota), C (saltitos cuando la pelota está cerca), D (idles de Mixamo).
4. **Atajar**: en los temas se decidió dejarlo igual (0,15 s y 0,8 s), pero en la revisión se anotó 0,14934 s y 0,75 s. ¿Se cambia?
5. **Custom** (Siguiente, Al azar, pantalla de carga con lámina): en la revisión se pidió ajustar, pero no se entendió qué había que revisar. Volver a mirarla juntos.
6. **Cámaras**: ¿cuál va por defecto y hace falta una escena aparte solo de cámaras? (La regla de no perder la pelota ya está decidida, §11.)
7. **Responsables y fechas** de las tareas de §19: la tabla de la reunión quedó sin nombres.

---

## 15. Arte (para otro momento)
- Hoy: los **6 personajes de Kurt** con sus animaciones; la dominada con el pie y la chilena usan **animaciones de Mixamo** pasadas a su esqueleto (`modelo/mixamo/`). El muñeco Quaternius se borró el 2026-12-13 (decisión de Pudú).
- **Dirección de arte (equipo, 2026-12-16): Dani es el director artístico** (concept art e ideas creativas). Parte con: fondo de la pantalla inicial, música del menú y de la partida, quejido de verdad para las patadas, canchas nuevas y arcos de calle.
- Investigación de estilo pendiente. Referencia de tono: juego colorido de pegarle a la pelota, estilo pelea (tipo *Lethal League*, en los referentes del GDD).

---

## 16. Para después
**Versión final** (después del testeo, siguiendo la arquitectura del equipo): **dividir los scripts largos** (`jugador.gd`, `control_ia.gd`, `pruebas_auto.gd`, cada uno dice cómo en su cabecera; por ahora no se dividen) · reordenar en escenas propias con números en archivos de datos · zona de desvío del arquero a los costados · superficies tierra y calle (tierra: rebota poco, frena más, bote algo irregular).

**En el tintero** (prioridad baja): trucos en el aire estilo FIFA Street (vuelta al mundo como variante de Dominar, sin tocar las reglas del 25) · el que la tiró fuera va a "buscarla" antes de reiniciar · techo invisible (¿hace falta?) · choque accidental entre jugadores (sin botón de empujar) · comba (Magnus) · resistencia del aire realista · plugins Phantom Camera y Debug Draw 3D.

**Ideas de Daniel** (2026-12-09; **aprobadas para más adelante** en la reunión del 2026-12-16, no se programan aún):
- **Arcos de calle modificables:** el arco puede ser dos mochilas, un poste + una botella, etc. Los tipos de arco se van desbloqueando como ítems al ganar partidas.
- **La pelota se cae a la casa de un vecino:** a veces la devuelven; de vez en cuando vuelve **desinflada** porque la mordió el perro (pelota más lenta y con menos bote).

**Ya decidido que NO va:** timing (ventanas de tiempo; salvo en +turbo, §4), conducción, empujones, pase automático, botón Levantar. **"Golpear la pelota bajando" no es regla** (equipo, 2026-12-16).

**Ya decidido que SÍ queda (equipo, 2026-12-16):** `dominada.wav` es del equipo y se queda. Lo que se borró en la limpieza del 2026-12-13 (pasaje, potrero, barrio v1) **no vuelve**.

---

## 18. Menús y opciones (plan de Pudú, 2026-12-07)

```
Pantalla inicial (un partido en vivo de fondo; el arte lo verá Dani)
├─ JUGAR → Cancha, Modo y Pelota → Juego rápido · Elige tu jugador (custom) · Online · Solo dominadas
├─ Partida rápida → Unirse (cada uno aprieta A o una de sus teclas) → PARTIDA
│                    (personajes al azar, la cancha elegida o al azar, cámara Lateral TV; el resto lo juega la IA)
├─ Partida custom → Unirse → Armar personajes (camiseta o equipo sin repetir, cuerpo, peinado, barba, pelo, piel, guata)
│                    → MINIJUEGO DE DOMINADAS (el que hace menos va al arco) → PARTIDA
├─ Online → crear o buscar sala → selección de personaje de a uno → dominadas → PARTIDA → castigo → volver a la sala
├─ Opciones → Sonido (general, música, efectos) · Video (tamaño de ventana, pantalla completa, calidad) · Controles (P1 a P4)
├─ Cómo jugar · Créditos · Salir
PARTIDA ── Esc o Start ──> Pausa: Continuar · Reiniciar · Opciones · Volver al menú
   └─ llega a 25 → Pantalla final: "[jugador al arco], te ganaste [jugadores − 1] patadas en la raja" → A partir rajas o Pelotazo en la raja → MINIJUEGO (patadas: timing 3 veces + machacar 3 s, una patada cada uno) → Otra partida (el perdedor con "WEON PENCA") o menú
```
- **Minijuegos = escenas aparte** (decisión de Pudú 2026-12-08), en `escenas/pruebas/minijuegos/`. Se prueban solos con F6 (juega PLAYER 1 con teclado). `GameManager` les pasa quién juega, los colores y quién perdió.
- **Las opciones se guardan** en `user://opciones.cfg` (en Windows: `%APPDATA%\Godot\app_userdata\25 streetsoccer - Pudu\`).
- **Unirse:** con mando, A o Start toma el primer puesto libre y ese mando queda para ese jugador. Con teclado, una tecla del jugador toma su puesto (P1, P2 o P3).
- **Más adelante (decisión de Pudú):** nivel de la IA, más canchas. **No van por ahora:** vibración y sensibilidad de cámara en Opciones.
- Desde el menú, la partida empieza con las **ayudas visuales apagadas** (Retroceso las prende).

---

## 19. Por hacer (reunión del 2026-12-16, revisado el 2026-12-23)
Se hace **una cosa por tarea**; al terminar, se borra de aquí y se anota en su sección y en `MECANICAS.md`. Responsables y fechas: pendiente (§14.7). Lo que ya se hizo de esta lista está en `MECANICAS.md` (nombre sobre la cabeza, señal sutil de autos, transeúntes y perro, "Pelotazo en la raja", menús sin "¿cuántos juegan?", ambiente que cambia, +turbo, chilena por modo, pelotas, flecha de la pelota, muros transparentes, online, solo dominadas).

**Reglas y modos**
- **Modos de juego de barrio**: hechas las dominadas. Faltan arco a arco, macha patá y otros (primero sus reglas).

**Contenido nuevo**
- **Animaciones de Mixamo** que faltan: pase, remate, cabezazo, pecho, dominada de rodilla, dominada de cabeza, arquero y cojear (hay que bajarlas con la cuenta de Mixamo).
- **Canchas nuevas** (además de las de Kurt; Dani también hace canchas) y más **niveles interactivos** (hoy: autos, transeúntes y perro en la Calle).
- **Cosméticos coleccionables** que se ganan con logros.
- **Modelo del perro** de la Calle (hoy hecho con formas simples).

**Compatibilidad**
- **Linux y Mac** ✅ armadas el 2026-12-23 (quedaron en `builds/`, que no se sube). Falta probarlas en un equipo real. Para armarlas de nuevo hay que bajar otra vez las plantillas de Godot 4.7.2 y copiar `linux64/` y `osx/` de GodotSteam 4.24 en `addons/godotsteam/`. La de Mac además pide prender Ajustes del proyecto → *Import ETC2 ASTC*: hacerlo en una copia del proyecto, porque vuelve a importar todas las texturas.

**Flujo de trabajo**
- `ui/menu_inicio/menu_inicio.tscn` ya no existe (se borró el 2026-12-13): si Godot la recrea es porque quedó abierta en una pestaña del editor; se cierra la pestaña. `ui/tema.tres`: Godot le agrega los `uid` que le faltan. El 2026-12-23 se subió una vez así, igual que `Testing3d.tscn` (con el visto bueno de Pudú), para que Godot deje de marcarlos. Si vuelven a aparecer cambiados sin que nadie los tocara, no se suben (*Discard changes* en GitHub Desktop).

---

## Anexo — Análisis que respalda estas decisiones

### A. Dominar con cargas y sin cargas
- **Sin cargas**: aciertas el punto dulce y sigues; fallas y se cae. Simple, pero puede volverse monótono.
- **Con cargas**: cada toque perfecto suma impulso. Encaja con el pilar "lucirse paga" y conecta con la chilena. El costo: mostrarlas en pantalla y balancear.
- **Unión de ideas**: la calidad del toque decide el desvío (punto dulce = casi recta; lejos = se va y hay que acomodarse). Así el toque y el "acomodarse" son una sola mecánica.

### B. Zonas: cómo se elige el golpe
- El **botón** decide la intención (dominar, pase, remate) y la **zona donde está la pelota** decide la variante (pie, rodilla, cabeza, pecho, taco). Así no se multiplican los botones.
