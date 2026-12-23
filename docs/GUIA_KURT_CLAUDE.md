# Guía para Kurt: cómo trabajar con tu Claude en el repo

> **Actualizado 2026-12-16:** este documento es de la mudanza inicial a `kurt/dev`. **Hoy Kurt trabaja con el equipo en la rama `mixto-kurt`, carpeta `pudu-version/EL25/`** (flujo en `docs/GUIA_GITHUB_EQUIPO.md` §0 y en el `CLAUDE.md` de la raíz). Donde aquí dice `kurt/dev` o `kurt-version/`, léase eso.

> Para leer cuando te llegue la invitación de GitHub. Son consejos, no órdenes: las decisiones de la sección 2 las tomas tú.
> Lo más fácil: pásale `PARA_EL_CLAUDE_DE_KURT.md` a tu Claude y él te guía paso a paso.
> Docs relacionados: `CLAUDE.md` (reglas que tu Claude lee solo), `GUIA_GITHUB_EQUIPO.md` (GitHub Desktop paso a paso), `ARQUITECTURA_Y_REGLAS_IA.md`.

---

## 1. Lo que cambia y lo que no

**No cambia:**
- Sigues trabajando con tu Claude, a tu ritmo y a tu manera.
- Puedes prototipar libre: lo que hiciste en 4 horas es justo para lo que sirve un prototipo.

**Cambia:**
- Trabajas dentro de **`kurt-version/EL25/`** del repo `puduh/EL25`, no en tu carpeta suelta.
- Hoy esa carpeta tiene una copia de la escena de Pudú: la **reemplazas completa por tu proyecto**. Esa escena solo muestra la forma de trabajar del equipo; tu juego es el tuyo.
- **Tu rama `kurt/dev` ya existe**: solo la eliges en GitHub Desktop, no creas ninguna.
- Tu Claude lee solo el `CLAUDE.md` de la raíz. No tienes que aprenderte las reglas: las sigue él.
- Lo que va a la **versión base** del juego pasa por las reglas y por una revisión de otro integrante.
- Para Git se usa **GitHub Desktop** (botones, no comandos).

---

## 2. Decisiones que tomas tú

### 2.1 ¿Y tu prototipo de las 4 horas?
**Es tu versión.** Reemplaza completa la copia de Pudú que hay en `kurt-version/EL25/`, y sigues desarrollándolo ahí.
- Lo que adoptas del equipo es **la forma de trabajar**: tu carpeta, tu rama `kurt/dev`, los documentos de `docs/` y las reglas del `CLAUDE.md`. La escena de Pudú no hace falta.
- Reemplazar todo **no choca con nadie**: solo cambias archivos de `kurt-version/`, en tu rama. Tu rama sigue conectada a la historia del repo aunque cambies todos los archivos.
- Lo más valioso son los números: anótalos en `NOTAS_FEEL.md` (sección 4).

### 2.2 ¿Qué haces con tus guías actuales?
Las guías que armaste con tu Claude valen. Tres opciones:
- **Mantenerlas** como un `.md` dentro de `kurt-version/EL25/`. Claude las lee junto con el `CLAUDE.md` de la raíz.
- **Fusionarlas:** pídele a Claude que compare tus guías con el `CLAUDE.md` y te diga qué se repite y qué choca.
- **Reemplazarlas** por el `CLAUDE.md` común.

Recomendado: mantenerlas y pedir la comparación en la primera sesión. Regla práctica: si chocan, para prototipos mandan las tuyas; para lo que va a la base, manda el `CLAUDE.md` común.

Si tus guías solo existen en chats de Claude.ai, no se traspasan solas. Pídele a ese chat un resumen en un `.md` y guárdalo en tu carpeta.

### 2.3 ¿Con qué herramienta trabajas?
| Forma | Ventaja | Ojo |
|---|---|---|
| **Claude Code abierto dentro de `kurt-version/EL25/`** | Lee el `CLAUDE.md` solo, ve tus archivos, puede editar | Ábrelo siempre en tu carpeta, nunca en la raíz del repo |
| Conexión de Claude con Godot (MCP u otra) | Ve el editor y las escenas | Apúntala a `kurt-version/EL25/project.godot`, no al proyecto viejo |
| Chat de Claude.ai copiando y pegando código | Simple | No lee el `CLAUDE.md`: tienes que pegarle las reglas tú |

