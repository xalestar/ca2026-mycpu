// SPDX-License-Identifier: MIT
// quiz-nn: write the routines of Problem E of the quiz here, in RV32I assembly.
// The contracts are in quiz-nn.h; the checks in main.c say what each routine
// must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.
// quiz_states (the array of states) is defined by main.c: use
// lui/addi with %hi(quiz_states) and %lo(quiz_states). The tables of the network
// come in through the pointer in a1 of quiz_net.

    .text

// a0 = a0 * a1 modulo 2^32, a1 from -4096 to 4096. a1 = 256 h + 16 m + l, with l and m from 0 to 15
// and h from -16 to 16: three jumps, each into the slot that adds its digit's multiple of a0,
// with the shifts written out. No loop, and no case for a negative a1: h carries the sign.
// In: t4 = mul_m, return address in t5. Changes a1, t0 to t2. No stack.
mul13:
    slli    a1, a1, 5
    andi    t0, a1, 15 << 5
    add     t0, t0, t4
    jalr    zero, -512(t0)          # mul_l, 32 bytes for each l

    .macro  mul_plus s
    .if     \s
    slli    t2, a0, \s
    add     t1, t1, t2
    .else
    add     t1, t1, a0
    .endif
    .endm
    .macro  mul_minus s
    slli    t2, a0, \s
    sub     t1, t1, t2
    .endm
    .macro  mul_to_m                # the slot of m, 64 bytes each
    srli    t0, a1, 3
    andi    t0, t0, 15 << 6
    add     t0, t0, t4
    jr      t0
    .endm
    .macro  mul_to_h                # the slot of h, 32 bytes each, h = 0 at mul_m + 1536
    srai    t0, a1, 13
    slli    t0, t0, 5
    add     t0, t0, t4
    jalr    zero, 1536(t0)
    .endm

    .balign 64
    .balign 32                      # l = 0
    li      t1, 0
    mul_to_m
    .balign 32                      # l = 1
    mv      t1, a0
    mul_to_m
    .balign 32                      # l = 2
    slli    t1, a0, 1
    mul_to_m
    .balign 32                      # l = 3
    slli    t1, a0, 1
    mul_plus 0
    mul_to_m
    .balign 32                      # l = 4
    slli    t1, a0, 2
    mul_to_m
    .balign 32                      # l = 5
    slli    t1, a0, 2
    mul_plus 0
    mul_to_m
    .balign 32                      # l = 6
    slli    t1, a0, 2
    mul_plus 1
    mul_to_m
    .balign 32                      # l = 7
    slli    t1, a0, 3
    sub     t1, t1, a0
    mul_to_m
    .balign 32                      # l = 8
    slli    t1, a0, 3
    mul_to_m
    .balign 32                      # l = 9
    slli    t1, a0, 3
    mul_plus 0
    mul_to_m
    .balign 32                      # l = 10
    slli    t1, a0, 3
    mul_plus 1
    mul_to_m
    .balign 32                      # l = 11
    slli    t1, a0, 3
    mul_plus 0
    mul_plus 1
    mul_to_m
    .balign 32                      # l = 12
    slli    t1, a0, 3
    mul_plus 2
    mul_to_m
    .balign 32                      # l = 13
    slli    t1, a0, 3
    mul_plus 0
    mul_plus 2
    mul_to_m
    .balign 32                      # l = 14
    slli    t1, a0, 4
    mul_minus 1
    mul_to_m
    .balign 32                      # l = 15
    slli    t1, a0, 4
    sub     t1, t1, a0
    mul_to_m
    .balign 64
