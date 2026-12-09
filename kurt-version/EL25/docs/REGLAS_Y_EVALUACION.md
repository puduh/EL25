# EL 25 — Reglas oficiales y evaluación del miércoles

> **Para:** Pudú, Daniel y Kurt (y sus Claude).
> **Qué es:** un borrador para **decidir juntos**. La parte 1 ordena las reglas del 25: dónde estamos de acuerdo,
> dónde chocan nuestras versiones y qué falta definir. La parte 2 propone **cómo comparar los juegos el miércoles**
> para que la decisión sea justa y no "el que se ve más bonito gana".
> Nada aquí está decidido: cada ✍️ es una decisión del equipo.

---

## Parte 1 — Las reglas del 25

### 1.1 En lo que ya estamos de acuerdo ✅

- Es **fútbol callejero chileno**: el 25.
- **La chilena es el golpe máximo.**
- Existe la **falta por doble toque** (aunque la definimos distinto: ver 1.2).
- Hay **un arquero** y se juega **hacia un solo arco**.
- **3D, en Godot 4.7.2.**

### 1.2 Dónde chocan las versiones ⚖️

| Tema | Versión de Kurt (prototipo actual) | Versión del documento del equipo | ✍️ Decidir |
|---|---|---|---|
| **¿Qué es "un toque"?** | Cada contacto es un toque. **Nadie toca dos veces seguidas** (juego a un toque). | Un toque es la **cadena de contactos de un mismo jugador mientras la pelota no toca el piso**. Tocar → piso → volver a tocar = falta. | ¿Se puede dominar en el aire (jueguitos) antes de pasar o tirar? |
| **Golpes** | Pase, tiro, centro y taco. Cabeza, volea, chilena y caño como variantes. | 3 golpes: **G1 levantar/dominar**, **G2 pase**, **G3 tiro**. Cabeza, adornos y chilena como variantes. | ¿Existe un golpe "levantar/dominar"? ¿Centro y taco son golpes propios o variantes? |
| **Puntaje** | Gol 5. Desde 20, gol vale 1. Cabeza, volea o caño al arquero = 10 (bajo 15). Chilena = 25 y se gana al tiro. Se llega a 25 sin necesidad de exactitud. | No lo define todavía (la chilena es el máximo). | ¿Usamos esta tabla? ¿Con cambios? |
| **Quién va al arco** | El que la tira afuera, el que hace doble toque, o el que tira y el arquero la atrapa sin bote. | Solo menciona la falta por doble toque. | ¿Esta lista completa? |
| **Quemar** | Desde 15 o 20 puntos (configurable): el arquero lanza con la mano; al que le pega antes del bote, va al arco. | No aparece. | ¿Entra al juego? ¿Al MVP o después? |
| **Cómo se pierde** | Pierde el que está al arco cuando el equipo llega a 25. | No aparece. | ¿Así? ¿Hay castigo (penales al perdedor)? |
| **Jugadores** | 5 de campo + 1 arquero, con IA amistosa. | **MVP:** 1 jugador + 1 bloque (blanco de pase) + 1 arquero, sin IA. | ¿El MVP es 1 jugador? ¿Cuándo entran los demás? |

### 1.3 Lo que nadie ha definido todavía ❓

- **Castigo al perdedor**: ¿penales? ¿De qué forma?
- **¿Desde cuántos puntos se puede quemar?** ¿15 o 20? ¿Lo elige cada partida?
- **Rebotes en la pared o la reja**: ¿la pelota sigue en juego? ¿Cuenta como piso para el doble toque?
- **Caño al arquero**: ¿cómo detecta el juego que fue caño?
- **Pelota detenida o "muerta"** (nadie la toca por mucho rato): ¿qué pasa?

### 1.4 Sugerencia (para conversar, no para imponer) 💡

**Separar las reglas en capas**, para que el MVP sea chico y no perdamos lo que ya funciona:

| Capa | Qué incluye | Cuándo |
|---|---|---|
| **Núcleo (MVP)** | Toque, doble toque, pase, tiro, gol, arquero, ir al arco. | Ahora |
| **Puntaje del 25** | Tabla de puntos, golpes especiales, chilena gana, pierde el que queda al arco. | Después del MVP |
| **Extras** | Quemar, castigo con penales, IA, más jugadores. | Más adelante |

**Sobre "qué es un toque"** (el choque más importante): la definición del documento, la cadena en el aire, **incluye** a la de Kurt. Si alguien toca una sola vez y la pasa, es un toque igual. Lo nuevo es que permite dominar en el aire. **Se pueden juntar sin problema**: usar la cadena en el aire, y que dominar sea opcional. Así el juego permite jueguitos y también juego rápido a un toque.

