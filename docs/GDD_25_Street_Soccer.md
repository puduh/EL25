# GDD — 25 Street Soccer (v0.8)

> **Estado del juego (2026-12-23):** este documento describe el plan inicial. El juego ya va más allá: 4 jugadores (personas, IA u **online por Steam**), 4 canchas, 3 modos y reglas completas del 25. **Las reglas vigentes** (puntos, quemar, faltas, controles) están en `pudu-version/EL25/MECANICAS_A_CONSEGUIR.md` (§2, §9); si algo de aquí choca, manda ese.
>
> Estado: BORRADOR de planificación. ⏳ = pendiente del equipo. 💡 = propuesta, no decisión.
> Documento hermano: `ARQUITECTURA_Y_REGLAS_IA.md` (cómo se programa y organiza). Índice: `README.md`.
> Versión oficial: este archivo en el repo `puduh/EL25` (`docs/`). Copia de lectura en Notion (página EL25).

## Nota de proceso
- Trabajamos por un **carril lento y controlado**: planificar, bocetar y probar antes de fijar decisiones.
- El prototipo de Kurt es una **pista paralela independiente**. No condiciona este GDD. Se comparan ambos caminos y, si el de Kurt gana, se adopta llevando lo avanzado aquí (GDD, reglas, arquitectura, registro de mecánicas).

## 0. Ficha rápida
| Campo | Valor |
|---|---|
| Título provisional | 25 Street Soccer |
| Género | Deportes arcade / party game |
| Foco | 💡 Partidos cortos, sin modo historia ni progresión |
| Motor | Godot **4.7.2 stable** (los tres usan esta versión exacta) |
| Perspectiva | **3D** ✅. Tipo de cámara ⏳ (sección 11 y `ANALISIS_CAMARA.md`) |
| Elementos del MVP | 1 jugador + 1 **bloque** (hace de jugador 2, solo para testear, sin IA) + 1 arquero |
| Rivales de campo | 💡 Ninguno en el MVP |
| Plataforma | PC (itch.io) |
| Presupuesto | 8 h/semana equipo |

## 1. Concepto (pitch)
Fútbol callejero chileno "el 25": combinas pases, dominas la pelota con toques encadenados y rematas con estilo (cabeza, adornos y la chilena como golpe máximo). Los errores se penalizan.

## 2. Prioridad de diseño
**Mecánica base primero, reglamento después.** Todo lo que sigue (puntos, rondas, castigo de pelotazos) se monta sobre la mecánica una vez que esta sea divertida.

## 3. Mecánicas base: los 3 golpes
| Golpe | Qué es | Notas |
|---|---|---|
| **G1 — Levantar y dominar** | Recibir la pelota (por el piso o por el aire), levantarla con el primer toque y mantenerla en el aire con toques encadenados. | Es la base del juego. Se prueba primero. |
| **G2 — Pase** | Enviar la pelota a otro jugador. | MVP: el "otro jugador" es un **bloque** al que se apunta, sin IA. Solo sirve para testear al jugador. "Pase asistido" ⏳ se decide después (jugabilidad). |
| **G3 — Tiro al arco** | Remate hacia el arco defendido por el arquero. | **Solo existen estos tres golpes.** |

**Variantes que se montan sobre los golpes (no son golpes nuevos):**
| Variante | Sobre qué golpe | Nota |
|---|---|---|
| **Adornos** (taquito, etc.) | G2 y G3 | 💡 MVP: 1–2 adornos como capa (animación + multiplicador), sin cambiar la física base. |
| **Gol de cabeza** | G3 con la cabeza | Depende de que la altura de la pelota se lea bien. |
| **Chilena (ultimate)** | G3 | El verdadero impacto del juego. 💡 Acción contextual: solo se habilita con la pelota en zona y altura concretas, con ventana de tiempo. Se construye al final. |

### Arquero
- Es una **zona de atajada** (nombre neutral; en Godot será un `Area3D`).
- Ataja **con las manos**. Si toma la pelota con las manos, es "directo al arquero" y penaliza al tirador.

## 4. Reglas y penalizaciones