mul_m:
    .balign 64                      # m = 0
    mul_to_h
    .balign 64                      # m = 1
    mul_plus 4
    mul_to_h
    .balign 64                      # m = 2
    mul_plus 5
    mul_to_h
    .balign 64                      # m = 3
    mul_plus 4
    mul_plus 5
    mul_to_h
    .balign 64                      # m = 4
    mul_plus 6
    mul_to_h
    .balign 64                      # m = 5
    mul_plus 4
    mul_plus 6
    mul_to_h
    .balign 64                      # m = 6
    mul_plus 5
    mul_plus 6
    mul_to_h
    .balign 64                      # m = 7
    mul_plus 7
    mul_minus 4
    mul_to_h
    .balign 64                      # m = 8
    mul_plus 7
    mul_to_h
    .balign 64                      # m = 9
    mul_plus 4
    mul_plus 7
    mul_to_h
    .balign 64                      # m = 10
    mul_plus 5
    mul_plus 7
    mul_to_h
    .balign 64                      # m = 11
    mul_plus 4
    mul_plus 5
    mul_plus 7
    mul_to_h
    .balign 64                      # m = 12
    mul_plus 6
    mul_plus 7
    mul_to_h
    .balign 64                      # m = 13
    mul_plus 4
    mul_plus 6
    mul_plus 7
    mul_to_h
    .balign 64                      # m = 14
    mul_plus 8
    mul_minus 5
    mul_to_h
    .balign 64                      # m = 15
    mul_plus 8
    mul_minus 4
    mul_to_h
    .balign 64
    .balign 32                      # h = -16
    mul_minus 12
    mv      a0, t1
    jr      t5
    .balign 32                      # h = -15
    mul_minus 12
    mul_plus 8
    mv      a0, t1
    jr      t5
    .balign 32                      # h = -14
    mul_minus 12
    mul_plus 9
    mv      a0, t1
    jr      t5
    .balign 32                      # h = -13
    mul_minus 8
    mul_minus 10
    mul_minus 11
    mv      a0, t1
    jr      t5
    .balign 32                      # h = -12
    mul_minus 10
    mul_minus 11
    mv      a0, t1
    jr      t5
    .balign 32                      # h = -11
    mul_minus 8
    mul_minus 9
    mul_minus 11
    mv      a0, t1
    jr      t5
    .balign 32                      # h = -10
    mul_minus 9
    mul_minus 11
    mv      a0, t1
    jr      t5
    .balign 32                      # h = -9
    mul_minus 8
    mul_minus 11
    mv      a0, t1
    jr      t5
    .balign 32                      # h = -8
    mul_minus 11
    mv      a0, t1
    jr      t5
    .balign 32                      # h = -7
    mul_minus 11
    mul_plus 8
    mv      a0, t1
    jr      t5
    .balign 32                      # h = -6
    mul_minus 9
    mul_minus 10
    mv      a0, t1
    jr      t5
    .balign 32                      # h = -5
    mul_minus 8
    mul_minus 10
    mv      a0, t1
    jr      t5
    .balign 32                      # h = -4
    mul_minus 10
    mv      a0, t1
    jr      t5
    .balign 32                      # h = -3
    mul_minus 8
    mul_minus 9
    mv      a0, t1
    jr      t5
    .balign 32                      # h = -2
    mul_minus 9
    mv      a0, t1
    jr      t5
    .balign 32                      # h = -1
    mul_minus 8
    mv      a0, t1
    jr      t5
    .balign 32                      # h = 0
    mv      a0, t1
    jr      t5
    .balign 32                      # h = 1
    mul_plus 8
    mv      a0, t1
    jr      t5
    .balign 32                      # h = 2
    mul_plus 9
    mv      a0, t1
    jr      t5
    .balign 32                      # h = 3
    mul_plus 8
    mul_plus 9
    mv      a0, t1
    jr      t5
    .balign 32                      # h = 4
    mul_plus 10
    mv      a0, t1
    jr      t5
    .balign 32                      # h = 5
    mul_plus 8
    mul_plus 10
    mv      a0, t1
    jr      t5
    .balign 32                      # h = 6
    mul_plus 9
    mul_plus 10
    mv      a0, t1
    jr      t5
    .balign 32                      # h = 7
    mul_plus 11
    mul_minus 8
    mv      a0, t1
    jr      t5
    .balign 32                      # h = 8
    mul_plus 11
    mv      a0, t1
    jr      t5
    .balign 32                      # h = 9
    mul_plus 8
    mul_plus 11
    mv      a0, t1
    jr      t5
    .balign 32                      # h = 10
    mul_plus 9
    mul_plus 11
    mv      a0, t1
    jr      t5
    .balign 32                      # h = 11
    mul_plus 8
    mul_plus 9
    mul_plus 11
    mv      a0, t1
    jr      t5
    .balign 32                      # h = 12
    mul_plus 10
    mul_plus 11
    mv      a0, t1
    jr      t5
    .balign 32                      # h = 13
    mul_plus 8
    mul_plus 10
    mul_plus 11
    mv      a0, t1
    jr      t5
    .balign 32                      # h = 14
    mul_plus 12
    mul_minus 9
    mv      a0, t1
    jr      t5
    .balign 32                      # h = 15
    mul_plus 12
    mul_minus 8
    mv      a0, t1
    jr      t5
    .balign 32                      # h = 16
    mul_plus 12
    mv      a0, t1
    jr      t5

    .globl quiz_rank
    .type quiz_rank, @function
