// SPDX-License-Identifier: MIT
// Question Q3 of T5: 100 stores to an entry of the palette of the VGA, then 100
// stores to the RAM, in two loops that differ only in the address. main
// returns 0.
//
// Class vga: it needs the VGA, so it runs on the SoC.

    .text
    .globl main
    .type main, @function
main:
    li      t1, 0x123456
    li      t2, 0x20000040          // entry 0 of the palette
    li      t0, 100
device_loop:
    sw      t1, 0(t2)
    addi    t0, t0, -1
    nop
    nop
    bnez    t0, device_loop

    la      t2, cell
    li      t0, 100
ram_loop:
    sw      t1, 0(t2)
    addi    t0, t0, -1
    nop
    nop
    bnez    t0, ram_loop
    li      a0, 0
    ret
    .size main, . - main

    .bss
    .balign 4
cell:
    .zero   4
