# Guía de GitHub para el equipo de EL 25

Esta guía explica, paso a paso y sin comandos raros, cómo:

- **Parte A** — (solo el dueño, una vez) subir el proyecto a GitHub en privado.
- **Parte B** — (solo el dueño) invitar al equipo.
- **Parte C** — (cada integrante, una vez) descargar el proyecto.
- **Parte D** — (todos, siempre) el ciclo de trabajo: bajar cambios → trabajar → subir cambios.
- **Parte E** — qué hacer si algo sale mal.

Palabras que vas a ver:

| Palabra | Qué significa (fácil) |
|---|---|
| **Repositorio (repo)** | La carpeta del juego guardada en GitHub, con todo su historial. |
| **Commit** | Una "foto" de tus cambios con una frase que explica qué hiciste. Queda guardada en TU computador. |
| **Push** | Subir tus commits a GitHub para que el resto los vea. |
| **Pull** | Bajar a tu computador los commits que subieron los demás. |
| **Fetch** | Preguntarle a GitHub si hay cambios nuevos (todavía no los baja). |
| **Conflicto** | Dos personas cambiaron la misma parte del mismo archivo. Hay que elegir cuál queda. |
| **Git LFS** | El "bodega" de GitHub para archivos pesados (modelos 3D, texturas). Funciona solo, pero hay que activarlo una vez. |

---

## Parte A — Subir el proyecto (solo el dueño, una vez)

### A1. Instalar los programas

1. **GitHub Desktop**: https://desktop.github.com → *Download for Windows* → abre el instalador. Se abre solo al terminar.
2. **Git para Windows**: https://git-scm.com/downloads/win → descarga el instalador de 64 bits → instala dejando **todo como viene** (Next, Next, Next… Install).
   (Lo necesitamos solo para activar Git LFS con un comando.)

### A2. Activar Git LFS (un solo comando, una sola vez por computador)

1. Pulsa la tecla Windows, escribe **Git Bash** y ábrelo (es una ventana negra).
2. Copia y pega esto, y pulsa Enter:
   ```
   git lfs install
   ```
3. Debe responder: **`Git LFS initialized.`**  ✅ Cierra la ventana.

> Si dice "command not found", reinstala Git para Windows y vuelve a intentarlo.

### A3. Preparar la carpeta

1. **Cierra Godot.**
2. (Recomendado, no obligatorio) La carpeta del juego está dentro de **OneDrive**. Si al hacer clic derecho sobre
   `juego 25` aparece **"Mantener siempre en este dispositivo"**, márcalo. Si no aparece o Windows no deja, no pasa nada:
   la revisión del paso A6 confirma que todo quedó bien.
3. Revisa que en la carpeta estén los archivos `.gitattributes`, `.gitignore` y `README.md`
   (si no ves los que empiezan con punto: en el Explorador → Vista → Mostrar → **Elementos ocultos**).

### A4. Entrar a tu cuenta en GitHub Desktop

1. Abre GitHub Desktop → **File → Options → Accounts → Sign in** (GitHub.com).
2. Se abre el navegador → **Authorize desktop** → vuelve a GitHub Desktop.
3. Si te pregunta nombre y correo para Git ("Configure Git"), deja los de tu cuenta → **Finish/Save**.

### A5. Convertir la carpeta en repositorio

1. En GitHub Desktop: **File → Add local repository…**
2. **Choose…** → elige `C:\Users\kuurt\OneDrive\Documentos\juego 25` → **Seleccionar carpeta**.
3. Aparece el aviso *"This directory does not appear to be a Git repository"* → haz clic en el enlace azul **"create a repository"**.
4. En la ventana que se abre:
   - **Name:** ⚠️ **déjalo EXACTAMENTE como aparece: `juego 25`** (el nombre de tu carpeta).
     Si lo cambias, GitHub Desktop crea una carpeta NUEVA y vacía en vez de usar la tuya.
     (El nombre bonito `el25` se pone después, al publicar.)
   - **Description:** `Fútbol callejero 3D — EL 25`
   - **Local path:** déjalo como está (`C:\Users\kuurt\OneDrive\Documentos`).
   - **Initialize this repository with a README:** ❌ **NO lo marques** (ya tenemos README).
   - **Git ignore:** `None` (ya tenemos el nuestro).
   - **License:** `None`.
