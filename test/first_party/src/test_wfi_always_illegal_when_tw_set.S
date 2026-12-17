#include "common/encoding.h"

.global main
main:
  mv s1, ra

  la t0, trap_handler
  csrw mtvec, t0

  # Delegate SSIP to S-mode and enable it locally.
  li t0, MIP_SSIP
  csrw mideleg, t0
  csrw mie, t0

  # TW is set: WFI in S-mode must raise illegal instruction.
  li t0, MSTATUS_TW
  csrs mstatus, t0

  # Enter S-mode.
  li t0, MSTATUS_MPP
  csrc mstatus, t0
  li t0, MSTATUS_MPP & (MSTATUS_MPP >> 1)
  csrs mstatus, t0
  la t0, s_mode
  csrw mepc, t0
  mret

.align 4
s_mode:
  # Disable global SIE while keeping local SSIE enabled.
  li t0, SSTATUS_SIE
  csrc sstatus, t0

  # Make SSIP pending.
  li t0, SIP_SSIP
  csrs sip, t0

  # Verify that SSIP is pending and locally enabled.
  csrr t1, sip
  and t1, t1, t0
  beqz t1, fail_to_m

  csrr t1, sie
  and t1, t1, t0
  beqz t1, fail_to_m

  # Verify that global SIE is disabled.
  li t0, SSTATUS_SIE
  csrr t1, sstatus
  and t1, t1, t0
  bnez t1, fail_to_m

wfi_instruction:
  wfi

  # If WFI retires instead of trapping, fail.
fail_to_m:
  ecall

.align 4
trap_handler:
  csrr t0, mcause
  li t1, CAUSE_ILLEGAL_INSTRUCTION
  bne t0, t1, trap_fail

  # Verify that the exception came from the WFI instruction.
  csrr t0, mepc
  la t1, wfi_instruction
  bne t0, t1, trap_fail

  # Verify that the previous privilege was S-mode.
  csrr t0, mstatus
  li t1, MSTATUS_MPP
  and t0, t0, t1
  li t1, MSTATUS_MPP & (MSTATUS_MPP >> 1)
  bne t0, t1, trap_fail

  la t0, pass
  j return_to_m

trap_fail:
  la t0, fail

return_to_m:
  csrw mepc, t0

  # Return to M-mode.
  csrr t0, mstatus
  li t1, MSTATUS_MPP
  or t0, t0, t1
  csrw mstatus, t0
  mret

pass:
  li a0, 0
  mv ra, s1
  ret

fail:
  li a0, 1
  mv ra, s1
  ret
