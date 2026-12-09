# EL 25 ⚽

Juego de fútbol callejero 3D inspirado en el "25" chileno (el que queda al arco cuando el equipo llega a 25, pierde).
Hecho en **Godot 4.7.2** (GDScript), para PC con teclado o control. Proyecto privado del equipo.

> **¿Primera vez?** Lee [`docs/GUIA_GITHUB.md`](docs/GUIA_GITHUB.md): ahí está, paso a paso, cómo descargar el proyecto, trabajar y subir tus cambios sin romperle nada a nadie.

---

## Qué necesitas instalar

| Programa | Para qué | Enlace |
|---|---|---|
| **Godot 4.7.2** (versión normal, NO la ".NET") | Abrir y jugar el proyecto | https://godotengine.org/download |
| **GitHub Desktop** | Bajar y subir cambios con botones | https://desktop.github.com |
| **Git para Windows** | Lo necesita Git LFS (archivos pesados) | https://git-scm.com/downloads/win |

⚠️ **Todos usamos la misma versión de Godot (4.7.2).** Si alguien abre el proyecto con otra versión, Godot puede reescribir muchos archivos y armar un lío.

## Cómo abrir el juego

1. Descarga el proyecto con GitHub Desktop (ver la guía).
2. Abre Godot → **Importar** → elige el archivo `project.godot` de la carpeta → **Importar y editar**.
3. La primera vez tarda unos minutos (Godot prepara todas las texturas). Es normal.
4. Pulsa **F5** para jugar.

Hay además una escena de prueba gráfica: abre `scenes/demo/demo_calidad.tscn` y pulsa **F6** (teclas 1–6 cámaras, P pose, G luz).

## Controles (teclado)

Mover **WASD** · Pase **J** · Tiro **K** · Centro **L** · Taco **I** · Pedir pelota **ESPACIO** · Correr **SHIFT**
Arquero: **I + dirección** = estirarse · **K mantenido** = quemar (apuntas con la dirección)
Cámara **C** · Dificultad IA **F2** · Calidad gráfica **F3** · Reiniciar **R**

Todo en detalle (control incluido): [`docs/COMO_PROBAR.md`](docs/COMO_PROBAR.md)

## Reglas (resumen)

- Los 5 de campo juegan juntos; el puntaje es de todo el equipo y nunca baja.
- Gol normal **5** (desde 20 puntos vale **1**). Cabezazo, volea o caño al arquero: **10** (mientras el puntaje sea menor a 15).
- **Chilena: 25 y se gana al tiro.**
- Al arco: el que la tira afuera, el que la toca dos veces seguidas, o el que tira y el arquero la atrapa sin bote.
- **Quemar** (desde 15 o 20, configurable): el arquero lanza con la mano; al que le pega antes del bote, va al arco.
- **Pierde el que está al arco cuando el equipo llega a 25.**

## Cómo está ordenado

```
autoload/      Entradas (InputManager) y opciones del juego (GameManager)
scripts/
  core/        PlayerCommand: el jugador no sabe si lo maneja una persona o la IA
  rules/       RuleEngine + RuleSet: TODAS las reglas del 25 (con pruebas automáticas)
  player/      Jugador, su modelo 3D y su ficha (CharacterData)
  ai/          IA "amistosa" y sus niveles de dificultad
  gameplay/    Partido, participantes, arco, cancha
  camera/      Cámara de transmisión (3/4 y lateral)
  visual/      Luz, cielo y materiales "Calle Remasterizada" (calidad Alta/Media/Baja)
  ui/          Marcador y textos
scenes/        Escenas de Godot (partido, jugador, pelota, cancha, demo)
resources/     Fichas de los 6 personajes y las reglas
assets/        Modelos 3D, texturas, shaders, cielo
tests/         Pruebas de las reglas (deben pasar SIEMPRE antes de subir cambios a reglas)
tools/         Scripts de Python/Blender que GENERAN los modelos y texturas (ver abajo)
docs/          Guías y registro de cambios (CAMBIOS.md)
```

## Probar las reglas

Si tocas algo en `scripts/rules/`, corre las pruebas antes de subir (en una terminal, dentro de la carpeta del proyecto):

```
"C:\ruta\a\Godot_v4.7.2-stable_win64.exe" --headless --path . -s tests/test_rule_engine.gd
```

Tiene que decir **TODAS LAS PRUEBAS PASARON**.

## Modelos y animaciones (carpeta `tools/`)

Los 6 jugadores y la cancha **se generan con scripts** (Blender 5.3 como módulo de Python + MPFB/MakeHuman):
`tools/hero/build_squad.sh` usa `tools/hero/squad.json` (cuerpo, piel, pelo, camiseta de cada uno).
Las animaciones vienen de Mixamo; los archivos originales (`_externos/`) **no están en GitHub** (la licencia de Mixamo
no permite redistribuir los archivos sueltos y además pesan mucho). Para jugar o programar **no los necesitas**.
Si quieres cambiar un personaje o una animación, habla con el dueño del proyecto.

## Créditos y licencias

- Personajes: base **MakeHuman / MPFB** (CC0).
- Texturas de materiales y cielo: **Poly Haven** (CC0).
- Animaciones: **Mixamo** (Adobe), uso dentro del juego.
- Grafitis, mural, camisetas, cancha: diseños originales del proyecto.

Registro de cambios: [`docs/CAMBIOS.md`](docs/CAMBIOS.md)
