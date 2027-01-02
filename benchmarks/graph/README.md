# AtomicGraph vs AttributeGraph — parity

How closely [AtomicGraph](https://github.com/erhusoft/AtomicGraph) matches Apple's `AttributeGraph`, the private engine under SwiftUI.

- **Reference:** `AttributeGraph` of **macOS 15.8.3**.
- **Suite:** 944 scenarios from the engine's parity suite. Each scenario runs on both engines and the outputs are compared exactly.
- **Date:** 2026-12-29.

---

## Before vs after (944 scenarios)

| Metric | Before | After (`8e5bf45`, release `v0.3.0`) | Change |
| :--- | :---: | :---: | :---: |
| **Equal scenarios (exact output)** | **882 / 944** (93.4 %) | **884 / 944** (93.6 %) | **+2** |
| **Known differences** | **62** | **60** | **−2** |
| **Unexpected differences** | **0** | **0** | 0 |
| **Trace-only differences** | **17** | **0** | **−17** |
| **C++ tests** | 75 / 75 | **75 / 75** | 0 failures |
| **Swift tests** | 85 / 85 | **85 / 85** | 0 failures |

**Re-run 2027-01-01** (public `b8e4e6f`, reads that are not brought up to date beforehand): the same **884 / 944**, 60 known, 0 trace-only, 0 unexpected; C++ tests 75 / 75, Swift tests **87 / 87**.

### What closed the gap

| Change | Public commit | What it closed |
| :--- | :---: | :--- |
| Full trace parity | `3a759b9` | The 17 trace-only differences → 0 |
| Reads inside the main-thread handler | `425f45a` | `read-in-the-handler` → 0 differences |
| Dead subgraph in `Subgraph.apply` | `8e5bf45` | `ask-a-dead-subgraph` → 0 differences |
| Documentation and release | `e22f6c1` · `v0.3.0` | Public release `v0.3.0` |

---

## The 60 remaining differences

All of them are known and kept on purpose.

| Group | Count | Why it stays this way |
| :--- | :---: | :--- |
| **D20** | **34** | The native engine **hangs, crashes with a bad access or aborts** (cycles of indirect attributes, dead attributes or subgraphs, invalidation inside callbacks or rules). AtomicGraph answers safely. |
| **D9 + D11 + D19 + D21** | **11** | On the native engine: reads of freed slots or memory without a generation check, corrupted bytes when returning the source of a part (D9), observers notified twice (D11), or a double slow-path resolve. In one case (`deadline-passed-before`) existing AtomicGraph test suites require the deadline check to work outside an update. |
| **D5 + D13 + D14 + D24** | **10** | AtomicGraph **avoids redundant work or is safer**: it compares content more deeply (arrays without `Equatable`, errors, nested closures), evaluates a part's `==` once instead of once per reader, returns `nil` in Swift instead of a sentinel attribute, and does not skip changes in dependencies. |
| **D10 + slot flags** | **5** | On the native engine the callback order of shared graphs depends on the bucket of an internal hash table; AtomicGraph uses a deterministic creation order. |

---

## Conclusion

- **~45 of the 60** remaining differences are bugs, hangs, use-after-free or internal artifacts of the native engine.
- **~15 of the 60** are internal hash-table ordering or deliberately cleaner / more efficient behaviour in AtomicGraph.
- On everything that defines correct behaviour and observable traces, AtomicGraph reaches the practical parity ceiling against `AttributeGraph` 15.8.3: **884 / 944 equal, 0 trace differences, 0 unexpected differences**.
