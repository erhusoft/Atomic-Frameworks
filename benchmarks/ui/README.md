# AtomicCore / AtomicUI vs SwiftUI — parity

How closely [AtomicCore](https://github.com/erhusoft/AtomicCore) and [AtomicUI](https://github.com/erhusoft/AtomicUI) match native SwiftUI.

- **Method:** a probe suite of small apps. The same view code runs with native SwiftUI and with AtomicUI, and the outputs are compared case by case.
- **Reference:** native SwiftUI on **macOS 15.8.3**, same Mac.

---

## Results

| Run | Cases equal | Differences |
| :--- | :---: | :---: |
| **2026-12-31** (latest) | **4580 / 4590** (99.8 %) | **10** |
| 2026-12-27 (AtomicCore `965d4d8`, AtomicUI `94bb1f6`) | 4467 / 4524 (98.7 %) | 57 |

The 2026-12-27 result was reached through 4455 → 4465 → 4467.

### By group

| Group | 2026-12-27 | 2026-12-31 |
| :--- | :---: | :---: |
| `closing` | 14 differences | **51 of 51 equal** |
| `transitions` | 16 | **62 of 62** |
| `order` | 18 | **78 of 79** (1 explained) |
| `lifecycle` + `nesting` | 6 | **3** (explained, in `nesting`) |
| `random-identity`, `changes` | 1 + 1 | 1 + 1 (the same) |
| `restaurant` (4 apps) | 1 | **62 of 62** |
| `stacks`, `random-grids`, `random-layout`, `lazy-grids`, `hits`, `empties`… | equal | equal |
| `controls-*` (added 2026-12-29) | did not exist | **53 of 57**, 4 new differences |

### What the groups measure

- **`order`** — when layout, preferences and `path(in:)` are called.
- **`transitions`** — `onDisappear` order with transitions.
- **`closing`** — `onDisappear` order when the window closes after a change.
- **`lifecycle` / `nesting`** — appear order among sibling views.

These differences are call order only: nothing visible on screen changes.

---

## The 4 new differences (2026-12-31)

- **Slider (3 cases):** on release, SwiftUI reports the end of editing (`onEditingChanged(false)`) before the value's `onChange`; AtomicUI does it the other way round.
- **List with dynamic rows (1 case):** SwiftUI makes the rows appear in order `r1 r2 r3`; AtomicUI makes `r2` appear first.

---

## Method note

SwiftUI's reference was recorded again on 2026-12-31 on the same Mac. `random-layout` must be recorded with **overlay scroll bars**: with classic scroll bars SwiftUI reserves 15 px for the bar and 16 false differences show up; with overlay bars the result is 644 of 644.
