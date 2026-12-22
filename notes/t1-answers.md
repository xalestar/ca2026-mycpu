# T1: measurements and answers

Assigned values: `UART_DIVIDER=8`, `RAM_BYTES=131072`, `LOOPS=700` and `1800`. The predictions are in
`t1-q1.md`, `t1-q2.md` and `t1-q3.md`. Commands from `1-single-cycle`.

## Q1. The UART as console

    make verilator UART_DIVIDER=8
    make -C ../software strings CONSOLE_UART=1 BUILD=../build/uart
    make sim UART_DIVIDER=8 ELF=../build/uart/sw/mycpu/rv32i/strings.elf SIM_ARGS=+retire-log=t1q1.log

| | Predicted | Measured |
|---|-----------|----------|
| `cycles` | 41658 | 41658 |
| `instret` | 41658 | 41658 |
| reads of `STATUS` | 982 | 982 |
| extra reads | 750 | 750 |
| characters that find the FIFO full | 106 | 106 |

### A second divider: 12

Predicted from the log of the run above, before the run with 12: the instructions outside the polling loop stay,
and the loop is replayed against a FIFO that empties every 10 x 12 + 1 cycles. This gives 1777 extra reads, so
41658 + (1777 - 750) x 7 = **48847** cycles and 48847 instructions.

Measured, in the run after that commit:

    make verilator UART_DIVIDER=12
    make sim UART_DIVIDER=12 ELF=../build/uart/sw/mycpu/rv32i/strings.elf SIM_ARGS=+retire-log=t1q1b.log

| | Predicted | Measured |
|---|-----------|----------|
| `cycles` | 48847 | 48847 |
| `instret` | 48847 | 48847 |
| reads of `STATUS` | 2009 | 2009 |

**Did the core wait for the UART?** No. `cycles` = `instret` for both dividers. `uart_putc` writes `TXDATA` only after
`STATUS` has said that the FIFO has room, and the UART holds a write only while the FIFO is full.

**The extra instructions** over the 33624 of the SimCtrl console are 12 more for each of the 232 characters (2784) and
7 for each extra round of the polling loop (5250 with divider 8, 12439 with 12). The waiting is still there, but it is
done by instructions that retire.

**A program that writes `TXDATA` without reading `STATUS`** (reasoning, not run) would retire fewer instructions, and
the same number for every divider. When the FIFO is full, the UART answers the store only when an entry is free again.
The core stays on the store until then, so `cycles` would be larger than `instret` by the cycles of these waits, and the
difference would grow with the divider. Exercise 1.6 decides whether every character is printed: `done` has to wait for
`resp.valid`, and the request has to stay up until then. Exercise 1.7 passes the UART's `ready` and `resp` back to the
core, and with 1.1 and 1.10 the PC and the retire record wait for the end of the store.

## Q2. A smaller RAM

    make verilator RAM_BYTES=131072
    make sim RAM_BYTES=131072 ELF=../build/sw/mycpu/rv32i/quicksort.elf SIM_ARGS=+retire-log=q2.log

| | Predicted | Measured |
|---|-----------|----------|
| exit code of the harness | 69 | 69 (`make: *** [sim] Error 69`) |
| last line | `cause=5 (bad-address) pc=0x80000194 cycles=820 instret=819` | the same |
| last record | `sw s1,20(sp)` at `80000194` | the same (`inst=00912a23`) |
| address | `0x803ffff4` | `0x803ffff4` (`sp` = `803fffe0` in the record before, plus 20) |

The last two records:

    pc=80000190 inst=fe010113 next=80000194 rd=2 val=803fffe0 mem=- csr=- trap=- halt=0 mip=-
    pc=80000194 inst=00912a23 next=80000194 rd=0 val=00000000 mem=- csr=- trap=- halt=5 mip=-

The path to the exit code: `link.ld` puts the stack top at the end of a RAM of 4 MiB, `0x80400000`. The model's RAM ends at
`0x80020000`, so `DataBus` finds no window for `0x803ffff4` and answers in the same cycle with `error`. `MemoryAccess`
turns this into `fault`, `CPU` into the halt cause `bad-address` (5), and the harness exits with 64 + 5 = 69.

**The smallest change outside the RTL**: `LENGTH = 128K` instead of `4M` in `software/runtime/link.ld`. I linked with a
changed copy, so the file in the repository is as it was (from `software`, `link128k.ld` is the copy):

    make quicksort ARCH=rv32i BUILD=../build/ram128k \
        LDFLAGS="-march=rv32i -mabi=ilp32 -nostdlib -static -T link128k.ld -Wl,--no-warn-rwx-segments"

On the RAM of 131072 bytes this build prints `sorted=1 checksum=0xbbb77bac`, exits with 0 and takes 31237 cycles, as predicted
and as on the default RAM.

## Q3. Counting loops

    make -C ../software dhrystone LOOPS=<n> BUILD=../build/loops<n>
    make sim ELF=../build/loops<n>/sw/mycpu/rv32i/dhrystone.elf SIM_ARGS=+retire-log=q3-<n>.log

| `LOOPS` | `perf: cycles` predicted | measured | `perf: instret` predicted | measured | `perf: cycles/loop` |
|---------|--------------------------|----------|---------------------------|----------|---------------------|
| 700 | 342383 | 342383 | 342382 | 342382 | 489 |
| 1800 | 880283 | 880283 | 880282 | 880282 | 489 |

From the two measurements alone: (880283 - 342383) / (1800 - 700) = **489** cycles per loop, and 342383 - 700 x 489 = **83**
cycles outside the loop. `cycles/loop` prints 489 too, because its integer division drops 83 / 700.

**Why `cycles` and `instret` differ by 1.** In the log of the build with 700 loops, `CYCLE` (`10001008`) and `INSTRET`
(`10001010`) are read by these records:

| | `CYCLE` | `INSTRET` | Distance |
|---|---------|-----------|----------|
| start | record 11052, value 11051 | record 11092, value 11091 | 40 |
| end | record 353435, value 353434 | record 353474, value 353473 | 39 |

- `cycles` = 353434 - 11051 = 342383, `instret` = 353473 - 11091 = 342382.
- Both counters advance by 1 per record. If the two distances were equal, the counts would be too. After
  `CYCLE` is read, the start has 4 instructions up to the call of `read_instret` (`mv`, `sw`, `lui`, `jal`) and
  the end 3 (`mv`, `mv`, `jal`), so `instret` is 1 lower for any number of loops.
