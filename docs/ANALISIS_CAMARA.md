# Análisis de cámara — 25 Street Soccer (v0.2)

> Estado: 💡 propuesta de Claude para la sección 11 del GDD. No es decisión: las notas finales las pone cada integrante después del greybox.
> Godot 4.7.2 stable. 1 unidad = 1 metro. Índice de documentos: `README.md`.
> **Actualización v0.2:** el juego es **3D** (GDD v0.8). La opción A (2D) queda solo como referencia; la decisión es entre B (lateral) y C (diagonal). Primera persona y tercera persona pegada al jugador quedan para la lista post-MVP (repeticiones o celebraciones).
> **Hoy (2026-12-23):** el juego parte con la cámara **lateral tipo TV** que sigue la pelota y F2 cambia entre varias; la lista vigente está en `pudu-version/EL25/CLAUDE.md`.
> **Ojo:** la escena de prueba de Pudú (`Testing3d.tscn`) usa una cancha de 30 × 30 m con el arco en z = −15. Los números de esta guía asumen 20 × 10 con el arco en x = +10: **no se copian tal cual**, se adaptan.
> Respuestas de Pudú que condicionan este análisis: controles **sin decidir** (se analizan teclado solo, mando y teclado + mouse), multijugador local **sin decidir**, cámara automática o rotable **sin decidir**, arte (modelos 3D o sprites) **sin decidir**.

---

## 0. La idea que explica casi todo

**La altura de la pelota se lee bien cuando la pelota viaja de lado respecto a la cámara, y se lee mal cuando viaja hacia la cámara o alejándose de ella.**

- Si la pelota cruza la pantalla de izquierda a derecha, "subir" es "subir en la pantalla". No hay duda.
- Si la pelota se aleja de la cámara (tiro desde atrás del jugador hacia el arco), "subir" y "alejarse" se ven **igual**: en ambos casos la pelota sube en la pantalla. El cerebro necesita una pista extra (sombra, tamaño, líneas del piso) para saber cuál de las dos pasó.

Por eso las vistas laterales (A, B, vista 4) leen la altura perfecto, y las vistas desde atrás (vistas 1, 2, 7, 8) la leen mal. Las diagonales (3, 5, 6) quedan al medio: necesitan ayudas visuales, pero baratas.

La segunda idea: **lo que tapa y lo que se solapa depende de lo baja que esté la cámara, no de que sea recta.** Una cámara recta pero alta (inclinada 35–45° hacia abajo) separa en la pantalla a dos jugadores alineados, porque el que está más lejos queda más arriba. El solapamiento de la vista 4 se debe sobre todo a que está a la altura de la cabeza.

---

## 1. Análisis de las imágenes

### 1.1 Las 8 vistas del greybox (complemento a la opinión de Pudú)

| Vista | Lo que ya anotó Pudú | Lo que agrego |
|---|---|---|
| **1** Ras de piso, mirando al arco | Dramática, el jugador tapa la pantalla | La pelota se aleja de la cámara en cada tiro → altura ambigua. **Uso posible:** solo como cámara de repetición o de celebración del gol, nunca para jugar. |
| **2** Sobre la cabeza, mirando al arco | Buena visión, difícil de tapar | En el cuadro de abajo la pelota está en el aire y su sombra queda lejos, corrida hacia un lado: es difícil saber qué sombra es de quién. Eso pasa porque el sol está inclinado (ver ayuda 3.1). |
| **3** Diagonal aérea leve | Buena distribución, pierde impacto | Es la base más sana para la opción C. El impacto se recupera con trucos puntuales (zoom, cámara lenta) en vez de acercar la cámara siempre. |
| **4** Lateral, sobre la cabeza | Se ve distancia al arco, solapa | Sube la cámara a 6–10 m inclinada hacia abajo y el solapamiento casi desaparece, sin perder la lectura lateral. Es una "transmisión de TV". |
| **5** Diagonal aérea cerca del arco | Buena perspectiva, más difícil para el arquero | Los muros cercanos a la cámara ocupan media pantalla (la cuña naranja). Hay que esconderlos (ver 3.4). |
| **6** Diagonal aérea lejos del arco | Clara, se ve el arco | Mi favorita para la opción C. Misma nota de los muros cercanos. |
| **7** 3a persona pegada al jugador | Espectacular, uno se luce | Al dominar (G1) la pelota sube **por encima del jugador** y se sale por arriba del cuadro. Además obliga a cámara rotable, controles relativos a la cámara y evitar que la cámara atraviese muros: es mucho código. Es incompatible con multijugador en la misma pantalla. |
| **8** 1a persona | Luce el ambiente | No te ves los pies ni la pelota al dominar. Choca de frente con G1. **Descartar para jugar** (post-MVP como repetición). |