5. **Create repository.** GitHub Desktop hace el primer commit con todo el proyecto (puede tardar un poco).
6. Comprueba: arriba a la izquierda debe decir **Current repository: juego 25**, y en **History** el "Initial commit" debe tener **cientos de archivos** (no 1 ni 2).

### A6. ✋ Revisar ANTES de subir (2 minutos que evitan problemas)

1. Abre **Git Bash** otra vez y pega estas líneas (Enter después de cada una):
   ```
   cd "/c/Users/kuurt/OneDrive/Documentos/juego 25"
   git lfs ls-files | wc -l
   git ls-files | grep -c "^.godot/"
   git ls-files | grep -c "_externos\|_respaldos\|Claude outputs"
   ```
2. Lo que debe salir:
   - Primera cifra: **más de 150** (son los modelos y texturas que van a LFS). ✅
   - Segunda cifra: **0** (la carpeta interna de Godot NO se sube). ✅
   - Tercera cifra: **0** (Mixamo, respaldos y capturas NO se suben). ✅
3. **Si la primera cifra es 0:** Git LFS no estaba activo. Arréglalo así (en la misma ventana):
   ```
   git lfs install
   git add --renormalize .
   ```
   Luego en GitHub Desktop escribe en *Summary* `Archivos pesados a LFS` → **Commit to main**. Repite la revisión.
4. Si alguna otra cifra no es 0, **no subas nada** y pide ayuda.

### A7. Publicar en GitHub (privado)

1. En GitHub Desktop, arriba, pulsa **Publish repository**.
2. **Name:** aquí sí escribe `el25` (es el nombre en GitHub; tu carpeta sigue llamándose `juego 25`) · **Description:** la misma.
3. ✅ **Marca "Keep this code private"** ← MUY IMPORTANTE.
4. **Publish repository.** Sube unos 250 MB: puede tardar varios minutos. No cierres el programa.
5. Al terminar: **Repository → View on GitHub**. Debes ver las carpetas y el README.
   Si abres una imagen (por ejemplo en `assets/props/ball/`), GitHub muestra el texto **"Stored with Git LFS"**. ✅

---

## Parte B — Invitar al equipo (solo el dueño)

1. En la página del repo en GitHub: **Settings → Collaborators → Add people**.
2. Escribe el **nombre de usuario de GitHub** de tu amigo → **Add … to this repository**.
3. A tu amigo le llega un correo (o aviso en github.com) y debe **aceptar la invitación**.

> En repos privados de cuentas gratis puedes invitar a todos los que quieras. Cada invitado puede bajar y subir.

---

## Parte C — Descargar el proyecto (cada integrante, una vez)

