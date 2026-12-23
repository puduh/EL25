# 25 Street Soccer (street soccer po qliao que chucha)

Juego **3D** de fútbol callejero chileno ("el 25"): dominar la pelota en el aire, pasar y rematar con estilo, con la chilena como golpe máximo. Hecho en **Godot 4.7.2 stable** por 3 amigos, con 8 h/semana.

> Repositorio: **github.com/puduh/EL25** (privado). Este archivo está en la raíz y sirve de índice de todo.

## Equipo
| Nombre | Rol |
|---|---|
| Pudú | Coordinación, level design, dueño del repo y de `main` |
| Kurt | Gameplay y sensación de control |
| Daniel (Dani) | **Director artístico** (desde el 2026-12-16): concept art, ideas creativas, música, canchas y arcos; también revisión de código |

**Dónde se trabaja hoy:** los tres en la rama **`mixto-kurt`**, carpeta **`pudu-version/EL25/`** (el juego unido, desde el 2026-12-10). Las ramas `pudu/dev`, `kurt/dev`, `daniel/dev` y sus carpetas quedan como referencia.

**Flujo (reunión 2026-12-16):** Pull antes de empezar · avisar por WhatsApp antes de abrir un `.tscn` · commit + push al terminar cada sesión y avisar · `mixto-kurt` pasa a `main` cuando el juego sea jugable de punta a punta · **reunión semanal: miércoles 10:00**. Decisiones y tareas: `pudu-version/EL25/MECANICAS_A_CONSEGUIR.md` (§14 preguntas abiertas, §19 por hacer).

## Documentos
| Documento | Qué es | Quién lo lee | Dónde va en el repo |
|---|---|---|---|
| `README.md` | Este índice | Todos | Raíz |
| `CLAUDE.md` | Reglas que la IA lee sola al abrir Claude Code en el repo | La IA (y quien quiera) | Raíz |
| `GDD_25_Street_Soccer.md` | **Qué juego hacemos:** mecánicas, reglas, alcance, decisiones | Todos. **Obligatorio** | `docs/` |
| `ARQUITECTURA_Y_REGLAS_IA.md` | **Cómo se programa:** carpetas, nombres, reglas, prototipos vs. base | Todos. Obligatorio para quien sube a la base | `docs/` |
| `GUIA_GITHUB_EQUIPO.md` | Git paso a paso, Git LFS, tablero de tareas y notificaciones | Todos, una vez al empezar | `docs/` |
| `GUIA_KURT_CLAUDE.md` | Cómo trabajar con tu Claude en el repo (decisiones y hábitos) | Kurt. También sirve a Daniel | `docs/` |
| `PARA_EL_CLAUDE_DE_KURT.md` | Instrucciones para pegarle al Claude de Kurt: le explica todo y lo guía en la mudanza | El Claude de Kurt | `docs/` |
| `PARA_EL_GPT_DE_DANIEL.md` | Instrucciones para el asistente de IA de Daniel (ChatGPT u otro): contexto, reglas y cómo orientarlo | El GPT de Daniel | `docs/` |
| `ANALISIS_CAMARA.md` | Análisis técnico y valores para probar cámaras en el greybox | Quien arme la cámara | `docs/` |
| `MECANICAS.md` y `CLAUDE.md` de versión | Registro de mecánicas y notas del estado de la escena de cada versión | Quien trabaja en esa versión | Dentro de cada `<versión>/EL25/` |
| `.github/pull_request_template.md` | Checklist de revisión que aparece solo en cada Pull Request | Quien sube y quien revisa | `.github/` |

**Orden de lectura recomendado:** README → GDD → Arquitectura → Guía GitHub → (Kurt: Guía Kurt; Daniel: le pasa a su GPT `PARA_EL_GPT_DE_DANIEL.md`) → Análisis de cámara cuando toque.

**Fuente de verdad:** el repo. Los documentos cambian **primero en el repo** (`docs/`) y después se copian a Notion para leerlos cómodo (página EL25). **Los avances se postean en Notion.** El proyecto de Claude.ai "8vo wekkos" es el borrador de trabajo de Pudú.

**Tareas:** tablero en la pestaña **Projects** del repo. Notificaciones al celular con **GitHub Mobile** (ver Guía GitHub §7).

## Estructura del repo
```
EL25/                          ← repositorio
├── README.md
├── CLAUDE.md                  ← reglas para la IA (todas las versiones)
├── .gitignore
├── .gitattributes             ← incluye Git LFS para imágenes, audio y modelos
├── .github/                   ← checklist de revisión de Pull Requests
├── docs/                      ← TODOS los documentos (una sola copia)
├── pudu-version/
│   └── EL25/                  ← EL JUEGO, de los tres (project.godot, MECANICAS.md, CLAUDE.md de notas)
├── kurt-version/
│   └── EL25/                  ← referencia (primera etapa)
└── daniel-version/
    └── EL25/                  ← referencia (primera etapa)
```

**La carpeta de trabajo de los tres es `pudu-version/EL25/`** (rama `mixto-kurt`): ahí abres Godot (Import → `project.godot`) y ahí abres Claude Code. `kurt-version/` y `daniel-version/` son de la primera etapa: se miran, no se tocan.

## Reglas de oro
1. Nadie trabaja directo en `main`. Solo Pudú une versiones terminadas.
2. Hoy se trabaja en `pudu-version/EL25/` en la rama `mixto-kurt`; Claude Code se abre dentro de esa carpeta. Avisar antes de abrir un `.tscn`. Para Git se usa GitHub Desktop.
3. Todos usan Godot 4.7.2 stable. GitHub Desktop ya trae Git LFS.
4. Prototipos: libres. Lo que entra a la base: sigue la Arquitectura y lo revisa otro integrante.
5. Commit chico cada vez que algo funciona. Si algo se rompe, se vuelve al último commit.
6. Los `.import` y `.uid` de Godot se suben siempre; nunca se borran ni se mueven.
