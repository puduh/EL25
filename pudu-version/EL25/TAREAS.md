# Tareas y decisiones — pudu-version/EL25

> Lista de trabajo de la versión de Pudú. Se avanza **una tarea a la vez**, con confirmación de Pudú en cada paso.
> Estado: ⏳ pendiente · 🔧 en progreso · ✅ hecha · 🗄️ en el tintero
> Las decisiones de diseño de esta lista se llevan al GDD (`docs/`) cuando el equipo las valide.

## Principio de diseño: FLUIDEZ (manda sobre todo lo demás)
El juego debe sentirse **fluido** en su ciclo principal, que se repite todo el partido:
1. **Levantarla** (del piso).
2. **Dar un pase.**
3. El que recibe, **levantarla** (o dominarla).
4. **Dar pase o rematar.**
5. **Fallar y al arco**, o **gol y sumar puntos**.
6. **Repetir.**

Si levantarla o pasarla se complica, el juego se frena y aburre. Por eso estas acciones son **generosas**: zona amplia, buffer (apretar un poco antes igual vale) y un resultado mínimo garantizado. La dificultad va en el punto dulce (hacerlo **mejor**), no en lograrlo. Toda mecánica nueva se revisa contra este ciclo.

## Decisiones tomadas
| Fecha | Decisión |
|---|---|
| 2026-12-05 | **Todos los personajes son `CharacterBody3D`.** `pj2` (bloque) y `arquero` sin IA y sin controles: quietos. |
| 2026-12-05 | **La pelota no choca con el cuerpo del jugador.** Se relacionan por una **zona de toque** delante de los pies. ~~Por ahora la zona de toque vive dentro del script del jugador~~ → hoy está en `Cuerpo/Zonas` (`zonas_toque.gd`), y desde el 2026-12-06 el cuerpo sí choca (amortigua). |
| 2026-12-05 | **Arquero:** por ahora solo una **zona de atajada centrada en la cara**. La zona de desvío (costados) queda para después. |
| 2026-12-05 | **"Fuera" = la pelota pasa por los lados o por arriba del arco**, es decir, pega en el muro del arco pero fuera del área de gol. Hoy es un muro para controlarlo mejor; después puede ser espacio vacío con solo el área que detecta. Si la pelota se va de la cancha por otro lado (costados de la cancha o por encima de todo), no es "fuera": **solo se reinicia el juego**. |
| 2026-12-05 | **Canchas de barrio, sin pasto:** cemento de calle, cancha de cemento y cancha de tierra. Cada superficie con su material físico. |
| 2026-12-05 | **Pelota:** hoy 0,6 m (greybox). Quedará más chica: los números se ajustan siempre según la pelota con que se trabaje. |
| 2026-12-06 | **Física a 120 ciclos por segundo** (antes 60): mejor precisión de los golpes. Si algún día el juego anda lento en un PC débil, se puede volver a 60 sin romper nada. |
| 2026-12-06 | **Pelota de tamaño real: 0,22 m** (radio 0,11). El radio solo se cambia en `pelota.tscn`; los scripts lo leen con `radio()`. |
| 2026-12-05 | **Escenas de prueba:** todo lo que es testeo vive en `escenas/pruebas/<tema>/` (por ejemplo `escenas/pruebas/pelota/prueba_rebote.tscn`). Lo que funcione se saca después a la carpeta de escenas general. La estructura de esta versión la decide Pudú. ⚠️ **Posible cambio a la arquitectura de `main`** (hoy usa `entities/`): se revisa **en conjunto con el equipo**, no se cambia por separado. |
| 2026-12-05 | **Pies que empujan:** el jugador tiene un nodo `Pies` (capa 5) que empuja la pelota con la física al caminar; cuenta como toque. Reemplaza "la pelota no choca con el jugador" solo para los pies. |
| 2026-12-05 | **Doble toque = toque → piso → toque** del mismo jugador (también con los pies). Faltas (doble toque, fuera, directo al arquero) muestran "PLAYER 1 AL ARCO" y reinician la pelota. |
| 2026-12-05 | **Movimiento según la cámara activa** (W = fondo de la pantalla), para poder jugar con cualquier cámara. |
| 2026-12-06 | **Levantar y Dominar son un solo golpe: Dominar (K)**, que también saca la pelota del piso. La tecla J queda libre (cambia la regla 5.1 del documento). |
| 2026-12-06 | **Sin asistencia en pase y remate:** salen hacia donde mira el jugador (se quitaron los interruptores de ayuda). |
| 2026-12-06 | **Cuerpo con física:** la pelota rebota en el cuerpo (cilindro de 1,70 m, radio 0,2) y cuenta como toque. |
| 2026-12-06 | **3 zonas para dominar: pies, rodilla y cabeza.** En el pecho no se domina ni se levanta. En la cabeza solo se domina con la pelota POR ENCIMA de la cabeza, no delante de la cara. Zonas en `zonas_toque.gd` (nodo `Cuerpo/Zonas`), visibles en pantalla. |
| 2026-12-06 | **Sin conducción:** no hay mecánica de correr con la pelota (tocar → piso → tocar = al arco). El roce sin querer con pies o cuerpo se **amortigua** (sale lenta, casi sin rebote). Dominar caminando hace que la pelota avance contigo. Valores de sensación en `FEELING_PELOTA.md`. |
| 2026-12-05 | **Sin empujones.** Es todos contra el arquero (que va rotando): no hay botón de empujar. |
| 2026-12-06 | **Dominada cargable:** K golpea al soltar; mantenerlo sube más alto y recto (desde la rodilla llega a la cabeza). |
| 2026-12-06 | **El pecho solo recibe y amortigua:** no golpea. **Taco:** pase y remate también por detrás (sale hacia la espalda). **Cabezazo:** solo remate, con la pelota delante de la cara. Pase y remate solo a la altura de los pies, con **punto dulce** chico: si fallas, sale débil y desviada. Las faltas pueden no reiniciar (`reiniciar_en_falta`). |
| 2026-12-06 | **Sin timing.** No hay ventana de tiempo (perfecto/bueno/malo): el momento justo lo da la física y la calidad sale del **punto dulce** (posición). Queda como sensación, no como mecánica. |
| 2026-12-06 | **Pase** también de rodilla y de cabeza. **Remate de volea**: zona propia más adelante y a media altura (rosada). |
| 2026-12-06 | **Pase y remate se cargan:** golpean al soltar L / J; mantener = más fuerza y más error. |
| 2026-12-06 | **Marcador del 25** arriba al centro (cambia de color hacia el 25). Goles: cabeza 10, volea 5, taco 5, normal 1 (chilena 15 cuando exista); del 20 al 25 solo especiales, 1 cada uno. ⏳ Supuesto: antes de 20, un gol que pasaría de 20 se queda en 20. Volea = remate o pase desde la zona de volea o de la rodilla. |
| 2026-12-06 | **Feedback de dominadas** pasa arriba a la izquierda, con la letra del panel. Aviso de falta: "PLAYER 1 AL ARCO" + la razón ("la tocó dos veces", "tiró fuera", "tiró directo al arquero"). Sin cartel de "¡TACO!". |
| 2026-12-06 | **Modelos 3D** (Quaternius, CC0) para los tres: P1 hombre pelado polera azul, P2 mujer con moño polera naranja, arquero con barba sin polera. Solo visual; patada todavía sin animación. |
| 2026-12-06 | **Todos se mueven con teclas:** pj2 pasa a ser PLAYER 2 (instancia de jugador.tscn: flechas, Num0 salta, Num1/2/3 golpes). Arquero camina y salta (TFGH, Y), sin golpes. P1 ya no usa las flechas. |
| 2026-12-06 | **Los tres son jugadores y pueden ser arquero.** pj3 (TFGH, Y, V/B/N) empieza de arquero. El arquero no golpea, mira a la cancha y ataja. **Falta = reinicio del nivel** (no del marcador) y el culpable pasa al arco. Remate en **J** (U es incómoda). |
| 2026-12-06 | **Estado "al arco"** (`al_arco`): movimiento libre, puede tocarla las veces que quiera, **tomarla con la mano** (mantener atajar: I / Num5 / C), empieza el nivel en el arco con la pelota, pase = saque, remate = **quemar** (solo 20–24). Directo al arquero = tomarla de un tiro sin pique. Quemar fallido (pica o sale) no es falta. |
| 2026-12-06 | **Anillo de carga** en los pies: aparece y late solo mientras se mantiene un golpe (verde dominar, azul pase, naranja remate). **Escenario de pase** (`escenarios/escenario_pase.tscn`, F6): a los 2 s P2 le pasa a donde está P1. |
| 2026-12-06 | **Árbitro definitivo (de prueba) separado en partes:** `Arbitro` decide y avisa con señales, `Puntos` cuenta, `Marcador` muestra, `PanelDebug` muestra datos. **Ayudas visuales con un clic:** casilla `Mostrar Ayudas` (raíz de Testing3d) o F1. |
| 2026-12-06 | **Animaciones:** patadas, cabezazo, pecho y brazos son **gestos hechos por código** (`gestos_modelo.gd`; no hay animaciones gratis de patear). Saque y quemar = `OverhandThrow` (librería 2 de Quaternius, CC0). Rechazo del arquero = `Punch_Jab`. ⏳ Pudú revisa Mixamo por si hay patadas mejores. |
| 2026-12-06 | **Levantar generoso (fluidez), usando lo que ya existía:** zonas más amplias para todos (`alcance` 0,6 → 0,9 en jugador.tscn, `angulo_zona` 60° → 80°, `alcance_volea` 1,0 → 1,3 para que la volea no se achique). Desde el piso sube como mínimo `altura_desde_piso` (1,6 → 1,3 = pecho) y, en el punto dulce (`distancia_ideal`) o cargado, hasta `altura_ideal_cabeza` (sobre la cabeza). **Buffer** (lo único nuevo): si sueltas el golpe antes de que llegue la pelota, espera hasta 0,4 s y sale solo (`buffer` en el Control). Apretar en falso ya no castiga (`castigar_apretar_en_falso` apagado). Dominadas con más tolerancia (altura 0,35 → 0,45, distancia 0,5 → 0,6). **Sonido** en cada dominada (`feedback/dominada.wav`). |
| 2026-12-06 | **Regla de trabajo: respetar lo que existe.** Cada ajuste (sobre todo de feeling) modifica primero valores de lo que ya hay. Solo se agrega algo nuevo si es una mecánica que no existía, preguntando antes. La primera versión del levantar agregó ~150 líneas; rehecha con lo existente quedó en una fracción. |

