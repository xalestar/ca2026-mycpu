// SPDX-License-Identifier: MIT
// quiz-enc: write the instruction builders of Problem A of the quiz here, in RV32I
// assembly. The contracts are in quiz-enc.h; the checks in main.c say what each
// routine must return, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); the arguments are in a0, a1, ... and the word comes back in a0; s0 to
// s11 and sp must come back as they were; a routine may call another one of this file.

    .text

    .globl quiz_mk_i
    .type quiz_mk_i, @function
quiz_mk_i:                      # a0 = opcode, a1 = funct3, a2 = rd, a3 = rs1, a4 = imm (12 bits)
    slli    a1, a1, 12
    slli    a2, a2, 7
    slli    a3, a3, 15
    slli    a4, a4, 20              # drops the bits above the 12 of the field
    or      a0, a0, a1
    or      a2, a2, a3
    or      a0, a0, a4
    or      a0, a0, a2
    ret
    .size quiz_mk_i, .-quiz_mk_i

    .globl quiz_mk_s
    .type quiz_mk_s, @function
quiz_mk_s:                      # a0 = funct3, a1 = rs1, a2 = rs2, a3 = imm (-2048 to 2047)
    andi    t0, a3, 31              # imm[4:0], to 11:7
    sub     a2, a2, t0
    slli    a0, a0, 12
    add     a2, a2, a3              # imm[11:5] above rs2, one shift for both
    slli    a1, a1, 15
    slli    a2, a2, 20
    or      a0, a0, a1
    slli    t0, t0, 7
    or      a0, a0, a2
    ori     t0, t0, 0x23
    or      a0, a0, t0
    ret
    .size quiz_mk_s, .-quiz_mk_s

    .globl quiz_mk_b
    .type quiz_mk_b, @function
quiz_mk_b:                      # a0 = funct3, a1 = rs1, a2 = rs2, a3 = off (even, -4096 to 4094)
    // fields that are neighbors in the word are joined first, so that they share their shifts
    slli    t1, a3, 20
    andi    t0, a3, 0x1e            # off[4:1], to 11:8
    srli    t1, t1, 31              # off[11], to 7
    andi    t2, a3, 0x7e0           # off[10:5], to 30:25
    srli    a3, a3, 31              # off[12], the sign, to 31
    or      t0, t0, t1
    slli    a3, a3, 11
    or      a2, a2, t2
    slli    a1, a1, 3
    or      a2, a2, a3
    or      a0, a0, a1
    slli    a2, a2, 20
    slli    a0, a0, 12
    slli    t0, t0, 7
    or      a0, a0, a2
    ori     t0, t0, 0x63
    or      a0, a0, t0
    ret
    .size quiz_mk_b, .-quiz_mk_b

    .globl quiz_mk_j
    .type quiz_mk_j, @function
quiz_mk_j:                      # a0 = rd, a1 = off (even, -1048576 to 1048574)
    lui     t0, 0x800ff             # off[19:12] stay in place, and so does the sign, off[20]
    andi    t1, a1, 0x7fe           # off[10:1] to 30:21
    srli    t2, a1, 11              # off[11] to 20
    and     t0, t0, a1
    slli    t1, t1, 20
    andi    t2, t2, 1
    slli    a0, a0, 7
    or      t0, t0, t1
    slli    t2, t2, 20
    ori     a0, a0, 0x6f
    or      t0, t0, t2
    or      a0, a0, t0
    ret
    .size quiz_mk_j, .-quiz_mk_j

    .globl quiz_mk_u
    .type quiz_mk_u, @function
quiz_mk_u:                      # a0 = opcode (lui 0x37, auipc 0x17), a1 = rd, a2 = imm20
    slli    a1, a1, 7
    slli    a2, a2, 12
    or      a0, a0, a1
    or      a0, a0, a2
    ret
    .size quiz_mk_u, .-quiz_mk_u
