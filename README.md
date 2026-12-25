# StackFlow Security Lab

[![CI](https://github.com/krnlbash/stackflow-security-lab/actions/workflows/ci.yml/badge.svg)](https://github.com/krnlbash/stackflow-security-lab/actions/workflows/ci.yml)
[![Fuzzing](https://github.com/krnlbash/stackflow-security-lab/actions/workflows/fuzz.yml/badge.svg)](https://github.com/krnlbash/stackflow-security-lab/actions/workflows/fuzz.yml)
[![Static analysis](https://github.com/krnlbash/stackflow-security-lab/actions/workflows/analysis.yml/badge.svg)](https://github.com/krnlbash/stackflow-security-lab/actions/workflows/analysis.yml)
![C++17](https://img.shields.io/badge/C%2B%2B-17-00599C?style=flat&logo=cplusplus)
![License](https://img.shields.io/badge/License-MIT-green?style=flat)

An interactive C++17 program that shows how seven common memory bugs work and what stops each one. It started as my data structures project and I kept adding to it.

Every bug runs twice with the same input, once in an unsafe version and once in a fixed one, so you can see the difference.

## See it run

<p align="center"><img src="docs/demo-lab.svg" alt="StackFlow Security Lab banner and main menu" width="100%"></p>

One bug, unsafe version and fixed version side by side:

<p align="center"><img src="docs/demo-attack.svg" alt="One scenario: vulnerable versus hardened" width="100%"></p>

There's also a memory sandbox. Pick a write length and it shows which parts of the frame get overwritten:

<p align="center"><img src="docs/demo-sandbox.svg" alt="Memory sandbox: the overflow spreading across buffer, auth_flag, canary and saved return address" width="100%"></p>

## What's real and what's simulated

The main program is a simulation. It models a stack frame and a heap inside its own objects, so nothing in your process gets corrupted and it's safe to run.

The real bugs are in [`poc/`](poc/), six small C programs with actual undefined behaviour. CI builds them with Clang's AddressSanitizer and UBSan and fails if any of them runs clean. The format string bug doesn't have one yet. They trigger the bug and stop there, they aren't exploits.

## The attack catalogue

| ID | Weakness | CWE | Category | Built on | The one fix |
|----|----------|-----|----------|----------|-------------|
| A1 | Stack buffer overflow | CWE-121 | Spatial | `FixedArray` / `GuardedFrame` | `write_checked` rejects index ≥ capacity |
| A2 | Off-by-one write | CWE-193 | Spatial | `GuardedFrame` | strict `i < cap`, reserve the terminator slot |
| A3 | Use-after-free | CWE-416 | Temporal | `InstrumentedAllocator` | liveness check / owning `unique_ptr` |
| A4 | Double free | CWE-415 | Temporal | `InstrumentedAllocator` | track liveness, null after free (RAII) |
| A5 | Integer overflow → undersized alloc | CWE-190 | Arithmetic | `ExecQueue` sizing | checked multiply before allocating |
| A6 | Format string | CWE-134 | Injection | log handling | `printf("%s", input)`, never `printf(input)` |
| A7 | Saved return-address overwrite | CWE-787 | Control flow | `CallStack` / `GuardedFrame` | stack canary + NX + ASLR/PIE |

Full write-ups: [`docs/ATTACK_CATALOG.md`](docs/ATTACK_CATALOG.md) ·
threat model: [`docs/THREAT_MODEL.md`](docs/THREAT_MODEL.md).

## The five data structures

| Structure | Kind | Key operations | Role |
|-----------|------|----------------|------|
| `FixedArray<T,N>` | contiguous array | `write_checked` O(1), indexed access O(1) | the bounds-checked buffer |
| `CallStack` | linked LIFO stack | `push`/`pop` O(1) | models call frames for the return-address demo |
| `SnapshotList` | doubly-linked list | step O(1), `find_first_corruption` O(n) | browsable history of results |
| `ExecQueue<T>` | linked FIFO queue | `enqueue`/`dequeue` O(1) | ordered test / event feed |
| `AttackTree` | N-ary tree | DFS node/leaf/height O(n) | models the attack surface |

The stack, list and queue are linked nodes managed by hand. The tree keeps its children in a `std::vector`, and the simulated heap tracks blocks with a `std::unordered_map`.

Design notes and complexity: [`docs/DSA_DESIGN.md`](docs/DSA_DESIGN.md).

## Build and run

### Linux / macOS / Kali (recommended)

```bash
make            # build the lab and the test suite
make test       # run the unit tests
make run        # launch the interactive lab
make asan       # build the sanitizer proof-of-concepts
```

### Windows (MinGW-w64)

```bash
g++ -std=c++17 -O2 -Wall -Wextra -Iinclude src/main.cpp src/dsa/*.cpp src/attacks/*.cpp src/learn/*.cpp -o stackflow_lab.exe
```

The lab itself is portable C++17 and builds anywhere. The `poc/` sanitizer
proofs target a Linux toolchain (GCC/Clang with `-fsanitize=address,undefined`).

### Docker

If you don't want to install a compiler. The unit tests run while the image builds, so if it builds, they passed:

```bash
docker build -t stackflow-security-lab .
docker run --rm -it stackflow-security-lab      # interactive, full colour
```

### Developer tooling

```bash
make fuzz-smoke   # drive the fuzz harnesses over a built-in corpus (any compiler)
make fuzz         # coverage-guided libFuzzer run (needs clang); hardened code must survive
make coverage     # line-coverage report via gcov + gcovr (bin/coverage.html)
make cppcheck     # static analysis (gating in CI)
make tidy         # clang-tidy (advisory)
```

### The menu

```
[1] Attack catalogue (CWE, severity, data structure)
[2] Run all scenarios (vulnerable vs hardened)
[3] Run a single scenario
[4] Data-structure walkthrough (5 structures)
[5] Attack surface tree (N-ary tree)
[6] Telemetry table
[7] Learn mode (guided lessons)
[8] Spot the bug (quiz)
[9] Memory sandbox (try your own overflow)
[0] Exit
```

New to this? Start with **[7] Learn mode**. It has short lessons that explain each bug in plain English, show it happening and then show the fix. After that try **[9] Memory sandbox**, and **[8] Spot the bug** to test yourself. There's also a worksheet with an answer key in [`docs/LAB_GUIDE.md`](docs/LAB_GUIDE.md).

## Architecture

```
include/
  common.hpp              shared records
  core/
    Vulnerability.hpp     Vulnerability interface, VulnInfo, AttackResult
    Allocator.hpp         InstrumentedAllocator (temporal-safety shadow)
    Memory.hpp            GuardedFrame<Cap>, hex helpers
    Telemetry.hpp         process-wide counters
  dsa/                    FixedArray, CallStack, SnapshotList, ExecQueue, AttackTree
  attacks/Attacks.hpp     the seven scenario classes
src/
  main.cpp                interactive driver
  dsa/                    data-structure implementations
  attacks/                one translation unit per weakness + Registry
poc/                      real bugs, built with sanitizers in CI
tests/                    unit tests (data structures + every scenario)
```

Each scenario implements `Vulnerability` (`run_vulnerable()`, `run_hardened()`,
`info()`, `mitigation()`) and is registered in `make_attack_catalogue()`. See
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

## What CI checks

- Builds and runs the unit tests with both `g++` and `clang++`
- Runs every scenario once
- Builds each program in `poc/` with sanitizers and expects it to fail
- Fuzzes `FixedArray`, `ExecQueue` and `GuardedFrame` for 30 seconds each. That can find bugs, it doesn't prove there are none
- Runs `cppcheck`, which has to pass, and `clang-tidy`, which is only advice
- Builds the Docker image and runs it once

## Use it responsibly

This is for learning. The programs in `poc/` are broken on purpose, so only run them locally with a sanitizer, and don't reuse that code anywhere.

## License

[MIT](LICENSE)
