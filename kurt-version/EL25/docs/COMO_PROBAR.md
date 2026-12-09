# EL 25 — Cómo probar el prototipo (Fase 1 + bucle mínimo + prueba de estilo)

## 1. Abrir el proyecto
1. Abre **Godot 4.7.2**.
2. En el Administrador de proyectos: **Importar** → elige la carpeta `juego 25` → selecciona `project.godot` → **Importar y editar**.
3. La primera vez Godot tarda un poco: está "importando" modelos y texturas. Es normal.
4. Aprieta **F5** (o el botón ▶ arriba a la derecha): aparece el **menú principal**.
   - **Jugar** → *Arma tu partido*: eliges tu jugador, la dificultad de la IA, quemar (desde 15 / desde 20 / sin
     quemar) y la cámara → **¡A jugar!**
   - **Cancha**: en *Arma tu partido*, fila "Cancha" → Barrio (de día), Pasto sintético (de noche), La joya del Pacífico, Valparaíso (al atardecer) o Calle
     (pasaje chileno: el arco es un portón de cochera y cada cierto rato pasa un auto; cuando sale "¡AUTOOO!",
     sálete de la calle marcada con franjas o el auto te pasa a llevar y quedas en el suelo un rato).
   - **Varios jugadores** (mandos PlayStation o Xbox): en *Arma tu partido* cada uno aprieta **START / OPTIONS**
     en su mando para unirse (hasta 6). L1/R1 cambia de jugador, SELECT/SHARE sale. Si nadie usa el teclado:
     fila "Teclado" → "No juega".
   - Para entrar directo al partido sin menú: abre `scenes/main/match.tscn` y aprieta **F6**.
   - Todo lo que eliges se **guarda** en tu PC y vuelve la próxima vez
     (`%APPDATA%\Godot\app_userdata\EL 25\ajustes.cfg`; si lo borras, vuelve todo a lo normal).

## 2. Qué vas a ver
- Una cancha de cemento del barrio con muros, grafitis, rejas, edificios y un arco chico (3 x 2 m).
- 6 personajes: **tú** (el que elegiste en el menú, anillo amarillo) + 4 compañeros IA + 1 arquero (anillo rojo).
- Marcador arriba a la izquierda: el puntaje es **del equipo** (todos suman).

## 3. Controles
| Acción | Teclado | Mando |
|---|---|---|
| Moverse | WASD / flechas | Stick izquierdo |
| Correr | Shift | RB |
| Pase (raso) | J | A |
| Tiro | K | B |
| Centro / globo (para cabezazo o volea) | L | X |
| Taco | I | Y |
| Pedir la pelota | Espacio | LB |
| **Arquero:** estirarse | I + dirección | Y + dirección |
| **Arquero:** apuntar | Stick / WASD (flecha en el suelo; anillo = jugador apuntado) | Stick izquierdo |
| **Pausa** (Continuar · Reiniciar · Opciones · Menú) | Esc / P | Start |
| Menús: elegir · volver | Enter (o clic) · Esc | A · B |
| **Arquero:** sacar al compañero apuntado | J | A |
| **Arquero:** lanzar / QUEMAR | **Mantén K** para cargar fuerza y **suelta** para lanzar | Mantén B |
| Cambiar cámara (3/4 → lateral → 3ª persona → arquero 1ª persona) | C | Back/Select |
| Girar la cámara (3ª y 1ª persona) | Mouse o Q/E | Stick derecho |
| Apuntar con el arquero (saque y quemada) | Mouse (puntero) o WASD (la flecha gira) | Stick izquierdo |
| Dificultad de la IA (Fácil / Normal / Difícil) | F2 (reinicia la partida) | — |
| Calidad gráfica (Alta / Media / Baja) | F3 (reinicia la partida) | — |
| Contador de rendimiento (FPS) | F4 | — |
| Pantalla completa / ventana | F11 (solo con el juego en su propia ventana, ver abajo) | — |
| Reiniciar partida | R | — |
| Pausa | Esc / P | Start |

**Se juega a un toque:** no puedes llevar la pelota. Aprieta el botón **justo antes** de que te llegue
(el juego recuerda tu botón por casi medio segundo). Si la pelota te pega en el cuerpo, eso cuenta como un toque.

## 4. Reglas que ya funcionan
- Gol normal **+5**; desde 20 puntos **+1**.
- Cabezazo, volea y caño al arquero **+10** (desde 15 valen como gol normal). Chilena = **gana al tiro**.
- **Al arco va:** el que patea afuera, el que toca dos veces seguidas, y el que patea una pelota que el arquero atrapa **sin bote**.
- **Quemar** desde 15: el arquero lanza con la mano; si le pega a alguien sin bote, ese va al arco. Si falla, se sigue jugando.
  Tú apuntas al jugador DONDE ESTÁ: si corre, tienes que adelantarte. Más fuerza = más rápido pero menos preciso.
  La IA se aleja del arquero, se mueve todo el rato y trata de esquivar (según la dificultad).
- Gana el equipo al llegar a 25; **pierde el que está al arco**. (La escena de penitencia llega en la Fase 4.)
- Las reglas se cambian en `resources/game_rules/reglas_clasicas.tres` (doble clic → Inspector).

## 5. Qué revisar (y contarme)
1. **Estilo visual:** ¿se parece a lo que quieres? ¿Más saturado, más oscuro, de noche?
2. **Cámara:** prueba las cuatro con la tecla **C** (la de arquero en 1ª persona se activa cuando vas al arco). ¿Cuál prefieres?
3. **Sensación del toque de primera:** ¿es fácil o frustrante acertar el momento?
4. **IA:** ¿tus compañeros te pasan la pelota? ¿El arquero ataja demasiado o muy poco?

## 6. Si algo falla
- **"No se encuentra el archivo .glb"**: espera a que termine la importación (barra abajo) y vuelve a apretar F5.
- **Se ve todo negro o muy lento:** Proyecto → Configuración del proyecto → Renderizado → cambia a "Mobile" o "Compatibility".
- **El mando no responde:** conéctalo antes de abrir el juego; el jugador 1 usa el primer mando.
- Si aparece un error en rojo en la pestaña "Depurador", cópiamelo tal cual.

## 7. Pruebas automáticas (opcional)
En una terminal, dentro de la carpeta del proyecto:
```
godot --headless --script res://tests/test_rule_engine.gd
```
Debe decir `TODAS LAS PRUEBAS PASARON (30)`.

Partida de prueba sola (todos IA, x4 de velocidad):
```
godot res://scenes/main/match.tscn -- --autoplay --fast=4 --log
```

## Jugar en su propia ventana (para pantalla completa y medir FPS reales)
Godot 4.7 muestra el juego dentro del editor (pestaña "Juego"). Ahí la pantalla completa no funciona y el editor
gasta parte de la tarjeta de video. Para jugar en una ventana aparte:
1. Arriba, abre la pestaña **Juego**.
2. En su barra, pulsa el botón de **tres puntos** (⋮) y **desmarca "Incrustar juego en la próxima ejecución"**
   ("Embed Game on Next Play").
3. Pulsa **F5**: el juego abre en su propia ventana y **F11** pone pantalla completa.
Para volver a como estaba, marca de nuevo esa opción.