---

## A. TESTEO (greybox, para el miércoles y las pruebas de mecánica)

### A1. Cancha y personajes
| # | Tarea | Estado |
|---|---|---|
| 1 | Convertir `pj2` y `arquero` a `CharacterBody3D` (quietos, apoyados en el piso) | ✅ |
| 2 | Colisiones del piso y los muros a `BoxShape3D` | ✅ |
| 2b | Pelota como escena propia: `escenas/pruebas/pelota/pelota.tscn` | ✅ |
| 3 | Material físico **cemento** (`escenas/pruebas/pelota/cemento.tres`) y escena `prueba_rebote.tscn` | ✅ |

### A2. Pelota: física y forma (paso A)
| # | Tarea | Estado |
|---|---|---|
| 4 | Parámetros clave: masa 0,45 · rebote **0,6** (rebota al 66 % de la altura sobre cemento) · fricción 0,5 · frenado lineal 0,1 · frenado de giro 0,3 | ✅ |
| 5 | Script `pelota.gd`: detección continua, aviso de contactos, "tocó el piso", frenado al rodar, reinicio con tecla R o al caer del mapa. Despierta la pelota al golpearla (si estaba "dormida", ignoraba el golpe) | ✅ |
| 5b | Cuánto rueda: elegida la opción b → `frenado_rodando` 1,0 + frenado de giro 0,3: a 5 m/s recorre 6,2 m | ✅ |

