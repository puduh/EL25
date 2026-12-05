# Tareas y decisiones — pudu-version/EL25

> Lista de trabajo de la versión de Pudú. Se avanza **una tarea a la vez**, con confirmación de Pudú en cada paso.
> Estado: ⏳ pendiente · 🔧 en progreso · ✅ hecha · 🗄️ en el tintero
> Las decisiones de diseño de esta lista se llevan al GDD (`docs/`) cuando el equipo las valide.

## Decisiones tomadas
| Fecha | Decisión |
|---|---|
| 2026-12-05 | **Todos los personajes son `CharacterBody3D`.** `pj2` (bloque) y `arquero` sin IA y sin controles: quietos. |
| 2026-12-05 | **La pelota no choca con el cuerpo del jugador.** Se relacionan solo por una **zona de toque** (`Area3D`) delante de los pies. El juego decide dirección y fuerza del toque. |
| 2026-12-05 | **Arquero con dos zonas:** *atajada* (pecho y rostro) → evento atajada ("directo al arquero"); *desvío* (costados) → la desvía hacia afuera. |
| 2026-12-05 | **Canchas de barrio, sin pasto:** cemento de calle, cancha de cemento y cancha de tierra. Cada superficie con su material físico. |
| 2026-12-05 | **Pelota:** hoy 0,6 m (greybox). Quedará más chica: los números se ajustan siempre según la pelota con que se trabaje. |
| 2026-12-05 | **Escenas de prueba:** todo lo que es testeo vive en `escenas/pruebas/<tema>/` (por ejemplo `escenas/pruebas/pelota/prueba_rebote.tscn`, `prueba_superficie.tscn`). Lo que funcione se va sacando después a la carpeta de escenas general. La pelota ya es su propia escena: `escenas/pruebas/pelota/pelota.tscn`. ⚠️ La arquitectura del equipo usa `entities/`: llevar esta diferencia a la reunión. |
| 2026-12-05 | **Sin empujones.** Es todos contra el arquero (que va rotando): no hay botón de empujar. El choque accidental entre jugadores queda en el tintero, con prioridad baja. |

---

## A. TESTEO (greybox, para el miércoles y las pruebas de mecánica)

### A1. Cancha y personajes
| # | Tarea | Estado |
|---|---|---|
| 1 | Convertir `pj2` y `arquero` a `CharacterBody3D` (quietos, apoyados en el piso) | ✅ |
| 2 | Colisiones del piso y los muros a `BoxShape3D` (más estables que la malla de triángulos actual) | ✅ |
| 2b | Pelota como escena propia en `escenas/pruebas/pelota/pelota.tscn` (la escena principal la usa como instancia) | ✅ |
| 3 | Material físico del piso: **cemento** | ⏳ |

### A2. Física y forma de la pelota
| # | Tarea | Estado |
|---|---|---|
| 4 | Parámetros clave: masa, gravedad, rebote, fricción, frenado al rodar | ⏳ |
| 5 | Encender detección continua (no atraviesa paredes) y aviso de contactos | ⏳ |
| 6 | Detectar "la pelota tocó el piso" (base del doble toque) | ⏳ |

### A3. Jugador ↔ pelota
| # | Tarea | Estado |
|---|---|---|
| 7 | Capas de colisión: la pelota no choca con la cápsula del jugador | ⏳ |
| 8 | Zona de toque (`Area3D`) delante de los pies | ⏳ |
| 9 | Patear (G2 pase / G3 tiro): dirección, ángulo y fuerza ajustables (`@export`) | ⏳ |
| 10 | G1 levantar: toque que sube la pelota a una altura fija | ⏳ |

### A4. Arco y arquero
| # | Tarea | Estado |
|---|---|---|
| 11 | Área de gol que reconozca a la pelota | ⏳ |
| 12 | Arquero: zona de atajada (pecho/rostro) y zona de desvío (costados) | ⏳ |
| 13 | Áreas de "fuera": a los costados y por sobre el arco (para decidir quién va al arco si sale) | ⏳ |

---

## B. VERSIÓN FINAL (después del testeo, siguiendo la arquitectura)
| Tema | Nota |
|---|---|
| Reordenar según la arquitectura | Pelota, jugador, arco y arquero como escenas propias en `entities/`; cancha en `levels/`; números en `data/`. |
| Reglas del 25 | Doble toque, reinicios de cadena, fuera y directo al arquero como módulos que escuchan los eventos de la pelota. |
| Rotación del arquero | Quién va al arco cuando hay falta o la pelota sale. |
| Pelota que sale del juego | Decidir si hay techo invisible. Idea: la pelota puede salir; se ve al que la pateó yendo a "buscarla", el PJ sale y el juego se reinicia. |
| Superficies tierra y calle | Después del cemento. Tierra: rebota poco, frena más, bote algo irregular. |
| Achicar la pelota | Al achicarla, reajustar fuerzas, alturas y frenados. |

## 🗄️ En el tintero (sin fecha, prioridad baja)
| Tema | Nota |
|---|---|
| Choque accidental entre jugadores | Solo si hace falta. Sin botón de empujar. |
| Efecto comba (Magnus) | Curva de la pelota con giro. Posible "adorno". |
| Resistencia del aire realista | Frenado según la velocidad al cuadrado. Por ahora basta con `Linear Damp`. |
| Plugins | Phantom Camera (cámaras) y Debug Draw 3D (ver vectores de pateo), cuando toque. |