### 1.2 Referencia lateral (estilo "Head Soccer" / "Soccer Physics")

Funciona porque:
- La pelota siempre viaja de lado → altura perfecta.
- El **horizonte** (línea donde termina el pasto y empieza la tribuna) y el **travesaño** sirven de regla: sabes si la pelota va a la altura de la cabeza.
- Los jugadores son grandes en pantalla → una chilena se vería clarísima.

No funciona para: ángulos. Todo pasa sobre una línea. Por eso se descartó.

### 1.3 Referencia cenital inclinada (estilo "Pixel Cup Soccer")

Funciona porque:
- Las **líneas de la cancha** dan referencia de posición en el piso.
- La pelota tiene **sombra propia** y una **estela** (los puntitos) que muestra la trayectoria → se lee la altura aunque la cámara esté arriba.
- Se apunta en 360° sobre el piso → pases precisos.

No funciona para: espectáculo. Los jugadores son chicos; una chilena se vería como un garabato.

Ojo: ese juego es **2D que finge altura**. Ver la sección 6.

---

## 2. Configuración inicial en Godot 4.7.2

### 2.1 Coordenadas que asumo para la escena de prueba

Para que los números sirvan tal cual, alineen la escena así:
- El **centro de la cancha** está en el origen (0, 0, 0). El piso está en y = 0.
- El **largo** (20 m) va en el eje **X**: de x = −10 a x = +10.
- El **ancho** (10 m) va en el eje **Z**: de z = −5 a z = +5.
- El **arco** está contra el muro de **x = +10**, centrado en z = 0.
- **Y** es hacia arriba.

### 2.2 Un mismo "rig" de cámara para B y C

"Rig" = un pequeño armazón de nodos que sostiene la cámara. Se separa en 3 nodos para que cada uno haga **una sola cosa** (igual que la regla "una escena = una cosa"):

```
CameraRig      (Node3D)   ← DÓNDE mira. Es lo único que se mueve si la cámara sigue a la pelota.
└── Pivot      (Node3D)   ← DESDE QUÉ ÁNGULO mira (giro horizontal y vertical).
    └── Camera3D           ← A QUÉ DISTANCIA está y qué LENTE usa (FOV o tamaño).
```

Ventaja: para cambiar el ángulo tocas solo `Pivot`; para alejar tocas solo la `position` de `Camera3D`; para seguir la pelota mueves solo `CameraRig`. Nunca se mezclan.

Ubicación según la arquitectura: `entities/camera_rig/camera_rig.tscn`. Se instancia dentro de la escena de la cancha.

### 2.3 Escena de prueba completa

```
CameraTest (Node3D)
├── WorldEnvironment            (cielo y luz ambiente)
├── Sun (DirectionalLight3D)    (el "sol")
├── Field (Node3D)
│   ├── Floor      (StaticBody3D → MeshInstance3D + CollisionShape3D)
│   ├── WallNorth  (StaticBody3D → MeshInstance3D + CollisionShape3D)   z = −5
│   ├── WallSouth  (StaticBody3D → MeshInstance3D + CollisionShape3D)   z = +5
│   ├── WallWest   (StaticBody3D → MeshInstance3D + CollisionShape3D)   x = −10
│   ├── WallEast   (StaticBody3D → MeshInstance3D + CollisionShape3D)   x = +10 (muro del arco)
│   └── Goal       (Node3D o StaticBody3D)                             x = +10
├── Player   (cilindro verde)
├── Block    (cilindro verde, jugador 2)
├── Keeper   (cilindro verde, arquero)
├── Ball     (RigidBody3D, esfera)
├── CameraRig_B  (rig de la opción B)
│   └── Pivot
│       └── Camera3D
└── CameraRig_C  (rig de la opción C)
    └── Pivot
        └── Camera3D
```

