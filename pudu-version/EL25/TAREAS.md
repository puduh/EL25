# Tareas y decisiones — pudu-version/EL25

> Lista de trabajo de la versión de Pudú. Se avanza **una tarea a la vez**, con confirmación de Pudú en cada paso.
> Estado: ⏳ pendiente · 🔧 en progreso · ✅ hecha · 🗄️ en el tintero
> Las decisiones de diseño de esta lista se llevan al GDD (`docs/`) cuando el equipo las valide.

## Decisiones tomadas
| Fecha | Decisión |
|---|---|
| 2026-12-05 | **Todos los personajes son `CharacterBody3D`.** `pj2` (bloque) y `arquero` sin IA y sin controles: quietos. |
| 2026-12-05 | **La pelota no choca con el cuerpo del jugador.** Se relacionan por una **zona de toque** delante de los pies. Por ahora la zona de toque vive **dentro del script del PJ**; después se analiza si se separa. |
| 2026-12-05 | **Arquero:** por ahora solo una **zona de atajada centrada en la cara**. La zona de desvío (costados) queda para después. |
| 2026-12-05 | **"Fuera" = la pelota pasa por los lados o por arriba del arco**, es decir, pega en el muro del arco pero fuera del área de gol. Hoy es un muro para controlarlo mejor; después puede ser espacio vacío con solo el área que detecta. Si la pelota se va de la cancha por otro lado (costados de la cancha o por encima de todo), no es "fuera": **solo se reinicia el juego**. |
| 2026-12-05 | **Canchas de barrio, sin pasto:** cemento de calle, cancha de cemento y cancha de tierra. Cada superficie con su material físico. |
| 2026-12-05 | **Pelota:** hoy 0,6 m (greybox). Quedará más chica: los números se ajustan siempre según la pelota con que se trabaje. |
| 2026-12-05 | **Escenas de prueba:** todo lo que es testeo vive en `escenas/pruebas/<tema>/` (por ejemplo `escenas/pruebas/pelota/prueba_rebote.tscn`). Lo que funcione se saca después a la carpeta de escenas general. La estructura de esta versión la decide Pudú. ⚠️ **Posible cambio a la arquitectura de `main`** (hoy usa `entities/`): se revisa **en conjunto con el equipo**, no se cambia por separado. |
| 2026-12-05 | **Sin empujones.** Es todos contra el arquero (que va rotando): no hay botón de empujar. |

---

## A. TESTEO (greybox, para el miércoles y las pruebas de mecánica)

### A1. Cancha y personajes
| # | Tarea | Estado |
|---|---|---|
| 1 | Convertir `pj2` y `arquero` a `CharacterBody3D` (quietos, apoyados en el piso) | ✅ |
| 2 | Colisiones del piso y los muros a `BoxShape3D` | ✅ |
| 2b | Pelota como escena propia: `escenas/pruebas/pelota/pelota.tscn` | ✅ |
| 3 | Material físico **cemento** (`escenas/pruebas/pelota/cemento.tres`) y escena `prueba_rebote.tscn` | ✅ |

### A2. Pelota: física y forma (paso A)
| # | Tarea | Estado |
|---|---|---|
| 4 | Parámetros clave: masa 0,45 · rebote **0,6** (rebota al 66 % de la altura sobre cemento) · fricción 0,5 · frenado lineal 0,1 · frenado de giro 0,3 | ✅ |
| 5 | Script `pelota.gd`: detección continua, aviso de contactos, "tocó el piso", frenado al rodar, reinicio con tecla R o al caer del mapa. Despierta la pelota al golpearla (si estaba "dormida", ignoraba el golpe) | ✅ |
| 5b | Cuánto rueda: elegida la opción b → `frenado_rodando` 1,0 + frenado de giro 0,3: a 5 m/s recorre 6,2 m | ✅ |

