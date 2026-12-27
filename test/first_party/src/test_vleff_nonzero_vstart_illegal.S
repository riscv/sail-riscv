#include "common/encoding.h"

# The vector spec permits an implementation to raise an illegal instruction
# exception for "a value of vstart that the implementation can never produce
# when executing that same instruction with the same vtype setting". A
# fault-only-first load reduces vl instead of reporting a trap on an element
# after the first, so a hart that never interrupts one part-way never produces
# a non-zero vstart for it and is permitted to trap on one, see
# https://github.com/riscv/riscv-isa-manual/issues/3399
#
# This test runs with `extensions.V.vstart.zero_required.fault_only_first` set,
# which selects that behaviour for the fault-only-first loads alone.

.global main
main:
  # Save return address in a temporary register.
  mv t6, ra

  # Enable vector.
  li t0, MSTATUS_VS
  csrs mstatus, t0

  # Set trap handler.
  la t0, trap_handler
  csrw mtvec, t0

  # Buffer the loads below read from.
  la a0, scratch

  # s1 is the address of the instruction that is expected to raise an illegal
  # instruction exception, or zero when no trap is expected.
  li s1, 0
  # s3 is set by the trap handler when the expected trap has occurred.
  li s3, 0
  # s4 collects one bit per case that does not behave as expected, so that
  # the failure output names every case that is wrong.
  li s4, 0

  # Case 1: an ordinary unit-stride load accepts any in-bounds vstart, and
  # this option must not change that. A trap here reaches unexpected_trap,
  # because s1 is still zero.
  vsetivli zero, 4, e8, m1, ta, ma
  li t0, 2
  csrw vstart, t0
  vle8.v v1, (a0)

  # Case 2: the fault-only-first load traps on the same vstart.
  vsetivli zero, 4, e8, m1, ta, ma
  li t0, 2
  csrw vstart, t0
  la s1, case_2_instruction
case_2_instruction:
  vle8ff.v v2, (a0)
  bnez s3, end
  ori s4, s4, 0b01

end:
  mv a0, s4
  mv ra, t6
  ret

.balign 4
trap_handler:
  # Only an illegal instruction exception raised by the instruction that is
  # expected to trap is acceptable.
  csrr t0, mepc
  csrr t1, mcause
  li t2, CAUSE_ILLEGAL_INSTRUCTION
  bne t1, t2, unexpected_trap
  bne t0, s1, unexpected_trap

  # Resume after the trapping instruction and record that it trapped.
  addi t0, t0, 4
  csrw mepc, t0
  li s3, 1
  mret

unexpected_trap:
  # Stop the test, since resuming the instruction that trapped unexpectedly
  # would just trap again.
  ori s4, s4, 0b10
  la t0, end
  csrw mepc, t0
  mret

.bss
.balign 16
scratch:
  .space 64
