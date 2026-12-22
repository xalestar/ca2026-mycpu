// SPDX-License-Identifier: MIT
// quiz-arith: write the routines of Problem C of the quiz here, in RV32I
// assembly. The contracts are in quiz-arith.h; the checks in main.c say what each
// routine must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.

    .text

// a0 = a2 * a1 modulo 2^32, by the hexadecimal digits of a1, lowest first. The digit selects one of
// 16 slots of 8 instructions, which adds digit * a2 to a0 and goes on while a1 has bits left.
// In: a0 = 0, a1, a2, return address in t5. Changes a1, a2, t0 to t3. No stack.
mul_digits:
    lui     t1, %hi(mul_slots)
mul_next:
    andi    t0, a1, 15
    srli    a1, a1, 4
    slli    t0, t0, 5               # 32 bytes for each slot
    add     t0, t0, t1
    jalr    zero, %lo(mul_slots)(t0)

// one slot: up to three terms a2 << p are added, and a2 << m is subtracted
    .macro  mul_slot p1, p2, p3, m
    .balign 32
    .ifnb   \p1
    slli    t2, a2, \p1
    .endif
    .ifnb   \p2
    slli    t3, a2, \p2
    .endif
    .ifnb   \p1
    add     a0, a0, t2
    .endif
    .ifnb   \p2
    add     a0, a0, t3
    .endif
    .ifnb   \p3
    add     a0, a0, a2
    .endif
    .ifnb   \m
    sub     a0, a0, a2
    .endif
    slli    a2, a2, 4
    bnez    a1, mul_next
    jr      t5
    .endm

    .balign 32
mul_slots:
    mul_slot                        # 0
    mul_slot , , 0                  # 1
    mul_slot 1                      # 2
    mul_slot 1, , 0                 # 3 = 2 + 1
    mul_slot 2                      # 4
    mul_slot 2, , 0                 # 5 = 4 + 1
    mul_slot 1, 2                   # 6 = 2 + 4
    mul_slot 3, , , 0               # 7 = 8 - 1
    mul_slot 3                      # 8
    mul_slot 3, , 0                 # 9 = 8 + 1
    mul_slot 1, 3                   # 10 = 2 + 8
    mul_slot 1, 3, 0                # 11 = 2 + 8 + 1
    mul_slot 2, 3                   # 12 = 4 + 8
    mul_slot 2, 3, 0                # 13 = 4 + 8 + 1
    .balign 32                      # 14 = 16 - 2
    slli    t2, a2, 1
    slli    a2, a2, 4
    sub     a0, a0, t2
    add     a0, a0, a2
    bnez    a1, mul_next
    jr      t5
    .balign 32                      # 15 = 16 - 1
    sub     a0, a0, a2
    slli    a2, a2, 4
    add     a0, a0, a2
    bnez    a1, mul_next
    jr      t5

    .globl quiz_mulu
    .type quiz_mulu, @function
quiz_mulu:                      # a0 = a * b modulo 2^32, a = a0, b = a1
    mv      t5, ra
    bltu    a0, a1, 1f              # the smaller factor gives the digits: fewer rounds
    mv      a2, a0
    li      a0, 0
    j       mul_digits
1:  mv      a2, a1
    mv      a1, a0
    li      a0, 0
    j       mul_digits
    .size quiz_mulu, .-quiz_mulu

    .globl quiz_qmul15
    .type quiz_qmul15, @function
quiz_qmul15:                    # a0 = a * b in Q15, rounded, a tie away from zero
    // round |a| * |b|, at most 2^30, half up, and give it the sign of the product
    xor     t4, a0, a1
    bgez    a0, 1f
    neg     a0, a0
1:  bgez    a1, 1f
    neg     a1, a1
1:  mv      a2, a0
    bgeu    a0, a1, 1f
    mv      a2, a1
    mv      a1, a0
1:  li      a0, 0
    jal     t5, mul_digits
    lui     t0, 0x4000 >> 12
    add     a0, a0, t0
    srli    a0, a0, 15
    bgez    t4, 1f
    neg     a0, a0
1:  ret
    .size quiz_qmul15, .-quiz_qmul15

    .globl quiz_udivmod
    .type quiz_udivmod, @function
quiz_udivmod:                   # a0 = n / d, a1 = n % d (unsigned, d != 0)
    // Quotient bit k is 1 when (n >> k) >= d, which cannot overflow; then d << k is taken from n.
    // The quotient is collected in a2 in three parts (bits 31 to 22, 21 to 11, 10 to 0), so each
    // bit is an immediate. The tests first find the group of 4 bits that the quotient starts in.
    li      a2, 0
    srli    t0, a0, 16
    bgeu    t0, a1, 2f
    srli    t0, a0, 8
    bgeu    t0, a1, 1f
    srli    t0, a0, 4
    bgeu    t0, a1, udivmod_7
    j       udivmod_3
