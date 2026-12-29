# Atomic Frameworks

Repository index for the **Atomic SDK** — a native, SwiftUI-compatible declarative UI framework stack for **macOS** and **Windows**, powered by a clean-room C++ reactive dependency graph engine (`AtomicGraph`).

> This repository serves as the central overview and status index for the individual modules that make up the Atomic SDK.

---

## Repositories

| Module | Layer | Description | Status |
| :--- | :--- | :--- | :--- |
| [**AtomicGraph**](https://github.com/erhusoft/AtomicGraph) | Engine | C++11 reactive attribute/dependency graph engine with C and Swift ABIs | Public · Apache-2.0 |
| [**AtomicCore**](https://github.com/erhusoft/AtomicCore) | Core | Fundamental runtime, state, and layout primitives | Public · In progress |
| [**AtomicUI**](https://github.com/erhusoft/AtomicUI) | UI | Declarative SwiftUI-compatible view layer and APIs | Public · In progress |
| [**AtomicRender**](https://github.com/erhusoft/AtomicRender) | Rendering | Scene graph, display list, and render pipeline integration | Public · In progress |
| [**AtomicGraphics**](https://github.com/erhusoft/AtomicGraphics) | Graphics | 2D graphics and drawing backend abstraction (macOS & Windows) | Public · In progress |
| [**AtomicText**](https://github.com/erhusoft/AtomicText) | Text | Text layout, shaping, and typography | Public · In progress |
| [**AtomicKit**](https://github.com/erhusoft/AtomicKit) | Kit | Platform controls, windowing, and app integration | Public · In progress |
| [**AtomicChart**](https://github.com/erhusoft/AtomicChart) | Charts | Declarative data visualization and charting components | Public · In progress |
| [**AtomicData**](https://github.com/erhusoft/AtomicData) | Data | State persistence and data modeling utilities | Public · In progress |

---

## Architecture Overview

```text
AtomicKit / AtomicChart / AtomicData
                │
            AtomicUI
                │
           AtomicCore
        ┌───────┴───────┐
  AtomicRender    AtomicGraph (C++11 / C & Swift ABI)
    ┌───┴───┐
AtomicGraphics  AtomicText
