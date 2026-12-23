# Guía GitHub del equipo — 25 Street Soccer

> Repositorio: **github.com/puduh/EL25** (privado). Dueño: Pudú. Kurt y Daniel entran como colaboradores.
> Herramienta: **GitHub Desktop** (interfaz gráfica, trae Git LFS incluido). Los comandos de terminal están al final, solo como alternativa.
> Índice de documentos: `README.md`.

---

## 0. Cómo trabajamos hoy (actualizado en la reunión del 2026-12-16, leer primero)

- **Rama:** los tres trabajan en **`mixto-kurt`**, en la carpeta **`pudu-version/EL25/`** (el juego unido). En GitHub Desktop: **Current branch → mixto-kurt**. Las ramas y carpetas personales de abajo quedan como referencia.
- **Al empezar:** **Fetch origin / Pull origin**.
- **Antes de abrir un `.tscn`:** avisar por WhatsApp. Dos personas en la misma escena rompen el archivo.
- **Al terminar cada sesión:** commit + **Push origin** y avisar al grupo.
- **No subir** `ui/menu_inicio/menu_inicio.tscn` ni `ui/tema.tres` si aparecen cambiados sin que nadie los tocara (Godot los recrea): clic derecho → **Discard changes**. Por qué pasa: `MECANICAS_A_CONSEGUIR.md` §19.
- **`mixto-kurt` → `main`:** por Pull Request, cuando el juego sea jugable de punta a punta.
- **Reunión semanal:** miércoles 10:00.

## 0.1 Cómo estaba organizado al principio

```
EL25/                          ← repositorio
├── README.md                  ← índice
├── CLAUDE.md                  ← reglas para la IA
├── .gitignore                 ← qué NO se sube (caché de Godot, builds, credenciales)
├── .gitattributes             ← saltos de línea + Git LFS para archivos pesados
├── .github/
│   └── pull_request_template.md   ← checklist de revisión (aparece solo en cada PR)
├── docs/                      ← TODOS los documentos, una sola copia
├── pudu-version/EL25/         ← proyecto Godot de Pudú
├── kurt-version/EL25/         ← proyecto Godot de Kurt
└── daniel-version/EL25/       ← proyecto Godot de Daniel
```

**Tu carpeta de trabajo es `<tu-nombre>-version/EL25/`.** Ahí está `project.godot`, tu `MECANICAS.md` y un `CLAUDE.md` con notas del estado de tu escena.

| Rama | Dueño | Carpeta donde trabaja |
|---|---|---|
| `main` | Nadie trabaja aquí directo. Solo recibe versiones terminadas (las une Pudú). | — |
| `pudu/dev` | Pudú | `pudu-version/EL25/` |
| `kurt/dev` | Kurt | `kurt-version/EL25/` |
| `daniel/dev` | Daniel | `daniel-version/EL25/` |

**Por qué carpetas separadas además de ramas:** dos proyectos de Godot distintos en la misma carpeta chocan (`project.godot` y las escenas `.tscn`). Con una carpeta por persona, nadie pisa a nadie y al unir todo en `main` no hay conflictos.

## Reglas de oro
1. **Nunca se trabaja ni se sube nada directo a `main`.** En GitHub Desktop, mira siempre arriba al centro (**Current branch**) antes de hacer commit.
2. **Hoy todos trabajan en `pudu-version/EL25/` (rama `mixto-kurt`)** (§0). Si usas Claude Code, ábrelo dentro de esa carpeta.
3. **Todos usan Godot 4.7.2 stable.**
4. Commits chicos con prefijo: `feat(...)`, `fix(...)`, `chore(...)`. Ejemplo: `feat(ball): rebote contra el muro`.
5. **Nunca subir secretos** (claves, tokens, `export_credentials.cfg`).
6. **Los archivos `.import` y `.uid` que crea Godot SÍ se suben.** Sin ellos las escenas se rompen en otro computador. No se borran, no se mueven, no se duplican.
7. **Los documentos viven solo en `docs/`.** Cambian primero en el repo y después se copian a Notion (página EL25). Los avances se postean en Notion.
8. **No editen la misma escena `.tscn` a la vez.** Avisen por WhatsApp antes de abrirla.

---

## 1. Estado del repo y pasos pendientes de Pudú

**Ya hecho (2026-12-04):** repo `puduh/EL25` en `main` con las tres carpetas de versión (cada una con una copia del greybox de Pudú), documentos en `docs/`, limpieza de copias viejas y ramas `pudu/dev`, `kurt/dev` y `daniel/dev` creadas y publicadas. Las secciones 1.1 a 1.3 ya están hechas; queda 1.4 (invitar).

**Pendiente (en este orden):**