1:  srli    t0, a0, 12
    bgeu    t0, a1, udivmod_15
    j       udivmod_11
2:  srli    t0, a0, 24
    bgeu    t0, a1, 3f
    srli    t0, a0, 20
    bgeu    t0, a1, udivmod_23
    j       udivmod_19
3:  srli    t0, a0, 28
    bltu    t0, a1, udivmod_27

    .macro  udivmod_bit k, low
    srli    t0, a0, \k
    bltu    t0, a1, 1f
    slli    t1, a1, \k
    sub     a0, a0, t1
    addi    a2, a2, 1 << (\k - \low)
1:
    .endm

    udivmod_bit 31, 22
    udivmod_bit 30, 22
    udivmod_bit 29, 22
    udivmod_bit 28, 22
udivmod_27:
    udivmod_bit 27, 22
    udivmod_bit 26, 22
    udivmod_bit 25, 22
    udivmod_bit 24, 22
udivmod_23:
    udivmod_bit 23, 22
    udivmod_bit 22, 22
    slli    a2, a2, 11
    udivmod_bit 21, 11
    udivmod_bit 20, 11
udivmod_19:
    udivmod_bit 19, 11
    udivmod_bit 18, 11
    udivmod_bit 17, 11
    udivmod_bit 16, 11
udivmod_15:
    udivmod_bit 15, 11
    udivmod_bit 14, 11
    udivmod_bit 13, 11
    udivmod_bit 12, 11
udivmod_11:
    udivmod_bit 11, 11
    slli    a2, a2, 11
    udivmod_bit 10, 0
    udivmod_bit 9, 0
    udivmod_bit 8, 0
udivmod_7:
    udivmod_bit 7, 0
    udivmod_bit 6, 0
    udivmod_bit 5, 0
    udivmod_bit 4, 0
udivmod_3:
    udivmod_bit 3, 0
    udivmod_bit 2, 0
    udivmod_bit 1, 0
    bltu    a0, a1, 1f
    sub     a0, a0, a1
    addi    a2, a2, 1
1:  mv      a1, a0
    mv      a0, a2
    ret
    .size quiz_udivmod, .-quiz_udivmod

    .globl quiz_isqrt
    .type quiz_isqrt, @function
quiz_isqrt:                     # a0 = floor(sqrt(x)), a1 = x - a0 * a0
    // The root bit k is 1 when what is left of x is at least (4r + 1) << 2k, where r is the root
    // found so far. t0 holds that number, S. For the next bit it becomes S/2 - B when the bit is 0
    // and S/2 + 3B when it is 1, with B = 1 << (2k - 2); adding 8B before the shift gives the
    // second from the first. The tests on x choose the first k, so leading zeros cost little.
    srli    t1, a0, 16
    bnez    t1, 3f
    srli    t1, a0, 8
    bnez    t1, 2f
    srli    t1, a0, 4
    li      t0, 1 << 6
    bnez    t1, isqrt_3
    li      t0, 1 << 2
    j       isqrt_1
2:  srli    t1, a0, 12
    lui     t0, (1 << 14) >> 12
    bnez    t1, isqrt_7
    li      t0, 1 << 10
    j       isqrt_5
3:  srli    t1, a0, 24
    bnez    t1, 4f
    srli    t1, a0, 20
    lui     t0, (1 << 22) >> 12
    bnez    t1, isqrt_11
    lui     t0, (1 << 18) >> 12
    j       isqrt_9
4:  srli    t1, a0, 28
    lui     t0, (1 << 30) >> 12
    bnez    t1, isqrt_15
    lui     t0, (1 << 26) >> 12
    j       isqrt_13
isqrt_15:
    bltu    a0, t0, 1f
    sub     a0, a0, t0
    lui     t1, 524288
    add     t0, t0, t1
1:  srli    t0, t0, 1
    lui     t1, 65536
    sub     t0, t0, t1
    bltu    a0, t0, 1f
    sub     a0, a0, t0
    lui     t1, 131072
    add     t0, t0, t1
1:  srli    t0, t0, 1
    lui     t1, 16384
    sub     t0, t0, t1
isqrt_13:
    bltu    a0, t0, 1f
    sub     a0, a0, t0
    lui     t1, 32768
    add     t0, t0, t1