### A3. Arco (paso B)
| # | Tarea | Estado |
|---|---|---|
| 6 | Área de gol que reconozca a la pelota (`escenas/pruebas/arco/arco.tscn`, señal `gol`) | ✅ |
| 7 | Área de "fuera" en el muro del arco (señal `fuera`) | ✅ |
| 8 | Si la pelota sale de la cancha por otro lado (más de 16 m del centro o más de 12 m de alto): reiniciar (`escenas/pruebas/partida/partida_prueba.gd`) | ✅ |

### A4. Arquero (paso C)
| # | Tarea | Estado |
|---|---|---|
| 9 | Zona de atajada centrada en la cara (`escenas/pruebas/arquero/arquero.tscn`, señal `atajada`). Un tiro bajo al cuerpo hoy solo rebota | ✅ |

### A5. Jugador ↔ pelota (pasos D y E)
| # | Tarea | Estado |
|---|---|---|
| 10 | Jugador en su propia escena (`escenas/pruebas/jugador/jugador.tscn`, antes `pj`) | ✅ |
| 11 | Zona de toque del jugador (función `pelota_en_zona`; hoy la calcula `Cuerpo/Zonas`) | ✅ |
| 12 | Golpes: **dominar** (K, también levanta), **pasar** (L) y **rematar** (J) | ✅ |

### Controles y capas de choque (prueba)
| Tecla | Acción |
|---|---|
| WASD / flechas | Mover **según la cámara activa** (W = hacia el fondo de la pantalla). Interruptor `mover_segun_camara` en `jugador/Control` |
| Espacio | Saltar |
| K / L / J | Dominar (también levanta del piso) / pase / remate. U (p1_levantar) no hace nada |
| R | Reiniciar la pelota |

