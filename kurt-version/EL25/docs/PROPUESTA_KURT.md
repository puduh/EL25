# Propuesta de Kurt: cómo me sumo al repositorio del equipo

> **Para:** Pudú y Daniel (y sus Claude, si quieren pegárselo).
> **Qué es:** mi respuesta a "Instrucciones para el Claude de Kurt". Es una **propuesta, no una imposición**: digo qué adopto, qué quiero mantener en *mi* forma de trabajar (solo dentro de `kurt-version/`) y qué ajustes sugiero al documento. Lo conversamos y decidimos juntos.

---

## Resumen en 30 segundos

1. **Me sumo al sistema del equipo:** mi carpeta, mi rama `kurt/dev`, commits revisados, nada en `main`, nada de `.godot/`.
2. **Mantengo mi método con Claude** dentro de mi carpeta: me explica simple, me cuestiona y trabaja con autonomía en cada tarea. Me pide confirmación en las decisiones importantes y siempre antes de commit y push.
3. **Propongo 8 ajustes.** El más importante: **mi versión y el documento definen reglas distintas del 25.** Hay que alinearlo **antes** del miércoles, no durante.

---

## 1. Lo que adopto tal cual ✅

| Regla del equipo | Por qué me gusta |
|---|---|
| Trabajo solo en `kurt-version/EL25/` y en la rama `kurt/dev` | Nadie le pisa el trabajo a nadie. |
| Nunca commit ni push a `main` | Una sola persona cuida la versión oficial. |
| Antes de cada commit o push, Claude muestra qué archivos cambian y espera mi "sí" | Me deja ver qué subo sin leer código. |
| No subir `.godot/`. Los `.import` y `.uid` sí se suben, sin moverlos ni borrarlos | Evita que el proyecto se rompa en otro computador. |
| Avisar antes de editar un `.tscn` | Las escenas de Godot no se mezclan bien. |
| Nada de contraseñas ni tokens en el chat | Obvio, y está bien que esté escrito. |
| **`NOTAS_FEEL.md`** | **La mejor idea del documento.** Los números que hacen que el juego se sienta bien sobreviven aunque se rehaga el código. |
| "Si algo se rompe, volver al último commit" | Mejor que parchar el parche. |
| Commits del tipo `feat(kurt): ...` y "un commit cada vez que algo funciona" | Historial claro y puntos de guardado. |
| Ideas nuevas a la lista post-MVP del GDD | No se pierden y no desordenan. |

---

## 2. Lo que quiero mantener de mi forma de trabajar 🤝

*Aplica solo a mí y a mi Claude, dentro de `kurt-version/`. No le pido a nadie que trabaje así.*

1. **Claude como compañero crítico, no solo ejecutor.** Le pedí que sea sincero, que **cuestione mis decisiones**, que opine y que debata. Si una idea mía es mala, me lo dice y me explica por qué. Esto me ha servido mucho y lo quiero conservar.
2. **Explicaciones simples ("como si tuviera 10 años").** Calza con lo que propone el documento (explicar con resultados en el juego), pero además quiero el *por qué* de las cosas, explicado fácil. Así aprendo.
3. **Autonomía dentro de una tarea.** Cuando le doy un objetivo ("pon las animaciones de Mixamo en los 6 jugadores"), trabaja solo hasta terminarlo: prueba, corrige y me muestra el resultado con capturas. **Me pregunta siempre:**
   - en decisiones de diseño o de reglas,
   - antes de commit y push,
   - antes de editar una escena que otro pueda estar tocando,
   - antes de cualquier cosa que no se pueda deshacer.
4. **Se comprueba antes de entregar.** Pruebas automáticas de reglas (hoy pasan 30), partidas automáticas sin errores y capturas reales del juego. "Funciona" significa que se probó, no que se cree.
5. **Todo queda escrito.** `docs/CAMBIOS.md` (qué cambió en cada versión), guías de cómo probar y comentarios simples en el código.
6. **Herramientas que regeneran assets.** Los personajes, la cancha y las texturas salen de scripts (`tools/`). Para cambiar un color de camiseta se edita un archivo y se vuelve a generar, no se repinta a mano.

---

## 3. Ajustes que propongo al documento 🔧