### A3. Arco (paso B)
| # | Tarea | Estado |
|---|---|---|
| 6 | Área de gol que reconozca a la pelota (`escenas/pruebas/arco/arco.tscn`, señal `gol`) | ✅ |
| 7 | Área de "fuera" en el muro del arco (señal `fuera`) | ✅ |
| 8 | Si la pelota sale de la cancha por otro lado (más de 16 m del centro o más de 12 m de alto): reiniciar (`escenas/pruebas/partida/partida_prueba.gd`) | ✅ |

### A4. Arquero (paso C)
| # | Tarea | Estado |
|---|---|---|
| 9 | Zona de atajada centrada en la cara (`escenas/pruebas/arquero/arquero.tscn`, señal `atajada`). Un tiro bajo al cuerpo hoy solo rebota | ✅ |

### A5. Jugador ↔ pelota (pasos D y E)
| # | Tarea | Estado |
|---|---|---|
| 10 | PJ en su propia escena (`escenas/pruebas/pj/pj.tscn`) | ✅ |
| 11 | Zona de toque dentro del script del PJ (función `pelota_en_zona`); la pelota no choca con su cuerpo | ✅ |
| 12 | Golpes: **levantar** (J), **dominar** (K), **pasar** (L) y **rematar** (U) | ✅ |

### Controles y capas de choque (prueba)
| Tecla | Acción |
|---|---|
| WASD / flechas | Mover (W = hacia el arco) |
| Espacio | Saltar |
| J / K / L / U | Levantar / dominar / pasar / rematar |
| R | Reiniciar la pelota |

| Capa | Nombre | Quién está ahí |
|---|---|---|
| 1 | mundo | piso y muros |
| 2 | jugador | `pj` |
| 3 | pelota | `pelota` |
| 4 | personajes_quietos | `pj2` (bloque) y `arquero` |

La pelota choca con mundo y personajes quietos, **no** con el jugador. Las áreas (gol, fuera, atajada) solo miran la capa pelota.

### Prueba automática (2026-12-05)
| Prueba | Resultado |
|---|---|
| Levantar | sube 1,49 m (objetivo 1,6: el frenado del aire le quita un poco) |
| Dominar | 8 toques seguidos sin tocar el piso |
| Pasar al bloque | llega a 0,8 m del bloque y lo toca |
| Rematar desde el costado | gol |
| Tiro a la cara del arquero | atajada |
| Tiro al muro, fuera del arco | fuera |
| Pelota por encima de 12 m | reinicio |

---

## B. VERSIÓN FINAL (después del testeo, siguiendo la arquitectura)
| Tema | Nota |
|---|---|
| Reordenar según la arquitectura | Escenas propias para pelota, jugador, arco y arquero; cancha aparte; números en archivos de datos. |
| Reglas del 25 | Doble toque, reinicios de cadena, fuera y directo al arquero como módulos que escuchan los eventos de la pelota. |
| Rotación del arquero | Quién va al arco cuando hay falta o la pelota sale por el muro del arco. |
| Arquero: zona de desvío | A los costados: desvía la pelota hacia afuera. |
| Superficies tierra y calle | Después del cemento. Tierra: rebota poco, frena más, bote algo irregular. |
| Achicar la pelota | Al achicarla, reajustar fuerzas, alturas y frenados. |

## 🗄️ En el tintero (sin fecha, prioridad baja)
| Tema | Nota |
|---|---|
| Animación al salir la pelota | Cuando sale por los lados o por arriba: se ve al que la pateó yendo a "buscarla" antes de reiniciar. |
| Techo invisible | Decidir si hace falta. |
| Choque accidental entre jugadores | Solo si hace falta. Sin botón de empujar. |
| Efecto comba (Magnus) | Curva de la pelota con giro. Posible "adorno". |
| Resistencia del aire realista | Frenado según la velocidad al cuadrado. Por ahora basta con el frenado lineal. |
| Plugins | Phantom Camera (cámaras) y Debug Draw 3D (ver vectores de pateo), cuando toque. |
