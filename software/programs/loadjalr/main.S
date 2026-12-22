// SPDX-License-Identifier: MIT
// Question Q2 of T4: a load, a nop and a JALR that jumps to the loaded address,
// 100 times. The two nops before the branch of the loop keep it free of a
// stall of its own. main returns 0.

    .text
    .globl main
    .type main, @function
main:
    la      t2, cell
    la      t3, target
    sw      t3, 12(t2)
    li      t0, 100
loop:
    lw      a1, 12(t2)
    nop
    jalr    zero, 0(a1)
target:
    addi    t0, t0, -1
    nop
    nop
    bnez    t0, loop
    li      a0, 0
    ret
    .size main, . - main

    .bss
    .balign 4
cell:
    .zero   16