quiz_rank:                      # a0 = p * 1197 + o, p = a0, o = a1
    slli    t0, a0, 3               # 1197 = 63 * 19 and 19 = 2 * 9 + 1
    add     t0, t0, a0              # 9 p
    slli    t0, t0, 1
    add     t0, t0, a0              # 19 p
    slli    a0, t0, 6
    sub     a0, a0, t0              # 63 * 19 p
    add     a0, a0, a1
    ret
    .size quiz_rank, .-quiz_rank

    .globl quiz_slot
    .type quiz_slot, @function
quiz_slot:                      # a0 = quiz_states + 130 * i, i = a0
    slli    t0, a0, 7
    slli    a0, a0, 1
    lui     t1, %hi(quiz_states)
    add     a0, a0, t0
    addi    t1, t1, %lo(quiz_states)
    add     a0, a0, t1
    ret
    .size quiz_slot, .-quiz_slot

    .globl quiz_state_copy
    .type quiz_state_copy, @function
quiz_state_copy:                # element dst = element src, dst = a0, src = a1 (even)
    // 32 words and a halfword, 11 registers at a time, so no store waits for its load
    slli    t0, a0, 7
    slli    a0, a0, 1
    slli    t1, a1, 7
    slli    a1, a1, 1
    lui     t2, %hi(quiz_states)
    add     a0, a0, t0
    addi    t2, t2, %lo(quiz_states)
    add     a1, a1, t1
    add     a0, a0, t2
    add     a1, a1, t2
    lw      a2, 0(a1)
    lw      a3, 4(a1)
    lw      a4, 8(a1)
    lw      a5, 12(a1)
    lw      a6, 16(a1)
    lw      a7, 20(a1)
    lw      t0, 24(a1)
    lw      t1, 28(a1)
    lw      t2, 32(a1)
    lw      t3, 36(a1)
    lw      t4, 40(a1)
    sw      a2, 0(a0)
    sw      a3, 4(a0)
    sw      a4, 8(a0)
    sw      a5, 12(a0)
    sw      a6, 16(a0)
    sw      a7, 20(a0)
    sw      t0, 24(a0)
    sw      t1, 28(a0)
    sw      t2, 32(a0)
    sw      t3, 36(a0)
    sw      t4, 40(a0)
    lw      a2, 44(a1)
    lw      a3, 48(a1)
    lw      a4, 52(a1)
    lw      a5, 56(a1)
    lw      a6, 60(a1)
    lw      a7, 64(a1)
    lw      t0, 68(a1)
    lw      t1, 72(a1)
    lw      t2, 76(a1)
    lw      t3, 80(a1)
    lw      t4, 84(a1)
    sw      a2, 44(a0)
    sw      a3, 48(a0)
    sw      a4, 52(a0)
    sw      a5, 56(a0)
    sw      a6, 60(a0)
    sw      a7, 64(a0)
    sw      t0, 68(a0)
    sw      t1, 72(a0)
    sw      t2, 76(a0)
    sw      t3, 80(a0)
    sw      t4, 84(a0)
    lw      a2, 88(a1)
    lw      a3, 92(a1)
    lw      a4, 96(a1)
    lw      a5, 100(a1)
    lw      a6, 104(a1)
    lw      a7, 108(a1)
    lw      t0, 112(a1)
    lw      t1, 116(a1)
    lw      t2, 120(a1)
    lw      t3, 124(a1)
    lh      t4, 128(a1)
    sw      a2, 88(a0)
    sw      a3, 92(a0)
    sw      a4, 96(a0)
    sw      a5, 100(a0)
    sw      a6, 104(a0)
    sw      a7, 108(a0)
    sw      t0, 112(a0)
    sw      t1, 116(a0)
    sw      t2, 120(a0)
    sw      t3, 124(a0)
    sh      t4, 128(a0)
    ret
    .size quiz_state_copy, .-quiz_state_copy

    .globl quiz_mul16
    .type quiz_mul16, @function
