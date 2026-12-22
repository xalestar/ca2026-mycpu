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