**Cómo comparar sin código:** las dos cámaras viven en la misma escena. En el Inspector de cada `Camera3D` está la casilla **Current**: solo una puede estar marcada; esa es la que se usa al apretar F6 (correr escena actual). En el editor, la casilla **Preview** que aparece arriba del visor 3D al seleccionar una cámara te muestra lo que esa cámara ve sin correr el juego.

### 2.4 Opción B — lateral

**Perspectiva u ortogonal**
- *Ortogonal* = sin perspectiva: las cosas no se achican con la distancia. Es como un plano técnico.
- *Perspectiva* = como un ojo o una cámara de fotos: lo lejano se ve más chico.
- **Recomiendo perspectiva con FOV bajo (40).** Como todo se mueve en un solo plano, la lectura de altura es igual de buena con las dos, pero la perspectiva da volumen a la luz y a la chilena. Usen ortogonal solo si quieren que se vea "como 2D".
- *FOV* (campo de visión) = cuánto abarca el lente, en grados. Bajo (30–45) = teleobjetivo: menos deformación, se ve "de TV". Alto (75, el valor por defecto) = gran angular: deforma los bordes.

**Valores (en el Inspector)**

| Nodo | Propiedad | Valor | Por qué |
|---|---|---|---|
| `CameraRig_B` | Transform → Position | (0, 1.5, 0) | Mira al plano de juego (z = 0) a la altura del pecho. |
| `Pivot` | Transform → Rotation | (−6, 0, 0) | Apenas mirando hacia abajo, para ver un poco el piso. |
| `Camera3D` | Transform → Position | (0, 0, 15) | 15 m de distancia, del lado del muro z = +5. |
| `Camera3D` | Projection | Perspective | Ver arriba. |
| `Camera3D` | FOV | 40 | Con 15 m de distancia muestra ~19 m de ancho y ~11 m de alto: **cabe casi toda la cancha sin mover la cámara**. |
| `Camera3D` | Keep Aspect | Keep Height (por defecto) | El FOV manda sobre la altura visible; en pantallas más anchas se ve más de lado, no menos de arriba. |

Si prefieren ortogonal: `Projection = Orthogonal`, `Size = 11` (son 11 m de alto visibles; con pantalla 16:9 son ~19,5 m de ancho). En ortogonal la distancia no cambia el tamaño, pero la cámara igual debe estar fuera del muro.

**Obligatorio en B:**
1. **Esconder el muro z = +5** (el que queda entre la cámara y la cancha): selecciona su `MeshInstance3D` y desmarca **Visible**. El `CollisionShape3D` sigue funcionando: la pelota rebota igual, solo que no lo ves. Este truco se llama "cuarta pared".
2. **Encerrar el movimiento en el plano z = 0:**
   - En `Ball` (RigidBody3D) → sección **Axis Lock**: marcar `Linear Z`, `Angular X` y `Angular Y`. Así la pelota no se va hacia adelante/atrás y solo gira como rueda vista de lado.
   - Player, Block y Keeper se ubican en z = 0, y al pedirle el movimiento a la IA se indica "el jugador nunca se mueve en Z".
3. La parte de abajo de la pantalla puede verse vacía (la cámara mira más allá del borde del piso). Alarguen el piso 3–4 m hacia la cámara, como una vereda.

### 2.5 Opción C — diagonal estilo transmisión

**Recomiendo perspectiva con FOV bajo (40)**, como las transmisiones de fútbol: el teleobjetivo hace que un jugador mida casi lo mismo en todo el campo (más fácil apuntar), pero conserva profundidad (más espectáculo que ortogonal). En ortogonal la ambigüedad "¿sube o se aleja?" es aún peor, porque se pierde la pista de tamaño.