### 4.1 Qué es un "toque" (propuesto por Pudú)
- Se puede recibir la pelota **como sea** (por el piso, por el aire, de pecho, etc.). Lo que haya pasado antes del primer contacto del jugador no cuenta.
- Un **toque** es una **cadena de contactos del mismo jugador sin que la pelota toque el piso entre ellos**. Todos los contactos de esa cadena cuentan como **un solo toque**.
- **Doble toque (falta):** el mismo jugador toca la pelota, la pelota toca el piso, y el mismo jugador la vuelve a tocar.

### 4.2 Cuándo se reinicia la cuenta (propuesto por Pudú)
Cuando ocurre alguno de estos hechos, la próxima recepción del jugador es una **cadena nueva**:
| Disparador | Juego final | Fase de testeo (MVP) |
|---|---|---|
| La pelota golpea a otro jugador | ✅ | El **bloque** hace de jugador 2 |
| Otro jugador toca la pelota | ✅ | El **bloque** hace de jugador 2 |
| El arquero la lanza | ✅ | ⏳ ¿El arquero del MVP la lanza o solo ataja? |
| La pelota pega en la **pared del arco** | — | ✅ Solo para testeo |

### 4.3 Casos de prueba de la regla
| # | Situación | Resultado |
|---|---|---|
| 1 | Llega por el piso → la levantas → controlas con el pecho → volea sin que toque el piso | 1 toque, válido |
| 2 | Llega por el aire → pecho → pateas sin que toque el piso | 1 toque, válido |
| 3 | Llega por el piso → la frenas en el piso → pateas | 2 toques, **falta** |
| 4 | Pecho → cae al piso → bota → pateas | 2 toques, **falta** |
| 5 | Llega por el aire, bota antes de tu primer contacto, la tocas | válido (el bote previo no cuenta) |
| 6 | Pateas, la pelota pega en la pared del arco o en el bloque y vuelve a ti, la tocas | válido (cadena nueva, testeo) |
| 7 | Pateas, la pelota toca el piso, nadie más la toca y tú la tocas de nuevo | **falta** (doble toque) |

### 4.4 Penalizaciones
| Falta | Definición | Estado |
|---|---|---|
| **Doble toque** | Ver 4.1. | ✅ Definido |
| **Directo al arquero** | El arquero toma la pelota con las manos. | ✅ Definido |
| **Fuera** | La pelota sale de la cancha. | ⏳ ¿A quién y qué pierde? |

## 5. Pieza arquitectónica clave: Registro de eventos de la pelota
Todas las reglas (doble toque, fuera, directo al arquero, tipo de gol, puntos) se derivan de **un solo registro** que la pelota mantiene:

`Evento { tipo (toque / piso / atajada / fuera / gol / reinicio de cadena), quién, parte (pie/cabeza/pecho/chilena), en el aire (sí/no), golpe (G1/G2/G3), adorno, momento }`

Para el doble toque, la pelota solo necesita recordar dos cosas: **quién fue el último en tocarla** y **si desde entonces tocó el piso**. Si el mismo jugador la toca y hubo piso en medio, avisa "doble toque".

- Los disparadores de reinicio (bloque, otro jugador, arquero, pared del arco) **no cambian la lógica de la pelota**: cada uno solo emite el evento "reinicio de cadena". Así, pasar de la fase de testeo al juego final es cambiar quién emite ese evento, no reescribir la regla.
- La pelota **solo guarda y emite** eventos. Las reglas son módulos separados que los escuchan.
- Así se puede cambiar el reglamento sin reescribir la física, y se evita que cada regla meta código dentro de la pelota (la receta clásica del espagueti).

## 6. Core loop (30 s)
💡 Recibir (por el piso o el aire) → G1 levantar y dominar → G2 pasar al bloque y recibir, o G3 rematar al arco (con adorno opcional) → gol (pie/cabeza/chilena) **o** falta → reinicio.

## 7. Experiencia esencial
💡 "El orgullo de encadenar toques en el aire hasta soltar la chilena perfecta, con el miedo de que si la dejas caer y la tocas otra vez, es falta." ⏳ validar.

