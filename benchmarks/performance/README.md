# Rendimiento: SwiftUI frente a AtomicUI

El mismo código de vistas ([examples/UIBenchmark](../../examples/UIBenchmark)) compilado tres veces: con SwiftUI en macOS, con AtomicUI en macOS y con AtomicUI en Windows. Medido el 31-12-2026.

- **Mac:** Apple M1, macOS 15, compilación release.
- **Windows:** Windows 11 ARM64 en una máquina virtual de Parallels, en el mismo M1, compilación release. Tiene menos núcleos y otro motor de dibujo, así que la comparación con el Mac es orientativa.

## Qué mide

| Medida | Qué es |
| --- | --- |
| Crear | Crear el `NSHostingView` y hacer su primer layout |
| Actualizar | Cambiar `rootView` y volver a hacer el layout (mediana de 200) |
| Frame | Una imagen completa de 800 x 600 con `ImageRenderer`: crear, hacer el layout y dibujar (mediana de 30) |
| Memoria | Memoria del proceso al terminar (footprint en Mac, private bytes en Windows) |

Cada escena corre en su propio proceso, 3 veces y alternando el orden; se toma la mediana. Es trabajo de CPU del framework: no mide el compositor de la ventana ni la GPU.

| Escena | Contenido |
| --- | --- |
| grid | 1000 celdas (25 x 40) de texto con fondo; cambian todas |
| list | 2000 filas con icono y texto; cambia una |
| text | 300 líneas con fuentes y estilos distintos; cambia una |
| shapes | 600 círculos con `offset`; se mueven todos |
| nested | Árbol de `HStack`/`VStack` de 6 niveles (729 hojas); cambian las hojas |
| controls | 200 controles (toggles, sliders, botones, campos); cambian algunos |

## Resultados

Tiempos en milisegundos; menos es mejor. En negrita, el más rápido en Mac.

### Actualizar

| Escena | SwiftUI Mac | AtomicUI Mac | AtomicUI Windows |
| --- | ---: | ---: | ---: |
| grid | 81,2 | **52,4** | 114,3 |
| list | **28,5** | 47,5 | 108,1 |
| text | **2,3** | 4,9 | 13,4 |
| shapes | **6,2** | 20,0 | 24,2 |
| nested | 130,8 | **64,9** | 165,5 |
| controls | **29,4** | 30,0 | 70,5 |

### Frame completo

| Escena | SwiftUI Mac | AtomicUI Mac | AtomicUI Windows |
| --- | ---: | ---: | ---: |
| grid | **106,7** | 126,1 | 231,2 |
| list | **382,8** | 527,3 | 815,2 |
| text | 32,7 | **19,7** | 44,5 |
| shapes | **15,1** | 47,4 | 80,7 |
| nested | **164,4** | 202,6 | 374,5 |
| controls | 189,3 | **152,5** | 272,1 |

### Crear

| Escena | SwiftUI Mac | AtomicUI Mac | AtomicUI Windows |
| --- | ---: | ---: | ---: |
| grid | 176,3 | **122,0** | 225,1 |
| list | **413,6** | 574,6 | 891,0 |
| text | 50,7 | **38,0** | 56,8 |
| shapes | **42,2** | 50,5 | 76,7 |
| nested | 214,3 | **163,6** | 362,0 |
| controls | 283,5 | **143,8** | 276,0 |

### Memoria (MB)

| Escena | SwiftUI Mac | AtomicUI Mac | AtomicUI Windows |
| --- | ---: | ---: | ---: |
| grid | 93,7 | **52,6** | 85,3 |
| list | **163,8** | 163,9 | 231,8 |
| text | 50,3 | **27,1** | 26,4 |
| shapes | 34,4 | **32,7** | 40,9 |
| nested | 87,6 | **81,0** | 112,0 |
| controls | **82,9** | 85,0 | 85,1 |

### Resumen (media geométrica de las 6 escenas)

| Medida | AtomicUI Mac frente a SwiftUI | AtomicUI Windows frente a AtomicUI Mac |
| --- | --- | --- |
| Crear | 1,20x más rápido | 1,74x más lento |
| Actualizar | 0,80x (20 % más lento) | 2,15x más lento |
| Frame | 0,83x (17 % más lento) | 1,82x más lento |
| Memoria | 24 % menos | 25 % más |

## Lectura

- En Mac, AtomicUI ya es más rápido que SwiftUI al crear vistas y al actualizar jerarquías grandes y anidadas (`grid` y `nested`, de 1,5x a 2x).
- Pierde en los cambios pequeños dentro de algo grande (`text` y `list`, donde cambia una sola fila) y en las formas con `offset` (`shapes`, unas 3x).
- En Windows va cerca de 2x detrás del Mac, dentro de una máquina virtual.

## Motor de estado

Dos apps que ejecutan la misma secuencia de acciones, sin dibujo: AtomicGraph frente al modelo de referencia nativo, mediana de 5 corridas en el mismo M1.

| Carga | Nativo (ms) | AtomicGraph (ms) | Relación |
| --- | ---: | ---: | ---: |
| equality-cut-burst (10 000 escrituras) | 7,77 | 24,07 | 0,32x |
| list-churn (3000 cambios de lista) | 741,47 | 1130,26 | 0,66x |
| chain-updates (5000 cambios de foco) | 5,09 | 23,32 | 0,22x |

## Reproducir

```bash
cd examples/UIBenchmark
swift build -c release
ATOMIC_UI=1 swift build -c release --scratch-path .build-atomic
./Scripts/run.py salida.json SwiftUI=.build/release/UIBenchmark AtomicUI=.build-atomic/release/UIBenchmark
```

En Windows, `swift build -c release` compila con AtomicUI; cada escena se corre con `UIBenchmark.exe --scene <nombre>`. Los datos de esta medición están en [results-2026-12-31.json](results-2026-12-31.json).
