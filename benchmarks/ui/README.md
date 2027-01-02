# AtomicCore / AtomicUI vs SwiftUI — parity

How closely [AtomicCore](https://github.com/erhusoft/AtomicCore) and [AtomicUI](https://github.com/erhusoft/AtomicUI) match native SwiftUI.

- **Method:** a probe suite of small apps. The same view code runs with native SwiftUI and with AtomicUI, and the outputs are compared case by case.
- **Reference:** native SwiftUI on **macOS 15.8.3**, same Mac.

---

## Results

| Run | Cases equal | Differences |
| :--- | :---: | :---: |
| **2027-01-01** (latest) | **4585 / 4590** (99.9 %) | **5** |
| 2026-12-31 | 4580 / 4590 (99.8 %) | 10 |
| 2026-12-27 (AtomicCore `965d4d8`, AtomicUI `94bb1f6`) | 4467 / 4524 (98.7 %) | 57 |

The 2026-12-27 result was reached through 4455 → 4465 → 4467.

### By group

| Group | 2026-12-27 | 2026-12-31 | 2027-01-01 |
| :--- | :---: | :---: | :---: |
| `closing` | 14 differences | **51 of 51 equal** | 51 of 51 |
| `transitions` | 16 | **62 of 62** | 62 of 62 |
| `order` | 18 | 78 of 79 (1 explained) | **79 of 79** |
| `lifecycle` + `nesting` | 6 | **3** (explained, in `nesting`) | 3 (the same) |
| `random-identity`, `changes` | 1 + 1 | 1 + 1 (the same) | 1 + 1 (the same) |
| `restaurant` (4 apps) | 1 | **62 of 62** | 62 of 62 |
| `stacks`, `random-grids`, `random-layout`, `lazy-grids`, `hits`, `empties`… | equal | equal | equal |
| `controls-*` (added 2026-12-29) | did not exist | 53 of 57, 4 new differences | **57 of 57** |

### What the groups measure

- **`order`** — when layout, preferences and `path(in:)` are called.
- **`transitions`** — `onDisappear` order with transitions.
- **`closing`** — `onDisappear` order when the window closes after a change.
- **`lifecycle` / `nesting`** — appear order among sibling views.

These differences are call order only: nothing visible on screen changes.

---

## What changed on 2027-01-01

- **`order`, "shown over it":** on a redraw SwiftUI measures the content, then evaluates its preference and the view of `overlayPreferenceValue`, then places the content. AtomicUI now does the same: the drawing reads the overlay without bringing it up to date first (AtomicGraph `Attribute.unprefetchedValue`).
- **`controls-*`:** the 4 differences of 2026-12-31 (Slider end of editing before `onChange`, the order in which List rows appear) are gone.
- **`random-identity`:** an intermittent difference came from the probe reading too early while departures were still being delivered in debug builds; the probe now waits longer. No departure was lost.

---

## Method note

SwiftUI's reference was recorded again on 2026-12-31 on the same Mac. `random-layout` must be recorded with **overlay scroll bars**: with classic scroll bars SwiftUI reserves 15 px for the bar and 16 false differences show up; with overlay bars the result is 644 of 644.