## 8. Referentes
| Juego | Qué tomamos | Qué NO |
|---|---|---|
| Head Soccer / Sports Heads | Goles aéreos legibles | Modo carrera |
| Super Mario Strikers | Golpe especial con espectáculo | Equipos grandes |
| Lethal League | Pelota física con tensión | Combate |
| FIFA Street | Actitud callejera, lucirse | Licencias, 3D completo |
| ⏳ Juegos de malabares con pelota (a definir por el equipo) | Mantener la pelota en el aire | — |

## 9. Pilares (💡 validar)
1. **Lucirse paga** — lo difícil vale más.
2. **Pichanga entre amigos** — partidas cortas y risas.
3. **Sabor de barrio chileno** — reglas y ambiente reconocibles.

## 10. Alcance (💡 sugerencias de Pudú, validar con el equipo)

**Sí queremos (después del MVP):**
- Varios **tipos de cancha** (distintos escenarios de barrio).
- **Elegir o cambiar de jugador** (personajes distintos).

**No por ahora:**
- Modo historia, modo carrera o progresión: el juego se centra en **partidos**.
- 11 vs 11 o mundo abierto.
- Otros golpes fuera de G1, G2 y G3.
- Compañeros con IA en el MVP (el pase va a un bloque).
- Rivales de campo en el MVP.
- Licencias reales (clubes, jugadores, marcas).

**Pendiente de revisar:**
- ⏳ Multijugador online.

> El MVP sigue siendo 1 cancha y 1 personaje. Canchas y personajes se suman cuando la mecánica base sea divertida.

## 11. Decisión de cámara (se decide con pruebas, no por gusto)
**✅ Dimensión decidida: 3D** (2026-12-04). Las pruebas ahora comparan **cámaras dentro de 3D**. Detalle técnico y valores en `ANALISIS_CAMARA.md`. El greybox actual de Pudú (`pudu-version/EL25/Testing3d.tscn`) ya tiene tres cámaras para comparar.

**Candidatas:**
- **B. Lateral** (cámara de costado, movimiento restringido a un plano).
- **C. Alta o diagonal** (estilo transmisión).
- Primera persona y tercera persona pegada al jugador: descartadas para jugar (no se ven los pies ni la pelota al dominar). 💡 Pueden quedar en la lista post-MVP como cámaras de repetición o de celebración.

**Greybox mínimo comparable:** misma cancha de cajas, jugador cápsula, pelota esfera y un bloque como target, sin arte, probado con cada cámara. Tiempo máximo: 2 h por candidata.

**Preguntas de la prueba (puntuar 1–5, cada integrante por separado):**
1. ¿Se lee la altura de la pelota (cabeza, chilena)?
2. ¿Puedes apuntar un pase al bloque con precisión?
3. ¿Se ve espectacular una chilena?
4. ¿Cuánto código y nodos extra requiere (esfuerzo de programación)?
5. 💡 ¿Permite jugadas en ángulo y usar el ancho de la cancha? (filtro: si es "no", queda fuera)

**Regla de decisión:** gana la que tenga mejor promedio en 1–3 sin ser peor que 3 en la pregunta 4. Se registra en la sección 15.

**Ojo:** en 3D, la altura de la pelota solo se lee bien con ayudas visuales (sol casi vertical con sombra, cuadrícula en el piso, esconder muros cercanos a la cámara). Ver `ANALISIS_CAMARA.md` sección 3.

## 12. Plan de greybox (ordenado por riesgo y valor)
Una mecánica por vez: un prompt, un commit. La pelota necesita **física completa** (rueda y rebota), porque los toques desde el piso son parte de la regla.
1. Cancha de cajas con pared del arco, jugador y pelota con rodadura y rebote (según la cámara elegida).
2. Registro de eventos (sección 5), aún sin reglas.
3. **G1 levantar**: primer toque desde el piso y desde el aire. Si no se siente bien, no se avanza.
4. **G1 dominar** (toques encadenados) y la regla de **doble toque** con sus reinicios (pared del arco y bloque), que va pegada a este golpe.
5. **G2 pase** al bloque.
6. **G3 tiro**, arquero (zona de atajada) y gol.
7. Gol de cabeza.
8. Fuera y directo al arquero como módulos que escuchan el registro.
9. Chilena.
10. Adornos.
11. Puntaje y reglamento del 25.

