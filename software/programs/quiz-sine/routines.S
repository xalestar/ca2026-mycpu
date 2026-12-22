// SPDX-License-Identifier: MIT
// quiz-sine: write the routines of Problem D of the quiz here, in RV32I
// assembly. The contracts are in quiz-sine.h; the checks in main.c say what each
// routine must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.
// The harness gives no table: the coefficients A, B and C of quiz_sinq are yours
// to derive and to place (quiz-sine.h says how), and so is Q = 1024.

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

    .globl quiz_f32_to_bf16
    .type quiz_f32_to_bf16, @function
quiz_f32_to_bf16:               # a0 = the BF16 pattern of the binary32 pattern a0 (no NaN)
    srli    t0, a0, 16
    lui     t1, 0x8000 >> 12
    andi    t0, t0, 1               # the lowest bit kept: a tie rounds up only when it is 1
    addi    t1, t1, -1
    add     a0, a0, t0
    add     a0, a0, t1
    srli    a0, a0, 16
    ret
    .size quiz_f32_to_bf16, .-quiz_f32_to_bf16

    .globl quiz_fold
    .type quiz_fold, @function
quiz_fold:                      # a0 = r (0 to Q), a1 = 1 when the sine of the angle a0 is negative
    // the low 11 bits, read as a signed number from -Q to Q - 1, are the distance to the nearest
    // multiple of a half turn, so r is their absolute value: no branch
    slli    t0, a0, 21
    srli    a1, a0, 11
    srai    t1, t0, 31              # -1 when it is negative
    srai    t0, t0, 21
    andi    a1, a1, 1               # the half turn bit
    xor     a0, t0, t1
    sub     a0, a0, t1
    ret
    .size quiz_fold, .-quiz_fold

    .globl quiz_mulq15
    .type quiz_mulq15, @function
quiz_mulq15:                    # a0 = (a0 * a1) >> 15, unsigned, the product below 2^32
    bltu    a0, a1, 1f              # the smaller factor gives the digits: fewer rounds
    mv      a2, a0
    li      a0, 0
    jal     t5, mul_digits
    srli    a0, a0, 15
    ret
1:  mv      a2, a1
    mv      a1, a0
    li      a0, 0
    jal     t5, mul_digits
    srli    a0, a0, 15
    ret
    .size quiz_mulq15, .-quiz_mulq15

    .globl quiz_sinq
    .type quiz_sinq, @function
quiz_sinq:                      # a0 = P(x / Q) in Q15, x = a0 from 0 to Q
    // u = 32 x, so u2 = (u * u) >> 15 = (x * x) >> 5 and (u * t) >> 15 = (x * t) >> 10: x, of at
    // most 11 bits, gives the digits of both products. From A - B + C = 32768 and
    // A - 3B + 5C = 0: B = 2A - 81920 = 20922 and C = A - 49152 = 2269 = 9 * 252 + 1.
    mv      a3, a0
    mv      a1, a0
    mv      a2, a0
    li      a0, 0
    jal     t5, mul_digits
    srli    a1, a0, 5               # u2
    slli    t0, a1, 3
    add     t0, t0, a1              # 9 u2
    slli    t1, t0, 8
    slli    t0, t0, 2
    sub     t1, t1, t0
    add     t1, t1, a1              # C * u2
    srli    t1, t1, 15
    li      a2, 20922
    sub     a2, a2, t1              # t = B - ((C * u2) >> 15)
    li      a0, 0
    jal     t5, mul_digits
    srli    a0, a0, 15
    li      a2, 51421
    sub     a2, a2, a0              # t = A - ((u2 * t) >> 15)
    mv      a1, a3
    li      a0, 0
    jal     t5, mul_digits
    srli    a0, a0, 10
    ret
    .size quiz_sinq, .-quiz_sinq
