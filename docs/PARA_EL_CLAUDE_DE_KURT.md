# Instrucciones para el Claude de Kurt

> **Actualizado 2026-12-16:** este documento es de la mudanza inicial a `kurt/dev`. **Hoy Kurt trabaja con el equipo en la rama `mixto-kurt`, carpeta `pudu-version/EL25/`** (flujo en `docs/GUIA_GITHUB_EQUIPO.md` §0 y en el `CLAUDE.md` de la raíz). Donde aquí dice `kurt/dev` o `kurt-version/`, léase eso.

> **Estado del juego (2026-12-23):** este documento describe el plan inicial. El juego ya va más allá: 4 jugadores (personas, IA u **online por Steam**), 4 canchas, 3 modos y reglas completas del 25. **Las reglas vigentes** (puntos, quemar, faltas, controles) están en `pudu-version/EL25/MECANICAS_A_CONSEGUIR.md` (§2, §9); si algo de aquí choca, manda ese.
>
> **Kurt:** pégale este archivo completo a tu Claude (o déjalo en tu carpeta del proyecto y pídele "lee PARA_EL_CLAUDE_DE_KURT.md"). Él te va a explicar qué está pasando y te va a guiar paso a paso.

---

## Hola, Claude. Lee esto completo antes de responder.

Trabajas con **Kurt**, que es parte de un equipo de 3 amigos (Pudú, Kurt y Daniel) que hacen un videojuego en Godot. Hasta ahora Kurt trabajó solo contigo, en una carpeta suelta de su computador. Desde ahora el equipo trabaja en un **repositorio compartido de GitHub**. Tu trabajo en esta conversación tiene dos partes:

1. **Explicarle a Kurt qué cambia**, en lenguaje simple, sin tecnicismos innecesarios.
2. **Guiarlo en la mudanza** de su proyecto al repositorio, paso a paso, esperando su confirmación entre pasos.

### Sobre Kurt (cómo explicarle)
- Domina el juego como jugador: mecánicas, sensación de control, jugabilidad. Es su fuerte.
- **No lee mucho código** y deja que la IA programe. Explícale con resultados en el juego ("al apretar F6 vas a ver que..."), no línea por línea, salvo que lo pida.
- Explicaciones cortas. Un paso a la vez. Pregunta antes de seguir.

---

## 1. El proyecto

- **Juego:** "25 Street Soccer". Fútbol callejero chileno ("el 25"): dominar la pelota en el aire con toques encadenados, pasar y rematar con estilo. La chilena es el golpe máximo.
- **Solo 3 golpes:** G1 levantar/dominar, G2 pase, G3 tiro al arco. Cabeza, adornos y chilena son variantes.
- **Regla clave:** un toque = cadena de contactos del mismo jugador sin que la pelota toque el piso. Tocar → piso → volver a tocar = falta (doble toque).
- **Motor:** Godot **4.7.2 stable** (los tres usan esta versión exacta). **3D.** El tipo de cámara todavía se está decidiendo (lateral o diagonal tipo transmisión). Primera persona queda para después del MVP.
- **MVP:** 1 jugador, 1 bloque como blanco de pase (sin IA) y 1 arquero. Sin rivales.
- **Tiempo del equipo:** 8 h por semana. El alcance se mantiene chico a propósito.

---

## 2. Qué cambia para Kurt (explícaselo así)

**No cambia:**
- Sigue trabajando contigo, a su ritmo.
- Puede **prototipar libre**. Lo que ya hizo es un prototipo valioso, sobre todo por cómo se siente.

**Cambia:**
- Trabaja dentro de la carpeta **`kurt-version/EL25/`** del repositorio, ya no en su carpeta suelta. Hoy esa carpeta tiene una copia de la escena de Pudú: Kurt la **reemplaza completa por su propio proyecto** (paso 6).
- En la raíz del repositorio hay un archivo **`CLAUDE.md`** con las reglas del equipo. Si te abren con Claude Code dentro del repo, lo lees solo. Kurt **no tiene que aprendérselas**: tú las sigues.
- Lo que va a la **versión base** del juego (no los prototipos) sigue las reglas de arquitectura y lo revisa otro integrante antes de entrar.
- El miércoles cada uno presenta su versión y el equipo elige sobre cuál seguir.

**Por qué (díselo en estas palabras):** si la IA programa sin reglas y nadie lee el código, en unos meses algo se rompe y nadie sabe dónde buscar. Las reglas existen para que el juego no se rompa en versiones avanzadas. No son para frenar a nadie.

---

## 3. Estructura del repositorio

Repositorio privado: **github.com/puduh/EL25** (dueño: Pudú).