## 13. Riesgos
- **Tipo de cámara sin decidir**: se resuelve con la sección 11.
- **Lectura de la altura** de la pelota en 3D: requiere ayudas visuales desde el greybox.
- **Cambio de fase de testeo a juego final**: los reinicios cambian de emisor (pared/bloque → jugadores/arquero). Mitigado con el diseño por eventos (sección 5).
- **Chilena y adornos**: animación y detección de ventana de tiempo son las partes más caras. Quedan al final.
- **Código espagueti por IA**: mitigado con la arquitectura, `CLAUDE.md`, revisión cruzada y el registro de mecánicas.
- **Crecimiento de alcance**: canchas, personajes y cámaras extra son tentadores. Se suman solo después del MVP.

## 14. Preguntas abiertas
1. ¿El arquero del MVP lanza la pelota (y así reinicia la cadena) o solo ataja?
2. ¿Qué se pierde en cada falta? (capa de reglamento, se ve después).
3. Pase asistido: ¿sí o no? (jugabilidad, se ve después).
4. ¿Cuándo se comparan la pista de Kurt y la de Pudú: al final del proceso o en la presentación del miércoles?
5. ¿Multijugador online? (pendiente de revisar).

## 15. Registro de decisiones
"Claude" = propuesta generada con IA, sin decisión humana todavía.

| Fecha | Decisión | Propuso | Validado por el equipo |
|---|---|---|---|
| 2026-12-04 | Se elige "25 Street Soccer" | Pudú | ⏳ |
| 2026-12-04 | Mecánica y jugabilidad primero; reglamento después | Pudú | ⏳ |
| 2026-12-04 | Godot 4.7.2 stable para los tres | Equipo | ✅ |
| 2026-12-04 | Kurt trabaja en pista paralela; se comparan ambos caminos | Pudú | ⏳ |
| 2026-12-04 | Cámara y dimensión se deciden por bocetos y pruebas | Pudú + Claude | ⏳ |
| 2026-12-04 | Todas las reglas se derivan de un registro de eventos en la pelota | Claude | ⏳ |
| 2026-12-04 | "Directo al arquero" = el arquero toma la pelota con las manos | Pudú | ⏳ |
| 2026-12-04 | Hay solo 3 golpes: G1 levantar/dominar, G2 pase, G3 tiro al arco. Adornos, cabeza y chilena son variantes | Pudú | ⏳ |
| 2026-12-04 | MVP: el pase va a un bloque que hace de jugador 2, sin IA, solo para testear al jugador | Pudú | ⏳ |
| 2026-12-04 | Regla del toque: un toque = cadena de contactos del mismo jugador sin que la pelota toque el piso. Doble toque = tocar, piso, tocar de nuevo | Pudú | ⏳ |
| 2026-12-04 | La cuenta se reinicia cuando la pelota golpea a otro jugador, otro jugador la toca o el arquero la lanza. En testeo: pared del arco y bloque | Pudú | ⏳ |
| 2026-12-04 | El juego es 3D. Queda abierto el tipo de cámara | Pudú | ⏳ |
| 2026-12-04 | Repo `puduh/EL25` con una carpeta por persona (proyecto en `<versión>/EL25/`); solo Pudú toca `main`; reglas para IA en `CLAUDE.md`; Git con GitHub Desktop | Pudú | ⏳ |
| 2026-12-04 | El greybox de Pudú es la propuesta de forma de trabajar, no una escena obligatoria. Kurt reemplaza `kurt-version/EL25/` por su propio proyecto; Daniel elige si trabaja sobre la copia o la reemplaza | Pudú | ⏳ |
| 2026-12-04 | Docs: versión oficial en el repo (`docs/`), copia de lectura y avances en Notion | Pudú | ⏳ |
| 2026-12-04 | Alcance: foco en partidos; canchas y personajes deseados post-MVP; online pendiente | Pudú | ⏳ |
| 2026-12-04 | Próxima sesión: dirección visual (dibujos, referencias, ideas) | Pudú | ⏳ |
