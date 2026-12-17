# caelum-rtl-mutator

[![CI](https://github.com/sohamm-khadse/caelum-rtl-mutator/actions/workflows/ci.yml/badge.svg)](https://github.com/sohamm-khadse/caelum-rtl-mutator/actions/workflows/ci.yml)

[![License](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)
[![Release](https://img.shields.io/github/v/release/sohamm-khadse/caelum-rtl-mutator)](https://github.com/sohamm-khadse/caelum-rtl-mutator/releases)

Open-source RTL mutation testing benchmark for evaluating AI-generated SystemVerilog Assertions (SVA).
LLMs are great at generating SVA that *compiles*. They are much worse at generating SVA that *catches real silicon bugs*. `caelum-rtl-mutator` injects compile-clean, Yosys-verified hardware bugs across canonical RTL IP blocks so teams can measure **real formal kill scores** rather than syntax-only LLM outputs.

---

## Included IP Blocks (`rtl/`)

| Module | File | Target Verification Surface |
|---|---|---|
| **AXI4-Lite Slave** | `rtl/axi4_lite_slave.sv` | Handshakes, register read/write, response integrity |
| **Async FIFO** | `rtl/async_fifo.sv` | Dual-clock 2-FF Gray-code CDC, `full`/`empty` flags |
| **AXI4-Stream FIFO** | `rtl/axis_fifo.sv` | `TVALID`/`TREADY` protocol compliance, backpressure |
| **Round-Robin Arbiter** | `rtl/rr_arbiter.sv` | Fairness, starvation avoidance, grant isolation |
| **UART TX FSM** | `rtl/uart_tx_fsm.sv` | State transitions, deadlock & recovery paths |

---

## Mutation Taxonomy (6 Classes)

`rtl_mutator.py` applies 6 ordered bug classes and exports a reproducible `manifest.json` after Yosys compile-checking:

1. **`PROTOCOL_VIOLATION`** — Broken handshake and control-signal invariants.
2. **`OFF_BY_ONE`** — Boundary, pointer, and counter comparison errors.
3. **`FSM_STUCK_STATE`** — Stuck or corrupted state-machine transitions.
4. **`DATA_CORRUPTION`** — Datapath, shift, and payload integrity faults.
5. **`RESET_LEAK`** — Incomplete or faulty reset behavior.
6. **`REAL_SILICON`** — Subtle, tape-out-killing bug operators:
   - *Protocol:* combinational `TVALID`/`TREADY` loop, dropped backpressure check
   - *CDC & Reset:* bypassed 2-FF sync stage, binary-instead-of-Gray pointer crossing, omitted `mask` reset
   - *Arbiter & FSM:* fixed-priority starvation, removed `default` FSM recovery path

---

## Quickstart

### 1. Generate compile-clean mutants (Yosys)
```bash
git clone [https://github.com/sohamm-khadse/caelum-rtl-mutator.git](https://github.com/sohamm-khadse/caelum-rtl-mutator.git)
cd caelum-rtl-mutator
python3 rtl_mutator.py
