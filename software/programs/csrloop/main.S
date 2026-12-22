// SPDX-License-Identifier: MIT
// Question Q3 of T4: a loop that reads mhpmcounter3 with csrr, 100 times, with
// an instruction behind it that uses the value. The nops keep the other
// instructions free of stalls. main returns 0.
//
// Class privileged: a machine-mode counter, MyCPU with Zicsr only.

    .text
    .option arch, +zicsr
    .globl main
    .type main, @function
main:
    li      t0, 100
loop:
    nop
    nop
    csrr    a1, mhpmcounter3
    add     a2, a1, a1
    addi    t0, t0, -1
    nop
    nop
    bnez    t0, loop
    li      a0, 0
    ret
    .size main, . - main
