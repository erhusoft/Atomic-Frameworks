<p align="center">
  <img alt="Atomic Frameworks" src="assets/atomic-frameworks-banner.jpg" width="100%">
</p>

# Atomic Frameworks

Índice central del **Atomic SDK**: pila de frameworks declarativos compatibles con **SwiftUI** para **macOS** y **Windows**, construida sobre el motor reactivo en C++20 `AtomicGraph`.

---

## Módulos

| Módulo | Capa | Descripción | Dependencias Atomic |
| :--- | :--- | :--- | :--- |
| [**AtomicGraph**](https://github.com/erhusoft/AtomicGraph) | Motor | Motor reactivo de atributos y dependencias en C++20 con ABI C y adaptador Swift | Ninguna |
| [**AtomicGraphics**](https://github.com/erhusoft/AtomicGraphics) | Gráficos | Geometría y dibujo 2D compatible con `CoreGraphics`. Motor 2D en GPU con **Skia** (Metal en macOS, Direct3D 12 en Windows), con CoreGraphics y Direct2D de respaldo | Ninguna |
| [**AtomicText**](https://github.com/erhusoft/AtomicText) | Texto | Tipografía y composición de texto compatible con `CoreText` (CoreText en macOS / DirectWrite en Windows) | `AtomicGraphics` |
| [**AtomicRender**](https://github.com/erhusoft/AtomicRender) | Renderizado | Conversión de listas de dibujo a contenido renderizado: con **Skia** en la GPU (`ATOMIC_SKIA=1`, hoy en macOS), o con CoreGraphics/CoreText en macOS y Direct2D/DirectWrite en Windows | Ninguna en macOS · `AtomicGraphics`, `AtomicText` en Windows |
| [**AtomicKit**](https://github.com/erhusoft/AtomicKit) | Plataforma | Ventanas, controles, eventos e integración compatible con `AppKit` (nativo en macOS / Win32 en Windows) | `AtomicGraphics`, `AtomicText` |
| [**AtomicCore**](https://github.com/erhusoft/AtomicCore) | Núcleo | Grafo de vistas, `GraphHost`, estado, entorno, preferencias, layout y display list | `AtomicGraph`, `AtomicGraphics`, `AtomicRender` |
| [**AtomicUI**](https://github.com/erhusoft/AtomicUI) | Interfaz | Vistas, controles, navegación, escenas y ventanas compatibles con SwiftUI | `AtomicGraph`, `AtomicCore`, `AtomicRender`, `AtomicKit`, `AtomicGraphics` |
| [**AtomicData**](https://github.com/erhusoft/AtomicData) | Datos | Modelado de datos y persistencia local sobre SQLite compatible con SwiftData | `AtomicCore`, `AtomicUI` |
| [**AtomicChart**](https://github.com/erhusoft/AtomicChart) | Gráficas | Gráficas declarativas compatibles con Swift Charts | `AtomicCore`, `AtomicUI` |

---

## Arquitectura

```text
           AtomicChart / AtomicData
                      │
                   AtomicUI
           ┌──────────┼──────────┐
       AtomicCore     │      AtomicKit
      ┌────┴─────┐    │     ┌────┴─────┐
AtomicGraph  AtomicRender   │          │
             (Win: ↓   ↓)   ↓          ↓
           AtomicGraphics  AtomicText
```

---

## Aplicaciones incluidas

- **`Gallery`**: catálogo interactivo de controles, layouts, gráficas (`AtomicChart`) y persistencia (`AtomicData`).
- **`GraphViewStudioUI`**: visualizador interactivo de grafos y flujos de código en `AtomicUI` (con soporte de comparación directa frente a SwiftUI nativo en macOS).

### Videos

Las dos apps corriendo con `AtomicUI` en Windows 11:

| Gallery (52 s) | GraphViewStudioUI (62 s) |
| --- | --- |
| [![Gallery](assets/videos/gallery.jpg)](assets/videos/gallery.mp4) | [![GraphViewStudioUI](assets/videos/graphviewstudio.jpg)](assets/videos/graphviewstudio.mp4) |

Clic en la imagen para ver el video (MP4, H.264).

---

## Benchmarks

Resultados de paridad frente a los frameworks de Apple en macOS 15.8.3:

| Comparación | Resultado | Detalle |
| --- | --- | --- |
| `AtomicGraph` vs `AttributeGraph` | 884 / 944 escenarios iguales (93,6 %) | [benchmarks/graph](benchmarks/graph/README.md) |
| `AtomicCore` / `AtomicUI` vs SwiftUI nativo | 4585 / 4590 casos iguales (99,9 %) | [benchmarks/ui](benchmarks/ui/README.md) |

Rendimiento en Apple M1 (media geométrica de 6 escenas; Windows en una máquina virtual ARM64):

| Comparación | Crear | Actualizar | Frame | Memoria | Detalle |
| --- | --- | --- | --- | --- | --- |
| AtomicUI Mac frente a SwiftUI | 1,20x más rápido | 0,80x | 0,83x | 24 % menos | [benchmarks/performance](benchmarks/performance/README.md) |
| AtomicUI Windows frente a AtomicUI Mac | 1,74x más lento | 2,15x más lento | 1,82x más lento | 25 % más | [benchmarks/performance](benchmarks/performance/README.md) |

---

## Clonar el workspace completo

Todos los módulos y apps resuelven sus dependencias mediante rutas locales relativas dentro de una misma carpeta raíz (`Atomic-Workspace/`). Clona primero todos los repositorios juntos:

**macOS (zsh / bash):**

```sh
mkdir -p Atomic-Workspace && cd Atomic-Workspace
for repo in Atomic-Frameworks AtomicGraph AtomicGraphics AtomicText AtomicRender AtomicKit AtomicCore AtomicUI AtomicData AtomicChart; do
  git clone "https://github.com/erhusoft/$repo.git"
done
```

**Windows (PowerShell):**

```powershell
mkdir Atomic-Workspace; cd Atomic-Workspace
foreach ($repo in "Atomic-Frameworks","AtomicGraph","AtomicGraphics","AtomicText","AtomicRender","AtomicKit","AtomicCore","AtomicUI","AtomicData","AtomicChart") {
  git clone "https://github.com/erhusoft/$repo.git"
}
```

## Estructura de carpetas esperada

Todos los módulos y aplicaciones resuelven sus dependencias por rutas relativas vecinas dentro de una misma carpeta raíz:

```text
Atomic-Workspace/
├── Atomic-Frameworks/
│   └── examples/
│       ├── Gallery/
│       └── GraphViewStudioUI/
├── AtomicGraph/
├── AtomicGraphics/
├── AtomicText/
├── AtomicRender/
├── AtomicKit/
├── AtomicCore/
├── AtomicUI/
├── AtomicData/
└── AtomicChart/
```

---

## Motor 2D: Skia

El dibujo 2D de las ventanas pasa a la GPU con **[Skia](https://skia.org)** (`chrome/m160`, Ganesh), a través de `AtomicGraphics` (`CSkia`) y `AtomicRender` (`SkiaLayerRenderer`). CoreGraphics y Direct2D siguen como respaldo.

| Sistema | Skia | Estado |
|---|---|---|
| macOS | Metal | Funciona en las ventanas de AtomicUI con `ATOMIC_SKIA=1`. Paridad: las mismas pruebas y probes que con CoreGraphics |
| Windows | Direct3D 12 (WARP si no hay GPU utilizable) | Compila y dibuja fuera de pantalla; falta conectarlo a las ventanas |

En macOS, con Skia, las 13 escenas de la prueba de la ventana (1400×850, animada en cada frame) llegan al tope de 100 fps. Esto es preliminar:

| Escena | CoreGraphics: CPU / fps | Skia: CPU / fps |
|---|---:|---:|
| studio (editor de grafos) | 127 % / 88 | 63 % / 100 |
| cards (sombras y degradados) | 135 % / 51 | 52 % / 100 |
| effects (blur y máscaras) | 83 % / 44 | 48 % / 100 |
| filters | 85 % / 10 | 49 % / 100 |
| heavyScroll | 183 % / 38 | 53 % / 100 |
| controls | 33 % / 100 | 43 % / 100 |

Skia no está encendido por defecto. Para probarlo, compila Skia una vez (`AtomicGraphics/Scripts/build-skia.sh` en macOS, `Scripts\build-skia-win.ps1` en Windows) y ejecuta la app con `ATOMIC_SKIA=1`. Sin Skia compilado, todo funciona como antes.

---

## Cómo compilar en macOS

En macOS, `AtomicUI` usa los frameworks nativos de Apple (`AppKit`, `CoreGraphics`, `CoreText`, `QuartzCore`) y las apps pueden compilarse tanto con **AtomicUI** (`ATOMIC_UI=1`) como con **SwiftUI nativo** (sin la variable).

### Requisitos
- macOS 15 o superior (Apple Silicon o Intel)
- Xcode 16+ (toolchain de Swift 6)
- CMake (`brew install cmake`)

### 1. Compilar la librería nativa de `AtomicGraph`

```sh
cd AtomicGraph
cmake -S . -B build-release -DCMAKE_BUILD_TYPE=Release
cmake --build build-release --target atg -j
```

Esto genera `AtomicGraph/build-release/libatg.a`, que enlaza el adaptador Swift.

### 2. Compilar y ejecutar las apps

**Con AtomicUI:**

```sh
# Gallery
cd Atomic-Frameworks/examples/Gallery
ATOMIC_UI=1 swift build -c release
.build/release/Gallery

# GraphViewStudioUI (acepta un mapa .json de ejemplo como argumento)
cd Atomic-Frameworks/examples/GraphViewStudioUI
ATOMIC_UI=1 swift build -c release
.build/release/GraphViewStudioUI Samples/taskflow.json
```

**Con SwiftUI nativo del sistema (solo macOS, para comparación):**

```sh
cd Atomic-Frameworks/examples/GraphViewStudioUI
swift build -c release
.build/release/GraphViewStudioUI
```

**Con Skia** (opcional; primero `AtomicGraphics/Scripts/build-skia.sh`):

```sh
cd Atomic-Frameworks/examples/GraphViewStudioUI
ATOMIC_UI=1 swift build -c release
ATOMIC_SKIA=1 .build/release/GraphViewStudioUI Samples/taskflow.json
```

> Si en macOS tienes seleccionado Command Line Tools en lugar de Xcode completo al correr `swift test`, antepone `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.

---

## Cómo compilar en Windows

En Windows **no existe SwiftUI ni AppKit nativos**, por lo que `ATOMIC_UI=1` es obligatorio y el stack enlaza los backends propios sobre **Win32**, **Direct2D** y **DirectWrite** (`AtomicGraphics`, `AtomicText`, `AtomicKit` y `AtomicRender`). Además se requiere el entorno de compilación MSVC/Clang + Windows SDK y el sistema de compilación nativo de SwiftPM (`--build-system native`).

### Requisitos
- Windows 11 (x64 o ARM64)
- Visual Studio 2022 con **Desktop development with C++**, **Windows 11 SDK** y **Clang/LLVM**
- CMake y Ninja
- Toolchain oficial de **Swift 6 para Windows** en el `PATH`

### 1. Abrir la consola con el entorno de Visual Studio

Usa **x64 Native Tools Command Prompt for VS 2022** (o **ARM64 Native Tools Command Prompt** según tu arquitectura) y verifica que `swift --version` y `cmake --version` respondan.

### 2. Compilar la librería nativa de `AtomicGraph`

```bat
cd AtomicGraph
cmake -S . -B build-release -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build-release --target atg
```

Esto genera `AtomicGraph\build-release\atg.lib`.

### 3. Compilar las apps con `ATOMIC_UI=1`

En **CMD**:

```bat
set ATOMIC_UI=1

REM Gallery
cd Atomic-Frameworks\examples\Gallery
swift build -c release --build-system native

REM GraphViewStudioUI
cd Atomic-Frameworks\examples\GraphViewStudioUI
swift build -c release --build-system native
```

En **PowerShell**:

```powershell
$env:ATOMIC_UI = "1"
swift build -c release --build-system native
```

> **Nota tras cambios en `AtomicGraph`:** si modificas cabeceras o la librería de `AtomicGraph`, recompila `build-release` y borra la carpeta `.build` de `AtomicCore`, `AtomicUI` y la app antes de volver a compilar.