1:  srli    t0, t0, 1
    lui     t1, 4096
    sub     t0, t0, t1
    bltu    a0, t0, 1f
    sub     a0, a0, t0
    lui     t1, 8192
    add     t0, t0, t1
1:  srli    t0, t0, 1
    lui     t1, 1024
    sub     t0, t0, t1
isqrt_11:
    bltu    a0, t0, 1f
    sub     a0, a0, t0
    lui     t1, 2048
    add     t0, t0, t1
1:  srli    t0, t0, 1
    lui     t1, 256
    sub     t0, t0, t1
    bltu    a0, t0, 1f
    sub     a0, a0, t0
    lui     t1, 512
    add     t0, t0, t1
1:  srli    t0, t0, 1
    lui     t1, 64
    sub     t0, t0, t1
isqrt_9:
    bltu    a0, t0, 1f
    sub     a0, a0, t0
    lui     t1, 128
    add     t0, t0, t1
1:  srli    t0, t0, 1
    lui     t1, 16
    sub     t0, t0, t1
    bltu    a0, t0, 1f
    sub     a0, a0, t0
    lui     t1, 32
    add     t0, t0, t1
1:  srli    t0, t0, 1
    lui     t1, 4
    sub     t0, t0, t1
isqrt_7:
    bltu    a0, t0, 1f
    sub     a0, a0, t0
    lui     t1, 8
    add     t0, t0, t1
1:  srli    t0, t0, 1
    lui     t1, 1
    sub     t0, t0, t1
    bltu    a0, t0, 1f
    sub     a0, a0, t0
    lui     t1, 2
    add     t0, t0, t1
1:  srli    t0, t0, 1
    addi    t0, t0, -1024
isqrt_5:
    bltu    a0, t0, 1f
    sub     a0, a0, t0
    addi    t0, t0, 1024
    addi    t0, t0, 1024
1:  srli    t0, t0, 1
    addi    t0, t0, -256
    bltu    a0, t0, 1f
    sub     a0, a0, t0
    addi    t0, t0, 512
1:  srli    t0, t0, 1
    addi    t0, t0, -64
isqrt_3:
    bltu    a0, t0, 1f
    sub     a0, a0, t0
    addi    t0, t0, 128
1:  srli    t0, t0, 1
    addi    t0, t0, -16
    bltu    a0, t0, 1f
    sub     a0, a0, t0
    addi    t0, t0, 32
1:  srli    t0, t0, 1
    addi    t0, t0, -4
isqrt_1:
    bltu    a0, t0, 1f
    sub     a0, a0, t0
    addi    t0, t0, 8
1:  srli    t0, t0, 1
    addi    t0, t0, -1
    bltu    a0, t0, 1f              # bit 0: the root is S/2, plus 1 when the bit is 1
    sub     a0, a0, t0
    addi    t0, t0, 2
1:  mv      a1, a0
    srli    a0, t0, 1
    ret
    .size quiz_isqrt, .-quiz_isqrt

    .globl quiz_smin
    .type quiz_smin, @function
quiz_smin:                      # a0 = the smaller of a0 and a1 (signed)
    blt     a0, a1, 1f
    mv      a0, a1
1:  ret
    .size quiz_smin, .-quiz_smin

    .globl quiz_clz5
    .type quiz_clz5, @function
quiz_clz5:                      # a0 = the leading zeros of a0 (a0 != 0)
    // two tests find the highest byte that is not 0, the table has the zeros inside it
    lui     t1, %hi(clz_byte)
    srli    t0, a0, 16
    bnez    t0, 2f
    srli    t0, a0, 8
    bnez    t0, 1f
    add     t1, t1, a0
    lbu     a0, %lo(clz_byte)(t1)
    addi    a0, a0, 24
    ret
1:  add     t1, t1, t0
    lbu     a0, %lo(clz_byte)(t1)
    addi    a0, a0, 16
    ret
2:  srli    t2, a0, 24
    bnez    t2, 3f
    add     t1, t1, t0
    lbu     a0, %lo(clz_byte)(t1)
    addi    a0, a0, 8
    ret
3:  add     t1, t1, t2
    lbu     a0, %lo(clz_byte)(t1)
    ret
    .size quiz_clz5, .-quiz_clz5

    .section .rodata
clz_byte:                       # the leading zeros of a byte
    .byte   8, 7
    .fill   2, 1, 6
    .fill   4, 1, 5
    .fill   8, 1, 4
    .fill   16, 1, 3
    .fill   32, 1, 2
    .fill   64, 1, 1
    .fill   128, 1, 0
