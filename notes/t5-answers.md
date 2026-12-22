# T5: measurements and answers

Assigned values: Dhrystone on `EarlyBranch`, `RAM_WAIT=2` with `qrcode-table-Q`, an entry of the VGA palette. The predictions are in
`t5-q1.md`, `t5-q2.md` and `t5-q3.md`. Commands from `5-soc`.

## Q1. The price of the bus

    make -C ../4-pipeline bench
    make bench

Dhrystone, `rv32im_zicsr`, 500 loops, the hpm region:

| | T4 `EarlyBranch` | T5 predicted | T5 measured | T4 `Forward` | T5 predicted | T5 measured |
|---|------------------|--------------|-------------|--------------|--------------|-------------|
| `hpm_cycles` | 321582 | 441090 | 441090 | 341587 | 481599 | 481599 |
| `hpm4` load-use | 35000 | 35000 | 35000 | 11500 | 11500 | 11500 |
| `hpm5` flush | 43509 | 23009 | 23009 | 87018 | 87018 | 87018 |
| `hpm6` I-side wait | 0 | 43509 | 43509 | 0 | 43509 | 43509 |
| `hpm7` D-side wait | 0 | 96503 | 96503 | 0 | 96503 | 96503 |
| `hpm8` other | 32 | 28 | 28 | 28 | 28 | 28 |
| CPI | 1.323 | 1.815 | 1.815 | 1.405 | 1.982 | 1.982 |

There is no difference between prediction and measurement to explain. The differences between T4 and T5:

- `hpm7`: each of the 96503 loads and stores gets its R or B one cycle after its AR or AW.
- `hpm6`: the first fetch after each of the 43509 redirects also takes one cycle more. The fetches after it overlap.
- `hpm5` falls by 20500 on `EarlyBranch` only. A branch or jump right behind a load or store is resolved in ID while that access still waits in MEM,
  so its bubble falls into a cycle that is already counted as a D-side wait.

## Q2. Wait states

    make bench-one RAM_WAIT=2 VARIANT=<variant> BENCH_OUT=../build/q2-<variant>.csv

`qrcode-table-Q`, `rv32im_zicsr`, the hpm region, 825502 instructions, each cell predicted / measured:

| | `Stall` | `Forward` | `EarlyBranch` |
|---|--------|-----------|---------------|
| `hpm_cycles` | 3095659 / 3095659 | 3018943 / 3018943 | 2993651 / 2993651 |
| `hpm1` divider | 133824 / 133824 | 133824 / 133824 | 133824 / 133824 |
| `hpm4` load-use | 211487 / 211487 | 56218 / 56218 | 107936 / 107936 |
| `hpm5` flush | 217412 / 217412 | 217412 / 217412 | 99156 / 99156 |
| `hpm6` I-side wait | 1191518 / 1191518 | 1270071 / 1270071 | 1311317 / 1311317 |
| `hpm7` D-side wait | 515916 / 515916 | 515916 / 515916 | 515916 / 515916 |
| CPI | 3.750 / 3.750 | 3.657 / 3.657 | 3.627 / 3.626 |

The one difference is the last digit of the CPI on `EarlyBranch`. The predicted counts give 2993651 / 825502 = 3.6265, which rounds to 3.626, so
the 3.627 in the prediction is a rounding mistake of mine. With `RAM_WAIT=0` the CPI on `Forward` is 1.834, as predicted.

What changes on `Forward` from `RAM_WAIT=0` to 2:

| | `RAM_WAIT=0` | `RAM_WAIT=2` | |
|---|--------------|--------------|---|
| `hpm6` | 108706 | 1270071 | the instruction master has one read outstanding, so an instruction arrives every 3 cycles at best |
| `hpm7` | 171972 | 515916 | 171972 accesses x 3 cycles instead of x 1 |
| `hpm8` | 34 | 0 | |
| `hpm1`, `hpm4`, `hpm5` | 407454 | 407454 | no change |
| `hpm_cycles` | 1513668 | 3018943 | |

**One fetch and one load in the waveform**, from the `qrcode` run:

    make sim RAM_WAIT=2 ELF=../build/sw/mycpu/rv32im_zicsr/qrcode.elf \
        SIM_ARGS="+trace=q2.fst +trace-start=1000000 +max-cycles=1000200"

(The run stops at `+max-cycles` with exit code 124, which only keeps the trace short.) The load is the `lbu` at `800009e8`.
c is cycle 25 of the trace.

| Cycle | Fetch: `ARVALID` `ARREADY` | `ARADDR` | `RVALID` | Load: `ARVALID` `ARREADY` | `ARADDR` | `RVALID` |
|-------|---------------------------|----------|----------|--------------------------|----------|----------|
| c | 1 1 | `800009f0` | 1 (for `800009ec`) | 1 1 | `80003378` | 0 |
| c + 1 | 0 0 | | 0 | 0 0 | | 0 |
| c + 2 | 0 0 | | 0 | 0 0 | | 0 |
| c + 3 | 1 1 | `800009f4` | 1 (for `800009f0`) | 0 1 | | 1 |

- Both reads take 3 cycles from AR to R: 1 of the bus and 2 wait states.
- The load stays in MEM in c, c + 1 and c + 2 (3 cycles of `hpm7`) and retires in c + 3.
- The next AR of the fetch goes out in the cycle of the last R, never earlier. That gives the one instruction per 3 cycles.

## Q3. A device access: `devstore`

    make -C ../software devstore ARCH=rv32im_zicsr
    make sim VARIANT=<variant> ELF=../build/sw/mycpu/rv32im_zicsr/devstore.elf \
        SIM_ARGS="+retire-log=devstore.log +trace=devstore.fst"

| Cycles per round, predicted / measured | `Stall` | `Forward` | `EarlyBranch` |
|---|--------|-----------|---------------|
| store to the palette | 10 / 10 | 10 / 10 | 9 / 9 |
| store to the RAM | 9 / 9 | 9 / 9 | 8 / 8 |

**One store to the palette** in the waveform of `Forward`, at the data master (c is cycle 573 of the trace):

| Cycle | `AWVALID` `AWREADY` | `WVALID` `WREADY` | `BVALID` `BREADY` | VGA `req.valid` | What happens |
|-------|---------------------|-------------------|-------------------|-----------------|--------------|
| c | 1 1 | 1 1 | 0 1 | 0 | the `MemPortSlave` takes address and data into its buffers |
| c + 1 | 0 0 | 0 0 | 0 1 | 1 | the VGA takes the request and answers |
| c + 2 | 0 0 | 0 0 | 1 1 | 0 | B comes from a register; the store retires |

`BREADY` is not a signal of the trace of the data master: the master ties it to 1 (`Axi4LiteMaster.scala`).

**One store to the RAM** has AW and W in cycle c and B in c + 1, where it retires. So the store to the palette is in MEM for 3 cycles and the one to the RAM
for 2. The extra cycle is the buffer of the `MemPortSlave`: it offers a request to the device only in the cycle after AW and W. The crossbar
adds none, because `AWREADY` answers `AWVALID` in the same cycle for both.