### 1.1 Limpiar copias viejas (en el Explorador de Windows)
Borrar dentro de `Documents\GODOT\EL25\`:
- `pudu-version\EL25\docs\`, `kurt-version\EL25\docs\` y `daniel-version\EL25\docs\` (copias viejas de los documentos; la versión buena está en `docs\` de la raíz).
- `pudu-version\README.md`, `kurt-version\README.md`, `daniel-version\README.md` y `docs\README.md` (archivos de relleno que solo dicen "# EL25").

Y fuera del repo: la carpeta vacía `Documents\GODOT\25-streetsoccer` (ubicación antigua).

### 1.2 Subir la limpieza y los documentos nuevos (GitHub Desktop)
1. Abre GitHub Desktop. Arriba a la izquierda, **Current repository** debe decir `EL25`.
2. Si aparece un aviso para **inicializar Git LFS**, acepta.
3. Revisa la lista de cambios a la izquierda: deben aparecer los documentos nuevos, `.gitattributes`, `.gitignore`, `.github/`, los `MECANICAS.md` y `CLAUDE.md` de cada versión, y los borrados del paso 1.1. **No debe aparecer ninguna carpeta `.godot`.**
4. Abajo a la izquierda, en **Summary**: `chore: documentos, kit del repo y limpieza de copias`.
5. **Commit to main** → **Push origin**.

(Esta es la última vez que se hace commit directo a `main`: es la configuración inicial.)

### 1.3 Crear las ramas
En GitHub Desktop: **Current branch** → **New branch**:
1. Nombre `pudu/dev`, basada en `main` → **Create branch** → **Publish branch**.
2. Vuelve a `main` y repite para `kurt/dev` y `daniel/dev` (Create + Publish).
3. Vuelve a `pudu/dev` para trabajar.

### 1.4 Invitar a Kurt y a Daniel
En github.com/puduh/EL25 → **Settings → Collaborators → Add people** → usuario o correo de cada uno → rol **Write**. La invitación les llega por correo y caduca en unos días.

### 1.5 Proteger `main` (opcional)
**Settings → Branches → Add rule** para `main` → **Require a pull request before merging**. Si tu plan no lo permite en repos privados, la regla 1 funciona como acuerdo del equipo.

---

## 2. Kurt y Daniel: primera vez

1. **Aceptar la invitación** desde el correo de GitHub.
2. Instalar **GitHub Desktop** (desktop.github.com) e iniciar sesión con su cuenta de GitHub.
3. Tener **Godot 4.7.2 stable**.
4. En GitHub Desktop: **File → Clone repository** → pestaña **GitHub.com** → elegir `puduh/EL25` → elegir dónde guardarlo → **Clone**. Si pregunta por Git LFS, aceptar.
5. **Current branch** → elegir su rama (`kurt/dev` o `daniel/dev`).
6. En Godot: Project Manager → **Import** → `<su-nombre>-version/EL25/project.godot`.

**Las ramas ya existen:** nadie crea ramas nuevas, solo elige la suya en **Current branch**.

**Las tres carpetas `EL25/` traen una copia del greybox de Pudú.** Es la propuesta de forma de trabajar (carpetas, documentos, reglas, ramas), no una escena obligatoria. Cada uno edita solo la suya. Al abrir el proyecto, Godot crea una carpeta `.godot/`: es caché, no se sube y no hay que hacer nada.

**Kurt:** **reemplaza** la copia de `kurt-version/EL25/` por su propio proyecto (conserva `MECANICAS.md` y `CLAUDE.md`). Como solo cambia archivos de su carpeta en `kurt/dev`, no genera conflictos. Los pasos están en `docs/PARA_EL_CLAUDE_DE_KURT.md` (se lo pasa a su Claude y lo guía).

**Daniel:** puede trabajar sobre la copia que ya tiene o reemplazarla por un proyecto propio. Además es el revisor de los Pull Requests (sección 4).

**Para que no haya conflictos:** lo que está dentro de `kurt-version/` o `daniel-version/` lo edita solo su dueño, también en `main`.

---

## 3. Rutina diaria (los tres, en GitHub Desktop)

1. Abrir GitHub Desktop → revisar que **Current branch** sea tu rama.
2. **Fetch origin** (o **Pull origin** si aparece): trae lo último.
3. Trabajar en Godot dentro de tu carpeta `EL25/`.
4. Volver a GitHub Desktop → revisar la lista de cambios (solo deben ser de tu carpeta).
5. Escribir el **Summary** (`feat(...): ...`) → **Commit to `<tu-rama>`** → **Push origin**.
6. Avisar en el grupo.

**Ver lo de otro:** cambia de rama en **Current branch** y abre su carpeta en Godot. Solo mirar. Antes de cambiar de rama, haz commit de lo tuyo.

---

## 4. Subir a `main` (Pull Request) y revisión

1. Cuando una versión está lista: GitHub Desktop → **Branch → Create pull request** (abre el navegador).
2. Destino `main`, origen tu rama. Aparece solo el checklist de `.github/pull_request_template.md`: lo llenas.
3. A la derecha, en **Reviewers**, eliges a Daniel (u otro integrante).
4. El revisor lo prueba, completa su parte del checklist y comenta.
5. Pudú lo une (**Merge pull request**).

---

## 5. Git LFS (archivos pesados)

**Qué es:** Git guarda cada versión de cada archivo para siempre. Con imágenes, audio y modelos 3D el repo engorda rápido, y GitHub rechaza archivos de más de 100 MB. **Git LFS** guarda esos archivos aparte y en el repo deja solo una "ficha" liviana. Configurarlo desde el principio evita tener que reescribir el historial después.

**Qué se va por LFS** (definido en `.gitattributes`): imágenes (`png`, `jpg`, `webp`, `psd`, `exr`…), modelos (`glb`, `fbx`, `blend`, `obj`), audio (`wav`, `ogg`, `mp3`), video y fuentes. El código y las escenas (`.gd`, `.tscn`, `.tres`, `.import`, `.uid`) siguen como texto normal.

**Qué hay que hacer:** nada especial. GitHub Desktop trae LFS y lo activa solo (si pregunta, aceptar).

**Ojo:**
- Si una imagen o audio no abre después de clonar, en GitHub Desktop: **Repository → Pull** de nuevo, o avisar a Pudú.
- GitHub da una cuota gratuita de espacio y descarga para LFS. Para un juego chico sobra, pero no suban videos de prueba ni builds del juego.

---

## 6. Problemas típicos

| Problema | Qué hacer |
|---|---|
| Hice commit en `main` por error (sin push) | GitHub Desktop → **History** → clic derecho en el commit → **Undo commit**. Cambia a tu rama y vuelve a hacer commit ahí. |
| Ya hice push a `main` por error | Avisar a Pudú de inmediato, antes de seguir trabajando. |
| Aparece la carpeta `.godot` en los cambios | No hacer commit. Avisar a Pudú: falta algo en `.gitignore`. |
| Cambié archivos de otra carpeta sin querer | Clic derecho sobre el archivo en la lista de cambios → **Discard changes**. |
| GitHub Desktop no deja cambiar de rama | Primero haz commit (o **Stash**) de lo que tienes. |
| GitHub rechaza un archivo por tamaño | Revisar que su tipo esté en `.gitattributes` (LFS). Si no, avisar a Pudú. |
| Una escena abre con "dependencias rotas" | Faltan `.import` o `.uid`. Abrir el proyecto en Godot para que los regenere y subirlos. |

---

## 7. Tablero de tareas y notificaciones

**Herramienta:** GitHub mismo (Issues + Projects) y la app **GitHub Mobile**. Gratis, los tres ya tienen cuenta y no necesita Claude. WhatsApp sigue para conversar; Notion para los avances; GitHub para las tareas.

### 7.1 Crear el tablero (Pudú, una vez)
1. En github.com/puduh/EL25 → pestaña **Projects** → **New project** → plantilla **Board**. Nombre: `25 Street Soccer`.
2. Deja 4 columnas: **Por hacer · Haciendo · En revisión · Hecho**.
3. Tarjetas iniciales (**+ Add item** → convertir en Issue para poder asignar):

| Tarjeta | Asignada a | Columna |
|---|---|---|
| Prototipo en mi versión hasta el miércoles | Pudú | Haciendo |
| Prototipo en mi versión hasta el miércoles | Kurt | Haciendo |
| Prototipo en mi versión hasta el miércoles | Daniel | Haciendo |
| Leer README y GDD antes del miércoles | Los tres | Por hacer |
| Kurt: reemplazar `kurt-version/EL25/` por su proyecto | Kurt | Por hacer |
| Reunión miércoles: validar GDD, elegir base, acordar workflow | Pudú | Por hacer |

Las reglas para crear y repartir tareas se deciden en la reunión del miércoles.

### 7.2 Recibir notificaciones (cada uno, una vez)
1. Instala **GitHub Mobile** (Android o iPhone) e inicia sesión.
2. En el repo (web) → botón **Watch** → **Custom** → marca **Issues** y **Pull requests**.
3. En GitHub Mobile → **Settings → Notifications**: activa push para **Assigned**, **Mentioned** y **Review requested**.

**Reuniones:** Google Calendar con invitación a los tres (esos avisos sí traen recordatorio).

---

## 8. Alternativa por terminal (opcional)

Para quien prefiera comandos (Git Bash, incluido en Git para Windows):

```bash
git lfs install                                   # una vez por computador
git clone https://github.com/puduh/EL25.git
cd EL25
git switch kurt/dev                               # tu rama (pudu/dev, kurt/dev o daniel/dev)

# rutina
git pull
git add kurt-version/EL25
git status
git commit -m "feat(...): ..."
git push
```

## 9. Prompt para Claude Code (Pudú)
Úsalo dentro de `Documents\GODOT\EL25`:

```
Ayúdame con el repo EL25 siguiendo docs/GUIA_GITHUB_EQUIPO.md.
Reglas:
- Uso GitHub Desktop: explícame los pasos con sus botones, no con comandos.
- No hagas commit ni push sin mostrarme antes qué archivos cambian y esperar mi confirmación.
- No crees, borres ni muevas archivos fuera de lo que indica la guía.
- No toques la carpeta .godot ni los archivos .import y .uid.
```