| Nodo | Propiedad | Valor | Por qué |
|---|---|---|---|
| `CameraRig_C` | Position | (0, 0, 0) | Mira al centro de la cancha, a nivel del piso. |
| `Pivot` | Rotation | (−38, −25, 0) | −38 = inclinación hacia abajo (evita solapamientos). −25 = giro que corre la cámara hacia atrás del atacante: el arco queda arriba a la derecha (como la vista 6). |
| `Camera3D` | Position | (0, 0, 18) | 18 m de "brazo". Queda ~11 m de alto y ~14 m de distancia horizontal. |
| `Camera3D` | Projection | Perspective | |
| `Camera3D` | FOV | 40 | |
| `Camera3D` | Keep Aspect | Keep Height | |

Ajuste fino, de a un número a la vez:
- ¿Se corta la cancha? → sube `Camera3D` z a 20, o FOV a 45.
- ¿Los jugadores se solapan? → `Pivot` rotation X más negativo (−45).
- ¿Se ve muy "mapa"? → `Pivot` rotation X menos negativo (−30) o FOV 35 y z 20.
- ¿Quieres probar la diagonal más marcada? → `Pivot` rotation Y a −40.

**Obligatorio en C:** esconder los muros que quedan **entre la cámara y la cancha**. Con estos valores son `WallSouth` (z = +5) y `WallWest` (x = −10). Un muro de 3 m tapa una franja de ~3 m de cancha detrás de él vista desde 11 m de alto. Mismo truco: desmarcar **Visible** en su `MeshInstance3D`. Alternativas: muros cercanos de 1 m de alto, o material semitransparente.

### 2.6 Seguir la acción sin código complicado

**Paso 0 (recomendado para empezar): no seguir nada.** La cancha mide 20 × 10. Con los valores de arriba **cabe entera en pantalla** en B y en C. Cámara fija = cero código, cero mareo y sirve igual si después agregan multijugador local. Solo pasen al paso 1 si en la prueba los jugadores se ven demasiado chicos.

**Paso 1: seguir a la pelota con un script cortito en `CameraRig`.** Se le pide a la IA así (lógica en palabras, sin código):
- El `CameraRig` tiene una variable exportada `target` donde se arrastra la `Ball`.
- Cada frame, el rig se acerca **suavemente** a la posición de la pelota (no salta: recorre una fracción del camino, por ejemplo con un valor `follow_speed` exportado de ~4).
- **Solo copia X** (opción B) o **X y Z** (opción C). **Nunca copia la altura (Y).**
- Se limita a un rango (por ejemplo X entre −4 y 4) para no mostrar el vacío fuera de la cancha.

Son unas 10 líneas. ⚠️ La regla de "nunca copiar Y" es crítica: si la cámara sube con la pelota, la pelota queda siempre a la misma altura en pantalla y **se pierde por completo la lectura de altura**. Por eso no sirve el atajo sin código de poner un `RemoteTransform3D` en la pelota: copia la posición entera, incluida la altura.

**Si algún día quieren más (zonas muertas, cortes de cámara, mezclas):** existe un complemento gratuito llamado *Phantom Camera*. No lo recomiendo para el MVP: es una dependencia más que aprender y mantener entre tres personas.

---

## 3. Ayudas visuales mínimas para leer la altura