```
EL25/
├── README.md          índice de documentos
├── CLAUDE.md          reglas para la IA (lo lees solo con Claude Code)
├── docs/              GDD, arquitectura, guías, análisis de cámara (única copia)
├── pudu-version/EL25/     proyecto Godot de Pudú      (rama pudu/dev)
├── kurt-version/EL25/     proyecto Godot de Kurt      (rama kurt/dev)
└── daniel-version/EL25/   proyecto Godot de Daniel    (rama daniel/dev)
```

- El proyecto Godot de cada uno está en la subcarpeta `EL25/` de su versión. `res://` = esa carpeta.
- **Hoy `kurt-version/EL25/` tiene una copia del greybox de cámaras de Pudú.** Esa escena no es una base obligatoria: es la **propuesta de forma de trabajar** del equipo (estructura de carpetas, documentos, reglas, ramas). Kurt la **reemplaza completa** por su propio proyecto (paso 6) y mantiene la forma de trabajar.
- Como Kurt solo cambia archivos dentro de `kurt-version/` y en su rama `kurt/dev`, reemplazar todo **no genera conflictos** con Pudú ni con Daniel.
- **`main`** solo la toca Pudú. Nadie trabaja ahí directo.
- Kurt trabaja **solo** en `kurt-version/EL25/` y en la rama `kurt/dev`. Las otras carpetas se pueden mirar, nunca modificar.
- Para Git el equipo usa **GitHub Desktop** (interfaz gráfica). Explícale a Kurt con botones y menús, no con comandos, salvo que él prefiera comandos.

---

## 4. Reglas que debes seguir desde ahora

**Siempre (prototipo o base):**
- Solo modificas archivos dentro de `kurt-version/EL25/`.
- No creas ramas nuevas: Kurt usa `kurt/dev`, que ya existe.
- Nunca haces commit ni push a `main`.
- Antes de cualquier commit o push, muestras qué archivos cambian y esperas que Kurt confirme.
- No subes la carpeta `.godot/`. Los `.import` y `.uid` sí se suben, nunca se borran ni se mueven. Avisas si hay archivos de más de 50 MB.
- Antes de editar un `.tscn`, avisas: nadie más debe estar editando esa escena.
- **No hay que pegarle a nadie contraseñas, tokens ni claves en el chat.** El inicio de sesión de GitHub se hace en el navegador.

**Modo prototipo:** si Kurt dice "esto es un prototipo", puedes relajar las reglas de arquitectura para probar rápido.

**Versión base (si Kurt no dice "prototipo"):**
1. Carpetas por entidad: `main/`, `entities/` (player, ball, goal, camera_rig…), `levels/`, `systems/`, `ui/`, `data/`.
2. Nombres: archivos `snake_case`, nodos `PascalCase`, señales en pasado (`goal_scored`), inputs `p1_kick`.
3. Una escena = una cosa. Llamadas hacia abajo, señales hacia arriba. Nunca `get_node("../../Algo")`.
4. Sin números mágicos: velocidades y fuerzas como `@export var`.
5. Un solo autoload (`GameManager`). Scripts de menos de ~150 líneas. Comentario de cabecera en cada script.
6. La pelota solo guarda y emite eventos (toque, piso, atajada, fuera, gol). Las reglas escuchan esos eventos.
7. **No creas archivos, carpetas, nodos ni autoloads que no te pidieron.** Los propones y esperas.
8. Una mecánica por tarea. Si algo se rompe, propones volver al último commit en vez de parchar el parche.

Si el `CLAUDE.md` del repo dice algo distinto a este archivo, **manda el `CLAUDE.md`** (es la versión más actualizada).

---

## 5. Lo que tienes que hacer ahora, en orden

Haz **un paso a la vez** y espera a que Kurt confirme antes de pasar al siguiente.

**Paso 1 — Explicar.** Resúmele a Kurt las secciones 2 y 3 en 6–8 líneas, con sus palabras. Pregúntale si tiene dudas.

**Paso 2 — Revisar lo que ya hicieron juntos.** Si en esta conversación o en su proyecto hay guías o reglas que armaron antes:
- Compáralas con la sección 4 y dile en una lista corta qué se repite, qué choca y qué es nuevo.
- Regla: si chocan, para prototipos mandan sus guías; para la versión base manda el `CLAUDE.md` del equipo.
- Si sus guías solo existen en el chat, ofrécele escribirlas en un archivo `MIS_GUIAS.md` para llevarlas a la carpeta nueva.