> Técnica: en la versión de Kurt las reglas están separadas del resto del juego (`RuleEngine` + `RuleSet`, con 30 pruebas automáticas). Cambiar o sumar una regla no obliga a rehacer el jugador ni la pelota, y esa pieza se puede reutilizar sea cual sea la versión base.

---

## Parte 2 — Cómo comparamos los juegos el miércoles

### 2.1 La pregunta que queremos responder

> **No es "¿cuál juego es mejor?"**, porque son de tamaños distintos.
> Es: **"¿sobre cuál base seguimos, y qué rescatamos de las otras?"**
> El resultado puede ser una versión ganadora o una mezcla ("la base de A con el control de B").

### 2.2 Reglas de la prueba (para que sea justa)

1. **Mismo computador** para los tres juegos y la misma versión de Godot (4.7.2).
2. **Cada uno presenta su versión en 3 minutos**: qué hace y qué no hace todavía.
3. **Todos juegan todas las versiones, 5 minutos cada una.** El autor no juega la suya: mira y anota.
4. **Cada uno pone notas solo, sin conversar**, y después se comparan.
5. **Primero el control, después los gráficos.** Para evaluar cómo se juega, la versión más bonita no tiene ventaja.

### 2.3 Qué evaluamos (nota de 1 a 5)

| # | Criterio | Pregunta clave | Peso |
|---|---|---|---|
| 1 | **Sensación de control** | ¿El jugador hace lo que quiero? ¿Patear se siente bien? | ×3 |
| 2 | **Se siente como el 25** | ¿Juega como el 25 de la calle? | ×3 |
| 3 | **Claridad** | ¿Entiendo qué pasó (gol, falta, quién va al arco) sin que me expliquen? | ×2 |
| 4 | **Cámara** | ¿Veo la pelota y la jugada siempre? ¿Me cuesta calcular la distancia? | ×2 |
| 5 | **Diversión en 5 minutos** | ¿Quiero seguir jugando? | ×2 |
| 6 | **Base para crecer** | ¿El proyecto está ordenado según las reglas del equipo? ¿Es fácil sumarle cosas sin romperlo? | ×2 |
| 7 | **Rendimiento** | ¿Va fluido (60 FPS o más) en el PC de prueba? | ×1 |
| 8 | **Gráficos y animaciones** | ¿Se ve bien? ¿Los movimientos se ven naturales? | ×1 |

**Puntaje = suma de (nota × peso).** Máximo: 80.

> Los gráficos tienen el peso más bajo **a propósito**: se pueden mejorar o traspasar después. El control y la
> sensación del 25 son lo difícil de lograr y lo que hace bueno al juego.

### 2.4 Hoja de notas (copiar una por persona)

| Criterio (peso) | Pudú | Kurt | Daniel | Lo mejor que tiene (para rescatar) |
|---|---|---|---|---|
| 1. Control (×3) | | | | |
| 2. Se siente como el 25 (×3) | | | | |
| 3. Claridad (×2) | | | | |
| 4. Cámara (×2) | | | | |
| 5. Diversión (×2) | | | | |
| 6. Base para crecer (×2) | | | | |
| 7. Rendimiento (×1) | | | | |
| 8. Gráficos y animaciones (×1) | | | | |
| **Total (máx. 80)** | | | | |

### 2.5 Después de las notas

1. Se suman las notas de los tres.
2. **Cada uno nombra 1 cosa para rescatar** de cada versión que no sea la suya.
3. Se decide la base. Si quedan a menos de 5 puntos, se conversa y se puede mezclar.
4. **Se anota la decisión en el GDD**, junto con las reglas que hayamos cerrado en la Parte 1.

---

## Checklist para el miércoles ✍️

- [ ] Definición de **"un toque"**: cadena en el aire / a un toque / mezcla.
- [ ] **Golpes** del juego (¿existe G1 levantar/dominar?).
- [ ] **Tabla de puntaje** (¿la de Kurt? ¿con cambios?).
- [ ] **Quién va al arco** (lista completa).
- [ ] ¿**Quemar** y **castigo con penales** entran? ¿Cuándo?
- [ ] **Capas** de reglas: qué va al MVP y qué después.
- [ ] Criterios y pesos de la evaluación (¿de acuerdo con la tabla 2.3?).
- [ ] **Versión base elegida** y qué se rescata de las otras.

*Borrador preparado por Kurt con ayuda de su Claude. Todo se puede cambiar: la idea es llegar el miércoles con las preguntas claras.* ⚽