| # | Ayuda | B | C | Costo |
|---|---|---|---|---|
| 3.1 | **Sol casi vertical.** `Sun` → Rotation (−85, 0, 0) y `Shadow → Enabled` activado (viene apagado por defecto). La sombra cae **justo debajo** de la pelota y de los jugadores. | Útil | **Imprescindible** | 0 código · 2 min |
| 3.2 | **Franjas de altura en el muro del fondo** a 1 m (rodilla), 1,8 m (cabeza) y 2 m (travesaño). Cajas finas de otro color pegadas al muro. Funcionan como regla. | **Imprescindible** | Útil (solo en el muro del arco) | 0 código · 15 min |
| 3.3 | **Líneas o cuadrícula en el piso** (cajas muy delgadas, o una textura de cuadros en el material del piso). Dan referencia de dónde está la sombra. | Poco útil | **Imprescindible** | 0 código · 15–30 min |
| 3.4 | **Esconder muros cercanos a la cámara** (ver 2.4 y 2.5). | **Imprescindible** | **Imprescindible** | 0 código · 5 min |
| 3.5 | **Sombra falsa que se achica y aclara con la altura** (un disco oscuro que siempre está en el piso bajo la pelota). La sombra real de un sol vertical no cambia de tamaño; esta sí, y el cerebro lee "más chica = más alta". | No hace falta | Opcional, mejora mucho | Poco código (~15 líneas) · 1 h |
| 3.6 | **Línea vertical pelota → piso** (un cilindro delgado que se estira). Lectura exacta; ideal como modo práctica o para el greybox. | No | Opcional | Poco código · 1 h |
| 3.7 | **Estela de la pelota** (como los puntitos de Pixel Cup Soccer). Muestra la curva del tiro. | Opcional | Opcional | Configuración de nodos, sin código o casi · 1–2 h de ajuste |
| 3.8 | **Flecha de apuntado en el piso** bajo el jugador. | No aplica | Necesaria para el pase | Poco código · 1 h |
| 3.9 | **Marca de caída** (dónde va a aterrizar la pelota). | No | Después del MVP | Código medio (predecir la física) · ⚠️ fuera de alcance del MVP |

**Mínimo para el greybox:** B = 3.2 + 3.4. C = 3.1 + 3.3 + 3.4. Todo sin código, menos de una hora.

---

## 4. Notas por opción (1 a 5)

> Son **estimaciones de Claude** para orientar. Según el GDD, cada integrante pone sus propias notas después de probar.

### A. 2D lateral (solo referencia, el juego es 3D)
- **a) Altura: 5.** La pelota siempre cruza de lado; el piso y el travesaño son regla.
- **b) Pase: 2.** Puedes calibrar fuerza y altura con precisión, pero solo sobre una línea: el bloque tiene que estar adelante o atrás, nunca en ángulo.
- **c) Chilena: 4.** El perfil lateral es *el* ángulo icónico de una chilena. Pierde un punto porque todo el impacto depende de animación 2D cuadro a cuadro (costo de arte).
- **d) Esfuerzo: 4.** La física 2D de Godot es la más simple. Pero es otra familia de nodos: nada se reutiliza si después cambian.

### B. Lateral 3D
- **a) Altura: 5.** Igual que A, más las franjas del muro.
- **b) Pase: 2.** Mismo límite que A. Es la trampa escondida: **B se ve 3D pero juega como 2D.** Si A se descartó por no poder hacer goles en ángulo, B tiene el mismo problema.
- **c) Chilena: 5.** Perfil lateral + luz 3D + la posibilidad de un corte de cámara barato.
- **d) Esfuerzo: 4.** Pocos ajustes (bloqueo de ejes, muro escondido). Nada de controles relativos a la cámara.

### C. Diagonal 3D
- **a) Altura: 4 con ayudas (2 sin ayudas).** La diagonal mezcla "sube" con "se aleja". Con sol vertical y cuadrícula en el piso se lee bien; sin ellas es la peor de las tres.
- **b) Pase: 4.** Se apunta en 360° sobre el piso. Con mando o mouse es un 5; con teclado solo es un 3 (solo 8 direcciones) y casi obliga al "pase asistido" (pregunta abierta en el GDD).
- **c) Chilena: 3.** Desde 11 m de alto se ve chica. Sube a 4–5 con trucos: zoom, cámara lenta o una cámara lateral que se activa solo durante la chilena (ver recomendación).
- **d) Esfuerzo: 3.** Suma: controles relativos a la cámara, flecha de apuntado, ayudas visuales, muros escondidos. Nada difícil, pero son más piezas.

---

## 5. Riesgos que no se ven a primera vista

### Generales (todo lo 3D)
- **La pelota atraviesa cosas.** Una pelota rápida puede pasar a través del arco o de un muro delgado de un frame al siguiente. Solución sin código: en `Ball` activar **Continuous CD**.
- **Tirones (jitter) al seguir la pelota.** La física corre a 60 veces por segundo y el monitor puede ir a 144: la cámara "salta". Solución sin código: **Project Settings → Physics → Common → Physics Interpolation** activado.
- **La cámara que sigue la altura** borra la lectura de altura (ver 2.6).