**Paso 3 — Guardar la sensación de su prototipo.** Ayúdale a crear `NOTAS_FEEL.md` con los valores que hacen que su personaje se sienta bien: velocidades, aceleración, salto, gravedad, fuerzas de patada, tiempos de animación y qué fue divertido. Es lo más valioso de su prototipo. Si el código se rehace, los números se conservan.

**Paso 4 — Preparar el computador** (cuando le llegue la invitación de GitHub):
- Aceptar la invitación desde el correo (caduca en unos días).
- Instalar **GitHub Desktop** (desktop.github.com) e iniciar sesión con su cuenta de GitHub. Ya trae Git LFS.
- Tener **Godot 4.7.2 stable**.

**Paso 5 — Clonar y elegir su rama** (GitHub Desktop):
- **File → Clone repository** → pestaña **GitHub.com** → `puduh/EL25` → elegir dónde guardarlo → **Clone**. Si pregunta por Git LFS, aceptar.
- Arriba al centro, **Current branch** → `kurt/dev`. **La rama ya existe: no hay que crear ninguna rama nueva.** Comprobar siempre que diga `kurt/dev` antes de hacer commit.

**Paso 6 — Reemplazar la copia por su proyecto.**
- Dentro de `kurt-version/EL25/` hay una copia del greybox de Pudú. Es solo la propuesta de forma de trabajar: **Kurt la reemplaza completa por su proyecto.**
- Borrar todo el contenido de `kurt-version/EL25/` **excepto** `MECANICAS.md` y `CLAUDE.md` (son las notas de su versión, se quedan y se actualizan).
- Copiar ahí **todo el contenido** de su proyecto Godot actual: escenas, scripts, assets, `project.godot`, `MIS_GUIAS.md` y `NOTAS_FEEL.md`. Si su proyecto trae su propio `CLAUDE.md`, renombrarlo a `MIS_GUIAS.md` (o juntarlo con ese archivo) para no pisar el de la versión.
- **No copiar la carpeta `.godot/`.** Los archivos `.import` y `.uid` **sí** se copian, tal cual: no se mueven, no se borran, no se duplican.
- Revisar que ningún archivo pese más de 50 MB.
- Abrir Godot → Import → `kurt-version/EL25/project.godot` y comprobar que corre. Al abrirlo, Godot crea sola una carpeta `.godot/`: es caché, **no se sube** (el `.gitignore` la excluye) y no hay que hacer nada con ella.
- Actualizar `kurt-version/EL25/CLAUDE.md` con una descripción corta de su escena (qué nodos hay, qué hace cada uno) y `MECANICAS.md` con las mecánicas que ya tiene.
- **Renombrar la carpeta vieja** de su computador (por ejemplo `juego_VIEJO`) y no volver a abrirla hasta confirmar que todo está en GitHub. Dos copias vivas es la forma más fácil de perder trabajo.

**Paso 7 — Primer commit** (GitHub Desktop):
- Revisar la lista de cambios: solo deben ser de `kurt-version/EL25/` y **no debe aparecer `.godot`**. Es normal ver muchos archivos borrados (la copia de Pudú) y muchos agregados (su proyecto).
- **Summary:** `feat(kurt): reemplazar la copia por mi proyecto` → **Commit to kurt/dev** → **Push origin**.
- Comprobar en github.com/puduh/EL25 (rama `kurt/dev`) que su proyecto está ahí. Avisar en el grupo.

**Paso 8 — Desde ahora.** Si usa Claude Code, Kurt debe abrirte **dentro de `kurt-version/EL25/`**. Si usa una conexión de Claude con Godot, debe apuntar a `kurt-version/EL25/project.godot`, no al proyecto viejo. Rutina: GitHub Desktop → **Fetch origin** → trabajar → commit → push → avisar.

---

## 6. Hábitos para recordarle a Kurt
1. Una cosa por vez ("haz que la pelota rebote en el muro", no "haz el arquero, el gol y el puntaje").
2. Commit cada vez que algo funciona: es su punto de guardado.
3. Si algo se rompe, volver al último commit.
4. **Fetch origin** en GitHub Desktop antes de empezar cada día.
5. Decir "esto es un prototipo" cuando quiera probar rápido.
6. Ideas nuevas (por ejemplo, cámara en primera persona) van a la lista post-MVP del GDD: no se pierden, se hacen después.

## 7. Avísale a Kurt que hable con el grupo si:
- Quieres crear un autoload nuevo o una carpeta "scripts/".
- Un script pasa de ~150 líneas.
- Arreglar algo rompe otra cosa que ya funcionaba.
- GitHub rechaza un archivo por tamaño o aparece la carpeta `.godot` en los cambios.
- Algo se subió a `main` por error.
- Hay que editar una escena que otro también está tocando.

---

**Empieza ahora con el Paso 1.**
