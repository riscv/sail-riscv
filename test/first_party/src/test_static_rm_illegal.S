#include "common/encoding.h"

// Test reserved static rounding modes (rm = 0b101 and 0b110) when
// `base.reserved_behavior.static_rm` is set to `Static_RM_Illegal`,
// and verify that legal static rounding modes (0b000..0b100) and dynamic
// rounding mode (0b111, governed by fcsr.FRM) continue to work normally.


.option norvc

// Execute `word` and verify it raises an illegal-instruction exception
// with mtval == word and mepc pointing at it.
.macro check_illegal word
  li s2, \word
  la s3, 1f
  li s4, 0
1:
  .word \word
  beqz s4, fail
.endm

.balign 4
.global main
main:
  csrr s0, mtvec
  la t0, illegal_handler
  csrw mtvec, t0

  // Clear fcsr so FRM = 0b000 (RNE) and flags = 0.
  csrw fcsr, zero

  // Legal static rounding modes (rm = 0b000 .. 0b100) must not trap.
  fadd.s f0, f0, f0, rne
  fadd.s f0, f0, f0, rtz
  fadd.s f0, f0, f0, rdn
  fadd.s f0, f0, f0, rup
  fadd.s f0, f0, f0, rmm

  // Dynamic rounding mode (rm = 0b111) with legal fcsr.FRM = 0b000 must not trap.
  fadd.s f0, f0, f0, dyn

  // Dynamic rounding mode (rm = 0b111) with reserved fcsr.FRM = 0b101 must still
  // follow fcsr_rm ("Fcsr_RM_Illegal" in default config).
  li t0, (0b101 << 5)
  csrw fcsr, t0
  // fadd.s f0, f0, f0, dyn -> 0x00007053
  check_illegal 0x00007053
  csrw fcsr, zero

  // Reserved static rounding modes rm = 0b101 and 0b110 must trap as illegal
  // instructions under Static_RM_Illegal regardless of fcsr.FRM.
  // fadd.s f0, f0, f0 with rm = 0b101 -> 0x00005053
  check_illegal 0x00005053
  // fadd.s f0, f0, f0 with rm = 0b110 -> 0x00006053
  check_illegal 0x00006053

pass:
  li a0, 0
  j done
fail:
  li a0, 1
done:
  csrw mtvec, s0
  ret

.p2align 6
illegal_handler:
  csrr t0, mcause
  li t1, CAUSE_ILLEGAL_INSTRUCTION
  bne t0, t1, fail
  csrr t0, mepc
  bne t0, s3, fail
  csrr t0, mtval
  bne t0, s2, fail
  li s4, 1
  addi t0, s3, 4
  csrw mepc, t0
  mret
