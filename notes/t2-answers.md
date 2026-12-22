# T2: answers to the three questions

Assigned values: `QR_TEXT='MYCPU P76154058 576'`, `LOOPS=900`. All runs are on the T2 core, commands from
`2-rv32im`. On a Mac the QR text needs GNU `od` first in `PATH`, because the spaces of the Mac's `od` turn into
backslashes in the text.

## Q1. Counting divisions without looking at them

    make -C ../software qrcode ARCH=rv32im QR_TEXT='MYCPU P76154058 576' BUILD=../build/q1
    make sim ELF=../build/q1/sw/mycpu/rv32im/qrcode.elf SIM_ARGS=+retire-log=qr34.log
    make sim DIV_LATENCY=66 ELF=../build/q1/sw/mycpu/rv32im/qrcode.elf SIM_ARGS=+retire-log=qr66.log

| Model | `cycles` | `instret` | `cycles - instret` |
|-------|----------|-----------|--------------------|
| 34 cycles | 2338355 | 2065097 | 273258 |
| 66 cycles | 2595539 | 2065097 | 530442 |

A normal division costs 34 or 66 cycles. A special case costs 1 on both models: measured with `muldiv`, whose log
has `idle 1` before each of its 42 special cases on either model. With n normal divisions and s special cases:

- 34 n + s = 273258 and 66 n + s = 530442
- n = (530442 - 273258) / 32 = **8037**, s = 273258 - 34 x 8037 = **0**

The retire logs agree: 8037 records of `div`, `divu`, `rem` or `remu`, each after `idle 34` (`idle 66`), and none with
a divisor of 0 or a signed overflow.

`instret` is the same on both models. The latency adds cycles without an instruction, and the program takes the
same path. It could differ, because the program prints its own cycle counts, and a count with more digits
takes more instructions to print. Here all four counts have 6 digits on both models (725626 and 818650 for level H).

## Q2. When is libgcc faster than the divider?

    make -C ../software dhrystone LOOPS=900 ARCH=<arch> BUILD=../build/q2

| Build | `perf: cycles` | harness `cycles` | harness `instret` |
|-------|----------------|------------------|-------------------|
| `rv32i` | 440183 | 472539 | 472539 |
| `rv32im` | 437483 | 466617 | 465053 |

**Why M changes `perf: cycles` so little.** The measured region has no division: all 46 divisions of the run come
after it, in the printing of the report. It has one multiplication per loop, by the constant 204 in `Proc8`. Without M the
compiler uses shifts and adds for it, 3 instructions more. That is the whole difference: 900 x 3 = 2700
= 440183 - 437483.

**One division in both logs**: the remainder of 48 / 10, from printing `cycles/loop` (486 and 489).

| | Instructions | Cycles |
|---|--------------|--------|
| `rv32im`: `remu` | 1 | 35 |
| `rv32i`: `__umodsi3(48, 10)` with its call | 43 | 43 |

`__umodsi3` retires 42 instructions, 38 of them in `__udivsi3`.

**A pair for which libgcc is faster**: 4 / 10. `__udivsi3` retires 12 instructions, 13 cycles with the call, and `divu`
takes 35. With `__umodsi3` it is 16, or 17 with the call.

The **size of the quotient** decides it. `__udivsi3` shifts the divisor left until it reaches the dividend and then goes
back one bit at a time, so it runs about one round per bit of the quotient. The divider always runs 32.

| Bits of the quotient | 0 | 1 | 3 | 4 | 7 | 16 |
|----------------------|---|---|---|---|---|----|
| instructions of `__udivsi3` | 12 | 22 | 38 to 40 | 48 to 50 | 76 to 78 | 160 |

The counts are from the log. For 2 bits, which the log does not have, the code gives 30 to 32. So `__udivsi3` wins for
quotients up to 3, and the divider wins from 5 on.

## Q3. One division under the microscope

`remu a5,a0,s3` at pc `80001e64` in the Q1 run, 725626 % 10 = 6. It retires in cycle 2336922.

    make sim ELF=../build/q1/sw/mycpu/rv32im/qrcode.elf SIM_ARGS="+trace=q3.fst +trace-start=2336880"

Cycles are numbered as in the harness's count, from 1. `wen` is the write enable of the register file.

| Cycle | `state` | `count` | `quotient` | `remainder` | `pc` | `wen` | |
|-------|---------|---------|------------|-------------|------|-------|---|
| 2336888 | Idle | | old | old | `80001e64` | 0 | the request is accepted (`valid` and `ready` high) |
| 2336889 | Setup | | `000b127a` | old | `80001e64` | 0 | the operands are in the registers |
| 2336890 | Iterate | 0 | `000b127a` | 0 | `80001e64` | 0 | after the setup cycle |
| 2336891 | Iterate | 1 | `001624f4` | 0 | `80001e64` | 0 | after iteration 1 |
| 2336892 | Iterate | 2 | `002c49e8` | 0 | `80001e64` | 0 | after iteration 2 |
| ... | Iterate | 3 to 31 | | | `80001e64` | 0 | |
| 2336922 | Finish | 0 | `00011b72` | 6 | `80001e64` | **1** | the response, 34 cycles after the request |
| 2336923 | Idle | 0 | `00011b72` | 6 | `80001e68` | 1 | the next instruction |

In every cycle from 2336888 to 2336921 the PC stays at `80001e64`, and `wen` and `retire.valid` are 0.

**The first two iterations by hand.** 725626 = `000b127a`, divisor 10.

1. The top bit of `quotient` is 0. The shifted remainder is 2 x 0 + 0 = 0, less than 10, so the quotient bit is 0.
   `quotient` = `000b127a` x 2 + 0 = `001624f4`, `remainder` = 0.
2. The top bit of `001624f4` is 0 again: `quotient` = `002c49e8`, `remainder` = 0.

The dividend has 20 bits, so the first 12 iterations only shift zeros. At the end `quotient` = `00011b72` = 72562 and
`remainder` = 6: 72562 x 10 + 6 = 725626.

**If `completes` did not wait for the execute stage**, the `remu` would retire in cycle 2336888, with `wen` = 1 and the
old value on the divider's output (0, not 6). The PC would be `80001e68` in the next cycle, while the divider only
starts. I made this change in a copy of the core: 20 of the 70 T2 tests fail. The specs of the units alone, `DivSpec` and
`T2ExecuteSpec`, still pass. In the order in which the README tells to run them, `T2CpuSpec` is the first to
fail, in "should hold the PC, the registers and the data port while the divider is busy".