### 2.4 ¿Cuánta libertad le das a tu Claude?
- **Editar archivos dentro de tu carpeta:** libre. Si se equivoca, se vuelve atrás con Git.
- **Commit y push:** que siempre te muestre qué cambió y te pregunte antes. Ya está en el `CLAUDE.md`.
- **Crear carpetas, autoloads o escenas nuevas:** que lo proponga y tú apruebes.

### 2.5 ¿Cómo quieres que te explique?
Como no lees mucho código, pídele que explique en tu idioma de jugador, no línea por línea. Por ejemplo, agrega esto a tus guías:
> "Al terminar, explícame en 3–5 líneas qué cambió en el juego, qué nodos tocaste y qué debo ver al apretar F6. No me expliques el código línea por línea salvo que te lo pida."

---

## 3. Mudarte al repo (una sola vez)

1. Acepta la invitación de GitHub (llega al correo y caduca en unos días).
2. Instala **GitHub Desktop** e inicia sesión. Tener **Godot 4.7.2 stable**.
3. GitHub Desktop → **File → Clone repository** → `puduh/EL25` → **Clone**. Si pregunta por Git LFS, acepta.
4. **Current branch** → `kurt/dev`.
5. En `kurt-version/EL25/`, borra la copia de Pudú **excepto** `MECANICAS.md` y `CLAUDE.md`, y copia **todo** tu proyecto Godot (escenas, scripts, assets, `project.godot`, tus guías `.md`). **No copies la carpeta `.godot/`.** Los `.import` y `.uid` sí, tal cual.
6. Godot → Import → `kurt-version/EL25/project.godot`. Revisa que corra. Godot crea sola una carpeta `.godot/`: es caché y no se sube.
7. GitHub Desktop: revisa que en los cambios no aparezca `.godot` (es normal ver muchos archivos borrados y agregados) → Summary `feat(kurt): reemplazar la copia por mi proyecto` → **Commit to kurt/dev** → **Push origin**.
8. Cuando veas tu proyecto en github.com/puduh/EL25 (rama `kurt/dev`), **renombra tu carpeta vieja** (por ejemplo `juego_VIEJO`) y no la abras más.

---

## 4. Primera sesión con tu Claude en la carpeta nueva

Copia y pega esto:
```
Estamos en kurt-version/EL25/, mi carpeta dentro del repo del equipo.
1. Lee el CLAUDE.md de la raíz y mis guías [nombre del archivo].
2. Dime en una lista corta qué reglas se repiten, cuáles chocan y cuáles son nuevas para mí.
3. Revisa mi proyecto y dime qué partes ya cumplen la arquitectura y cuáles no. No cambies nada todavía.
4. Anota en NOTAS_FEEL.md los valores que hacen que el personaje se sienta bien (velocidades, saltos, fuerzas, animaciones), para no perderlos.
5. Actualiza kurt-version/EL25/CLAUDE.md con una descripción corta de mi escena.
```
El punto 4 es importante: lo más valioso de tu prototipo es **cómo se siente**, y eso son números. Si quedan anotados, se pueden pasar a la versión base aunque el código se rehaga.

---

## 5. Hábitos que te van a salvar

1. **Una cosa por vez.** "Haz que la pelota rebote en el muro", no "haz el arquero, el gol y el puntaje".
2. **Commit cada vez que algo funciona.** Es tu punto de guardado.
3. **Si tu Claude rompe algo, vuelve al último commit.** No le pidas que parche el parche: así nace el espagueti.
4. **Fetch origin** en GitHub Desktop antes de empezar cada día.
5. **Prototipo o base:** dile al principio "esto es un prototipo" si quieres probar rápido. Si no dices nada, sigue las reglas.
6. **Avisa en el grupo** cuando vayas a subir algo, cuando lo hayas subido y antes de tocar una escena que otro también usa.
7. **Nunca toques `main`** ni las carpetas de Pudú o Daniel. Revisa siempre que **Current branch** diga `kurt/dev`.
8. **Ideas nuevas a la lista post-MVP** del GDD (cámara en primera persona, etc.). No se pierden, se hacen después.

---

## 6. Señales de alerta (avisa al grupo si pasa)
- Tu Claude quiere crear un autoload nuevo o una carpeta "scripts/".
- Un script pasa de ~150 líneas.
- Arreglar una cosa rompe otra que ya funcionaba.
- Aparece la carpeta `.godot` en los cambios de GitHub Desktop, o GitHub rechaza un archivo por tamaño.
- Subiste algo a `main` por error.