### B
- **Juega como 2D:** se desperdician los 10 m de ancho de la cancha. Bloque y arquero deben estar en la misma línea.
- **Tentación de "agregarle un poquito de profundidad"** después. Si pasa, terminan en C sin haberla diseñado.
- **El cuerpo del jugador tapa al bloque** cuando están en el mismo plano y uno pasa delante del otro.

### C
- **Controles relativos a la cámara.** Con la cámara girada −25°, si "arriba" mueve al jugador hacia −Z del mundo, en pantalla se ve como una diagonal rara. Hay que pedirle a la IA que gire la dirección del input según el giro de la cámara (una línea). Si la cámara fuera rotable por el jugador, esto es obligatorio y además se complica.
- **Teclado solo = 8 direcciones.** No alcanza para apuntar fino a un bloque en ángulo sin asistencia.
- **Sprites 2D + cámara rotable = caro.** Si los personajes son dibujos (Sprite3D) y la cámara gira, hay que dibujar cada personaje en 8 direcciones. Con cámara fija bastan 1 o 2.
- **Cámara pegada al jugador (vistas 7 y 8)** cierra la puerta al multijugador en la misma pantalla (solo quedaría pantalla dividida, que es cara).

---

## 6. ¿Sprites 2D en un mundo con ilusión 3D cuentan como 3D?

Depende de con qué nodos se construya:

1. **Nodos 3D + personajes como `Sprite3D`** (dibujos planos dentro de un mundo 3D; con la opción *Billboard* siempre miran a la cámara). → **Es 3D.** Toda la configuración de C aplica igual. La física de la pelota (rebote, gravedad, altura) la hace Godot gratis. ✅ Viable para el equipo.
2. **Nodos 2D fingiendo altura** (como Pixel Cup Soccer): el "piso" es la pantalla y la altura es un número que ustedes inventan y dibujan desplazando la pelota hacia arriba y dibujando su sombra aparte. → **Es 2D.** Hay que programar a mano la gravedad, el rebote, la sombra, y si la pelota está a la altura de la cabeza o del pecho para cada toque. ⚠️ Mucho código propio y muchos bugs posibles. Supera el alcance de 8 h/semana. **Alternativa más simple:** la opción 1, que se ve casi igual.

Conclusión: con el juego ya decidido como 3D, la decisión de arte (modelos o sprites) puede esperar, siempre que la cámara no sea rotable.

---

## 7. Resumen

| Opción | a) Altura | b) Pase | c) Chilena | d) Esfuerzo (5 = poco) | Promedio a–c |
|---|---|---|---|---|---|
| A. 2D lateral (referencia) | 5 | 2 | 4 | 4 | 3,7 |
| B. Lateral 3D | 5 | 2 | 5 | 4 | **4,0** |
| C. Diagonal 3D | 4* | 4 | 3 | 3 | 3,7 |

\* Con sol vertical y cuadrícula en el piso. Sin ellas, 2.

**⚠️ Contradicción de la regla de decisión:** aplicando la regla del GDD tal cual (mejor promedio a–c sin ser peor que 3 en d), **gana B**. Pero B tiene el mismo problema que hizo descartar A: no permite ángulos. Por eso el GDD agrega la **pregunta 5: "¿Permite jugadas en ángulo y usar el ancho de la cancha?"** como filtro (si es "no", la opción queda fuera). Con ese filtro, B queda fuera y **gana C**.

**Recomendación: C, híbrida y por etapas.**
1. **Greybox:** cámara C **fija** (rig con `Pivot` en −38/−25, FOV 40, brazo 18), sol vertical, cuadrícula en el piso, muros cercanos escondidos. Cero código de cámara.
2. Probar en paralelo la cámara B en la misma escena (casilla *Current*) para que el equipo compare, como pide el GDD.
3. **Solo si hace falta:** seguir a la pelota en X y Z, nunca en Y.
4. **Fase 9 (chilena):** una segunda `Camera3D` lateral y baja que se activa durante la chilena, con cámara lenta. Así se aprovecha la vista 1 (ras de piso) y el perfil lateral de B justo donde más luce, sin pagar su costo el resto del partido.