quiz_mul16:                     # a0 = a * b, a = a0, b = a1 from -4096 to 4096
    lui     t4, %hi(mul_m)
    mv      t5, ra
    addi    t4, t4, %lo(mul_m)
    j       mul13
    .size quiz_mul16, .-quiz_mul16

    .globl quiz_net
    .type quiz_net, @function
quiz_net:                       # a0 = the sine of u in Q4.12, u = a0, tables at a1
    // every product has a factor from -4096 to 4096 (u, f, or a value of act), so mul13 does all
    lui     t4, %hi(mul_m)
    mv      a2, a1                  # a2 = &W[j]; B[j] at 16, V[j] at 32
    addi    t4, t4, %lo(mul_m)
    mv      a3, a0
    lh      a4, 48(a1)
    addi    a6, a1, 50              # TAB
    lui     a5, 16384 >> 12
    slli    a4, a4, 12              # the sum starts at B2 * 4096
    lui     a7, 32768 >> 12
    addi    t3, a1, 16              # the end of W
    addi    a7, a7, -1
1:  lh      a0, 0(a2)
    mv      a1, a3
    jal     t5, mul13
    lh      t0, 16(a2)
    srai    a0, a0, 12
    add     a0, a0, a5
    add     a0, a0, t0              # z + 16384
    bgez    a0, 2f                  # clamp to 0..32767
    li      a0, 0
2:  bge     a7, a0, 2f
    mv      a0, a7
2:  srli    t0, a0, 10              # i
    andi    a1, a0, 1023            # f
    slli    t0, t0, 1
    add     t0, t0, a6
    lh      t6, 0(t0)
    lh      a0, 2(t0)
    sub     a0, a0, t6
    jal     t5, mul13
    srai    a0, a0, 10
    add     a1, a0, t6              # act(z)
    lh      a0, 32(a2)
    addi    a2, a2, 2
    jal     t5, mul13
    add     a4, a4, a0
    bne     a2, t3, 1b
    srai    a0, a4, 12
    ret
    .size quiz_net, .-quiz_net

    .globl quiz_dfs
    .type quiz_dfs, @function
quiz_dfs:                       # a0 = sum over m = n..0 of (x ^ m), n = a0, x = a1
    // the frame of a level holds its own term x ^ n and its return address; x stays in a1
    beqz    a0, 1f
    addi    sp, sp, -16
    xor     t0, a0, a1
    sw      ra, 12(sp)
    addi    a0, a0, -1
    sw      t0, 8(sp)
    jal     ra, quiz_dfs
    lw      t0, 8(sp)
    lw      ra, 12(sp)
    addi    sp, sp, 16
    add     a0, a0, t0
    ret
1:  mv      a0, a1
    ret
    .size quiz_dfs, .-quiz_dfs
