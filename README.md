# Atomic Frameworks

Repository index for the **Atomic SDK** — a native, SwiftUI-compatible declarative UI framework stack for **macOS** and **Windows**, powered by a clean-room C++ reactive dependency graph engine (`AtomicGraph`).

> This repository serves as the central overview and status index for the individual modules that make up the Atomic SDK.

---

## Repositories

| Module | Layer | Description | Status |
| :--- | :--- | :--- | :--- |
| [**AtomicGraph**](https://github.com/erhusoft/AtomicGraph) | Engine | C++11 reactive attribute/dependency graph engine with C and Swift ABIs | Public · Apache-2.0 |
| **AtomicCore** | Core | Fundamental runtime, state, and layout primitives | Private · In progress |
| **AtomicUI** | UI | Declarative SwiftUI-compatible view layer and APIs | Private · In progress |
| **AtomicRender** | Rendering | Scene graph, display list, and render pipeline integration | Private · In progress |
| **AtomicGraphics** | Graphics | 2D graphics and drawing backend abstraction (macOS & Windows) | Private · In progress |
| **AtomicText** | Text | Text layout, shaping, and typography | Private · In progress |
| **AtomicKit** | Kit | Platform controls, windowing, and app integration | Private · In progress |
| **AtomicChart** | Charts | Declarative data visualization and charting components | Private · In progress |
| **AtomicData** | Data | State persistence and data modeling utilities | Private · In progress |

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