1. **Acepta la invitación** (correo o https://github.com/notifications).
2. Instala:
   - **Godot 4.7.2** versión normal (NO ".NET"): https://godotengine.org/download
   - **GitHub Desktop**: https://desktop.github.com
   - **Git para Windows**: https://git-scm.com/downloads/win
3. Abre **Git Bash** → pega `git lfs install` → debe decir `Git LFS initialized.`
4. Abre GitHub Desktop → inicia sesión (File → Options → Accounts → Sign in).
5. **File → Clone repository…** → pestaña **GitHub.com** → elige `el25`.
6. **Local path:** usa una carpeta **FUERA de OneDrive/Dropbox/Google Drive**, por ejemplo `C:\Juegos\el25`.
   (Las carpetas que se sincronizan con la nube pueden romper el repositorio.)
7. **Clone.** Baja unos 250 MB.
8. Abre **Godot 4.7.2** → **Importar** → elige `C:\Juegos\el25\project.godot` → **Importar y editar**.
   La primera vez tarda unos minutos. Después **F5** para jugar. 🎉

---

## Parte D — El ciclo de trabajo (todos, siempre)

### Antes de empezar a trabajar
1. **Cierra Godot.**
2. En GitHub Desktop: **Fetch origin** → si aparece **Pull origin**, púlsalo.
3. Avisa en el grupo **qué vas a tocar**. Ejemplo: *"Hoy edito la IA del arquero (ai_controller.gd)"*.
4. Abre Godot y trabaja.

### Mientras trabajas
- Guarda seguido en Godot (Ctrl+S).
- Haz cambios **pequeños y de un tema** (ej. "arreglar el pase"), no 10 cosas mezcladas.

### Al terminar (subir tus cambios)
1. **Cierra Godot** (o al menos guarda todo).
2. En GitHub Desktop, a la izquierda, ves la lista de archivos cambiados.
   - Revisa que sean los que tú tocaste. Si aparece algo que **no** querías cambiar, quítale el ✔ (o pregunta).
3. Abajo a la izquierda, en **Summary**, escribe qué hiciste en una frase clara:
   ✅ `Arquero ataja más centrado` · ✅ `Nuevo sonido de gol` · ❌ `cambios` · ❌ `asdf`
4. **Commit to main.**
5. Pulsa **Push origin** (arriba). Listo, el equipo ya puede bajarlo.
6. Avisa en el grupo: *"Subí X"*.

> Si al hacer Push dice que hay cambios nuevos en GitHub (*"newer commits on remote"*): pulsa **Pull origin** primero y después **Push origin**.

### Las 8 reglas de oro 🏆

1. **Siempre Pull antes de empezar.**
2. **Nunca dos personas editando la MISMA escena (.tscn) a la vez.** Es lo que más problemas da en Godot. Repártanse: uno la cancha, otro el HUD, otro la IA…
3. **Todos con Godot 4.7.2.**
4. **Commits chicos y seguidos**, con frases claras. Sube el mismo día que trabajas.
5. **No subas** la carpeta `.godot/`, exportaciones (.exe) ni archivos personales (ya están bloqueados en `.gitignore`).
6. **No borres ni cambies `.gitattributes` ni `.gitignore`** sin hablarlo.
7. Si tocas las reglas (`scripts/rules/`), **corre las pruebas** (ver README) antes de subir.
8. Nunca uses "Force push" ni "Discard all changes" si no sabes exactamente qué hace.

### (Más adelante) Ramas para cambios grandes

Cuando hagan algo grande o experimental (un modo nuevo, otra cancha):
1. GitHub Desktop → **Current branch → New branch** → nombre como `cancha-playa`.
2. Trabaja y haz commits/push normalmente en esa rama (no molesta a nadie).
3. Cuando funcione: **Create Pull Request** → en GitHub, alguien del equipo lo revisa → **Merge**.

---

## Parte E — Si algo sale mal

| Problema | Solución |
|---|---|
| **Conflicto** en un `.gd` (script) | GitHub Desktop muestra el archivo. Ábrelo: verás marcas `<<<<<<<`, `=======`, `>>>>>>>`. Deja la parte correcta (o combina ambas), borra las marcas, guarda → **Continue merge**. Si dudas, pregunta antes. |
| **Conflicto** en `.tscn`, `.tres`, imagen o modelo | **No intentes mezclarlo a mano.** En GitHub Desktop elige *Use the version from main* (la de GitHub) **o** la tuya. Después, el que "perdió" rehace su cambio en Godot. Por eso la regla 2. |
| Las texturas o modelos se ven raros / Godot dice que el archivo está dañado | Probablemente Git LFS no estaba activo al clonar. En Git Bash, dentro de la carpeta del juego: `git lfs install` y luego `git lfs pull`. |
| Abrí el proyecto y aparecen cientos de archivos cambiados sin tocar nada | Seguramente se abrió con otra versión de Godot. **No hagas commit.** En GitHub Desktop: clic derecho en la lista → *Discard all changes*, y abre con Godot 4.7.2. |
| "This repository exceeded its LFS budget/bandwidth" | Se acabó la cuota gratis de LFS del mes (10 GB de descarga). Se libera el día 1 del mes siguiente. Eviten clonar el proyecto de cero muchas veces. |
| Me equivoqué en un commit que aún NO subí | GitHub Desktop → **History** → clic derecho en el commit → **Undo commit**. |
| Me equivoqué en un commit que YA subí | **History** → clic derecho → **Revert changes in commit** → Push. (Nunca borres historia ya subida.) |

---

¿Dudas? Primero pregunta en el grupo. Nadie se enoja por preguntar; sí por romper el proyecto 😉