| Capa | Nombre | Quién está ahí |
|---|---|---|
| 1 | mundo | piso y muros |
| 2 | jugador | `jugador` (choque con el mundo) |
| 3 | pelota | `pelota` |
| 4 | personajes_quietos | `pj2` (bloque) y `arquero` |
| 5 | pies | `jugador/Pies` (cilindro bajo que empuja la pelota) |
| 6 | cuerpo_jugador | `jugador/CuerpoFisico` (la pelota rebota en el cuerpo; cuenta como toque) |

La pelota choca con mundo, personajes quietos, **pies** (capa 5) y **cuerpo del jugador** (capa 6). Las áreas (gol, fuera, atajada) solo miran la capa pelota.

### Prueba automática (2026-12-05)
| Prueba | Resultado |
|---|---|
| Levantar | sube 1,49 m (objetivo 1,6: el frenado del aire le quita un poco) |
| Dominar | 8 toques seguidos sin tocar el piso |
| Pasar al bloque | llega a 0,8 m del bloque y lo toca |
| Rematar desde el costado | gol |
| Tiro a la cara del arquero | atajada |
| Tiro al muro, fuera del arco | fuera |
| Pelota por encima de 12 m | reinicio |

### A6. Fase 1 — Pelota a tamaño real + 60 vs 120 ciclos (2026-12-06)
| # | Tarea | Estado |
|---|---|---|
| 13 | Pelota a **0,22 m** de diámetro (radio 0,11). Masa, rebote, fricción y frenados se mantienen (se re-midieron y siguen bien) | ✅ |
| 14 | `pelota.gd`: funciones `radio()` (lee el radio de la forma de choque) y `colocar(posición, velocidad)` (para pruebas). El panel de la partida ya no usa "0,3" fijo | ✅ |
| 15 | `prueba_rebote.tscn` con script `prueba_rebote.gd`: tecla 1 botes, 2 rodar, 3 disparo a un muro delgado de 0,1 m (`MuroDelgado`). Muestra los ciclos de física actuales | ✅ |
| 16 | Ciclos de física: **120 por segundo** (Ajustes del proyecto → Physics → Common → Physics Ticks per Second). Cuesta poco (pocos cuerpos) y mide el timing con el doble de detalle | ✅ |

**Resultados (prueba automática, pelota de 0,22 m sobre cemento):**
| Prueba | 60 ciclos | 120 ciclos |
|---|---|---|
| Soltar desde 2 m: botes | 1,29 · 0,88 · 0,60 · 0,43 · 0,30 m | 1,34 · 0,90 · 0,62 · 0,43 · 0,31 m |
| Cada bote respecto al anterior | 65–71 % | 67–71 % |
| Rodar a 5 m/s | 6,22 m, se para en 3,7 s | 6,23 m, se para en 3,7 s |
| Disparo a muro de 0,1 m (30, 40, 60 y 80 m/s) | no lo atraviesa | no lo atraviesa |
| Levantar (escena principal) | sube 1,49 m | — |
| Dominar seguido (acomodándose bajo la pelota) | 12 toques sin tocar el piso | — |
| Remate al centro | gol | — |

Conclusión: la física casi no cambia (diferencias de 2–5 cm en los botes). La diferencia importante es el **timing**:
un ciclo dura 16,7 ms a 60 y 8,3 ms a 120. La ventana "perfecto" (± 0,05 s) son ~6 ciclos a 60 y ~12 a 120,
así que 120 mide el timing con el doble de detalle.

---

## B. VERSIÓN FINAL (después del testeo, siguiendo la arquitectura)
| Tema | Nota |
|---|---|
| Reordenar según la arquitectura | Escenas propias para pelota, jugador, arco y arquero; cancha aparte; números en archivos de datos. |
| Reglas del 25 | Doble toque, reinicios de cadena, fuera y directo al arquero como módulos que escuchan los eventos de la pelota. |
| Rotación del arquero | Quién va al arco cuando hay falta o la pelota sale por el muro del arco. |
| Arquero: zona de desvío | A los costados: desvía la pelota hacia afuera. |
| Superficies tierra y calle | Después del cemento. Tierra: rebota poco, frena más, bote algo irregular. |

## 🗄️ En el tintero (sin fecha, prioridad baja)
| Tema | Nota |
|---|---|
| Animación al salir la pelota | Cuando sale por los lados o por arriba: se ve al que la pateó yendo a "buscarla" antes de reiniciar. |
| Techo invisible | Decidir si hace falta. |
| Choque accidental entre jugadores | Solo si hace falta. Sin botón de empujar. |
| Efecto comba (Magnus) | Curva de la pelota con giro. Posible "adorno". |
| Resistencia del aire realista | Frenado según la velocidad al cuadrado. Por ahora basta con el frenado lineal. |
| Plugins | Phantom Camera (cámaras) y Debug Draw 3D (ver vectores de pateo), cuando toque. |