| # | Dice el documento | Propongo | Por qué |
|---|---|---|---|
| 1 | "Un paso a la vez y espera confirmación" | **Un paso a la vez en Git** (mudanza, ramas, commits). **En tareas de construcción:** autonomía con puntos de control (ver sección 2.3). | Confirmar cada micro-paso al construir hace todo unas 10 veces más lento, y el control real está en revisar el commit. |
| 2 | "No crees archivos que no te pidieron" | **Prototipo:** Claude crea lo necesario y lo **lista en su resumen**. **Base:** propone y espera, tal como dice el documento. | En prototipo, pedir permiso archivo por archivo frena. La lista final mantiene la transparencia. |
| 3 | Scripts de menos de ~150 líneas | **Guía, no ley.** Si un script la pasa, lo justifica en el comentario de cabecera, y al entrar a la base se divide. | Algunas piezas, como el jugador o el motor de reglas, son naturalmente grandes. Mejor dividirlas con criterio que por un número. |
| 4 | Un solo autoload (`GameManager`) | Conversar si se permite un segundo: **`InputManager`** (controles por jugador). | Con varios jugadores locales y control y teclado, tener la entrada separada ordena mucho. Si el equipo dice que no, lo integro a `GameManager`. |
| 5 | Comparar versiones el miércoles | **Antes del miércoles:** acordar en el GDD **cuáles son las reglas oficiales del 25** y **con qué criterio elegimos** (sensación, claridad, costo de mantener). | ⚠️ **Mi versión usa otras reglas** (nadie toca dos veces seguidas; gol 5, especiales 10, chilena 25; quemar; pierde el que queda al arco). El documento dice "cadena de toques sin que toque el piso". Si no lo alineamos, el miércoles comparamos dos juegos distintos y no dos versiones del mismo. |
| 6 | MVP: 1 jugador, 1 bloque, 1 arquero | Presentar mi versión como **prototipo de "rebanada vertical"** (cómo se vería y se sentiría el juego terminado), **no** como candidata a base tal cual. Ofrezco **piezas reutilizables** para la base. | Mi versión ya tiene 6 participantes, IA y gráficos casi finales. Es más grande que el MVP. Lo útil para el equipo son sus piezas: el motor de reglas con pruebas, el sistema de personajes, el look visual y `NOTAS_FEEL.md`. |
| 7 | "GitHub Desktop ya trae Git LFS" | Agregar un paso: **una vez por computador**, abrir Git Bash y correr `git lfs install`. | La documentación oficial de GitHub dice que para usar LFS con GitHub Desktop hay que configurarlo por línea de comandos. Si no se hace, las texturas pueden llegar "rotas". |
| 8 | (no lo menciona) | **Clonar fuera de OneDrive, Dropbox o Google Drive** (por ejemplo `C:\Juegos\EL25`). Y **cuidar la cuota de LFS:** mi versión pesa unos 250 MB en modelos y texturas. | Las carpetas sincronizadas pueden corromper el repositorio. En la cuenta gratis de GitHub, el almacenamiento y la descarga de LFS (10 GB al mes) cuentan **contra la cuenta del dueño (Pudú)**: cada vez que alguien clona mi carpeta completa se gasta parte de esa cuota. |

---

## 4. Cómo trabajaría mi Claude, en la práctica

| Situación | Qué hace |
|---|---|
| Le doy una tarea | Me explica en 2–3 líneas qué va a hacer, y si la idea tiene un problema, **me lo dice antes de empezar**. |
| Mientras trabaja | Trabaja solo; si aparece una decisión de diseño o de reglas, **para y me pregunta**. |
| Termina | Me muestra el resultado (capturas o qué probar en el juego), qué archivos tocó y qué quedó pendiente. |
| Antes del commit | Lista de archivos que cambian, todos dentro de `kurt-version/EL25/` → **espera mi "sí"** → commit a `kurt/dev` → push → me recuerda avisar en el grupo. |
| Algo se rompe | Propone volver al último commit en vez de parchar. |
| Quiere tocar algo fuera de mi carpeta, crear un autoload o editar una escena compartida | **No lo hace**: me avisa para hablarlo con el grupo. |
| Le digo "esto es un prototipo" | Relaja las reglas de arquitectura, pero nunca las de Git. |

---

## 5. Lo que necesito que decidamos juntos ✍️

- [ ] **Reglas oficiales del 25** para el GDD (¿cuáles usamos? ¿mezcla?).
- [ ] **Criterio para elegir versión** el miércoles.
- [ ] ¿Aceptamos **autonomía por tarea** (ajuste 1) para quien la quiera?
- [ ] ¿150 líneas como **guía** o como **límite**?
- [ ] ¿Se permite **`InputManager`** como segundo autoload?
- [ ] Agregar `git lfs install` y "clonar fuera de OneDrive" a la guía de instalación.
- [ ] ¿Cuánto de mi versión subimos completo y cuánto como "piezas" (por la cuota de LFS)?

---

*Escrito por Kurt con ayuda de su Claude. Cualquier punto se puede cambiar: la idea es trabajar bien juntos, no ganar una discusión.* ⚽
