# T3: measurements and answers

Assigned value: `TICK_DIVISOR=62`. The predictions are in `t3-q1.md`, `t3-q2.md` and `t3-q3.md`. Commands from
`3-csr-trap`, with the default model unless a command says otherwise. Cycles are counted from 0, the first cycle after reset.

## Q1. Where the timer lands: `irqdiv`

`irqtrap` with `PERIOD` 1700 and a division in each of the 1000 rounds of `checksum`.

    make -C ../software irqdiv ARCH=rv32im_zicsr
    make sim ELF=../build/sw/mycpu/rv32im_zicsr/irqdiv.elf SIM_ARGS=+retire-log=irqdiv.log

| | Predicted | Measured |
|---|-----------|----------|
| cycles | 52013 | 52013 |
| instructions | 13549 | 13549 |
| interrupts, in the checksum, on a division | 8, 6, 3 | 8, 6, 3 |

Three interrupts. All six in the checksum agree with the table of the prediction.

| `mtime` = `mtimecmp` in cycle | Record of the interrupt | The instruction it preceded | Lost cycles |
|-------------------------------|-------------------------|-----------------------------|-------------|
| 1754 | `pc=80000244 trap=80000007 mip=80` | `80000244`, behind the `addi` at `80000240` | 0 |
| 3493 | `pc=8000023c trap=80000007 mip=80` | `8000023c`, the `divu`, in progress | 29 |
| 5232 | `pc=80000244 trap=80000007 mip=80` | `80000244` | 0 |

The record of the interrupt is in the same cycle in which `mtime` reaches `mtimecmp`.

**The interrupted division** (the second interrupt):

| Cycle | Log | |
|-------|-----|---|
| 3463 | `pc=80000238` | the instruction before the division |
| 3464 to 3492 | `idle 29` | the division runs, 29 cycles that are lost |
| 3493 | `pc=8000023c ... trap=80000007` | the interrupt; the divider is canceled |
| 3561 | `pc=800000d0 inst=30200073 next=8000023c` | `mret` |
| 3562 to 3595 | `idle 34` | the division starts again from the beginning |
| 3596 | `pc=8000023c inst=02e7d6b3 rd=13` | the division retires |

After the `mret` the division takes 35 cycles, 34 of them without a record, like one that was never interrupted.

**`cycles - instret`** = 52013 - 13549 = 38464, from the `idle` lines and the trap records:

| Event | Cycles |
|-------|--------|
| 1030 divisions that finish, 34 each | 35020 |
| 3 interrupted divisions, 29 each | 87 |
| the two waits in `wfi`, 1684 + 1665 | 3349 |
| 8 traps, 1 each (a trap record is not an instruction) | 8 |
| sum | 38464 |

## Q2. The tick divisor

    make verilator TICK_DIVISOR=62
    make sim TICK_DIVISOR=62 ELF=../build/sw/mycpu/rv32im_zicsr/irqtrap.elf SIM_ARGS=+retire-log=irqtrap62.log
    make sim TICK_DIVISOR=62 ELF=../build/sw/mycpu/rv32im_zicsr/perf.elf
    make cosim-programs TICK_DIVISOR=62

| `irqtrap` | Default | 62 predicted | 62 measured |
|-----------|---------|--------------|-------------|
| cycles | 35528 | 747947 | 747947 |
| instructions | 31550 | 561032 | 561032 |
| ticks that landed in the checksum | 6 of 8 | 0 of 8 | 0 of 8 |
| the two waits in `wfi` | 1485, 1465 | 92960, 92927 | 92960, 92927 |

**`irqtrap`** changes only in the line `perf: ... of 8 ticks landed in the checksum`. `PERIOD` is 1500 ticks, which is now 1500 x 62 = 93000
cycles. The checksum is over before the first interrupt, in cycle 93000. The next ones come in 186000, 279000, 372000, 465000
and 558000. The program waits for these six in a loop whose instructions retire, so `instret` grows as well. The last two interrupts end
the two `wfi`, in cycles 651434 and 744434, and these waits have no instructions.

**`perf`** prints every line as before, and its run takes 17028 cycles as before. It counts clock cycles, instructions and events, and
none of them uses the divisor. It never reads `mtime`.

**`make cosim-programs TICK_DIVISOR=62` agrees**: all 16 programs pass, `irqtrap` with `561040 records in 747947 cycles`
(561032 instructions and 8 traps). The golden model does not count the ticks of the core. In a co-simulation it takes what a read of
`mtime` returns from the core's record, and the pending interrupt from the `mip` of the record. It computes what follows from
them, for example `mtimecmp`, `mepc` and `mcause`, and this does not depend on how long a tick is.

## Q3. Counters around `digit_sum`: `digits`

    make -C ../software digits ARCH=rv32im_zicsr
    make sim ELF=../build/sw/mycpu/rv32im_zicsr/digits.elf

| Freeze | | `mcycle` | `minstret` | event 1 | event 2 | events 3 to 8 |
|--------|---|----------|------------|---------|---------|---------------|
| right after the call | predicted | 735 | 55 | 680 | 11 | 0 |
| | measured | 735 | 55 | 680 | 11 | 0 |
| one instruction later | predicted | 736 | 56 | 680 | 11 | 0 |
| | measured | 736 | 56 | 680 | 11 | 0 |

**The partition holds** in both: 735 - 55 = 736 - 56 = 680, all of it event 1 (20 divisions of 34 cycles).

**One instruction later**, a `nop` retires before the `csrw mcountinhibit`. It takes 1 cycle, so `mcycle` and `minstret` both gain 1. It
is no division, no jump and no trap, and T3 has no pipeline that could stall, so the eight events stay. The `csrw` itself is counted
in both versions: the counters still run in its cycle and stop in the next one.
