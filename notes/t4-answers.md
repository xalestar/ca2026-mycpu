# T4: measurements and answers

Assigned values: `I_WAIT=1 D_WAIT=2` on `Forward`, the sequence load-nop-JALR, `mhpmcounter3`. The predictions are in
`t4-q1.md`, `t4-q2.md` and `t4-q3.md`. Commands from `4-pipeline`.

## Q1. Wait states

    make bench
    make bench-one I_WAIT=1 D_WAIT=2 VARIANT=Forward BENCH_OUT=../build/q1.csv

Dhrystone, `rv32im_zicsr`, 500 loops, the hpm region:

| | Default | `I_WAIT=1 D_WAIT=2` predicted | measured |
|---|---------|------------------------------|----------|
| `hpm_cycles` | 341587 | 578102 | 578102 |
| `hpm_instret` | 243041 | 243041 | 243041 |
| `hpm4` load-use | 11500 | 11500 | 11500 |
| `hpm5` flush | 87018 | 87018 | 87018 |
| `hpm6` I-side wait | 0 | 43509 | 43509 |
| `hpm7` D-side wait | 0 | 193006 | 193006 |
| `hpm8` other | 28 | 28 | 28 |
| CPI | 1.405 | 2.379 | 2.379 |

- `hpm7`: 96503 data accesses to the RAM (58000 loads, 38503 stores) x 2 cycles = 193006.
- `hpm6`: `hpm2` = 43509 redirects x 1 cycle = 43509.
- The two waits do not overlap, so the CPI grows by (43509 + 193006) / 243041 = 0.973.

**The depth of the fetch unit.** A request holds a place for `I_WAIT` + 1 cycles, and a new request needs one more, so one instruction
per cycle needs a depth of `I_WAIT` + 2 = 3. The unit has 4. The measurement agrees: if straight-line code had to wait for
instructions, `hpm6` would be above the 43509 cycles that the redirects alone cost. In all ten workloads of this run `hpm6` equals `hpm2`.

## Q2. One hazard, three variants: `loadjalr`

    make -C ../software loadjalr ARCH=rv32im_zicsr
    make sim VARIANT=<variant> ELF=../build/sw/mycpu/rv32im_zicsr/loadjalr.elf \
        SIM_ARGS="+retire-log=loadjalr.log +trace=loadjalr.fst"

| | `Stall` | `Forward` | `EarlyBranch` |
|---|--------|-----------|---------------|
| stall cycles, predicted / measured | 1 / 1 | 0 / 0 | 1 / 1 |
| flush cycles, predicted / measured | 2 / 2 | 2 / 2 | 1 / 1 |
| cycles per round, predicted / measured | 12 / 12 | 11 / 11 | 10 / 10 |
| cycles of the whole run | 1297 | 1179 | 1069 |

The stall is the `idle 1` before the record of the `jalr` (`80000060`), and the flush the `idle` before the record of its target
(`80000064`). The log has the same lines in each of the 98 rounds between the first and the last.

**The stall in the waveform**, `Stall`, from the probes `io_obs_pipe_*` (c is cycle 102 of the trace). A stage in brackets holds a bubble.

| Cycle | IF | ID | EX | MEM | `loadUseStall` | |
|-------|----|----|----|-----|----------------|---|
| c | `5c` | `58` lw | | | 0 | |
| c + 1 | `60` | `5c` nop | `58` lw | | 0 | |
| c + 2 | `64` | `60` jalr | `5c` nop | `58` lw | **1** | the value is not in the register file yet: the `jalr` stays |
| c + 3 | `68` | `60` jalr | (bubble) | `5c` nop | 0 | the `lw` is in WB, and the `jalr` reads `a1` |
| c + 4 | `6c` | `64` | `60` jalr | (bubble) | 0 | the jump is resolved, IF and ID are flushed |
| c + 5 | `64` | (flushed) | (bubble) | `60` jalr | 0 | the target is fetched |

- `Forward` has no such cycle: the `jalr` goes to EX behind the `nop`, and the value comes from MEM/WB.
- `EarlyBranch` has the same `loadUseStall` cycle, because the `jalr` needs the value in ID. It then resolves the jump there, so only one
  instruction is flushed.

## Q3. Serialization: `csrloop`

    make -C ../software csrloop ARCH=rv32im_zicsr
    make sim VARIANT=<variant> ELF=../build/sw/mycpu/rv32im_zicsr/csrloop.elf SIM_ARGS=+retire-log=csrloop.log

| | `Stall` | `Forward` | `EarlyBranch` |
|---|--------|-----------|---------------|
| idle cycles before the `csrr` | 2 | 2 | 2 |
| idle cycles before the `add` that uses it | 2 | 2 | 2 |
| flush cycles of the branch, predicted / measured | 2 / 2 | 2 / 2 | 1 / 1 |
| cycles per round, predicted / measured | 14 / 14 | 14 / 14 | 13 / 13 |
| CPI, predicted / measured | 1.75 / 1.75 | 1.75 / 1.75 | 1.625 / 1.625 |

- **The 4 cycles of each `csrr`**: it waits in ID for 2 cycles until EX and MEM are empty (`serial_wait` in `CPU.scala`). The `add` behind it
  waits for 2 cycles, while the `csrr` is in EX and in MEM (`behind_serial`).
- **What the `add` waits for** is the commit of the `csrr`, not its value. `behind_serial` does not look at registers, so an instruction
  that does not read `a1` would wait as long. That is why it is not a load-use stall, and why forwarding does not help: `Stall` and
  `Forward` need the same 14 cycles.
- The log shows the 4 idle cycles, but not their event. That they count as "other" (`hpm8`) and not as load-use (`hpm4`) follows from the code
  of the core. I did not measure the two counters on this loop.
