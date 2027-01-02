#include "common/encoding.h"

.global main
main:
  mv s1, ra

  # Delegate VSSIP to HS and then VS.
  li t0, MIP_VSSIP
  csrw mideleg, t0

  # Delegate virtual-instruction exceptions to HS-mode.
  li t0, (1 << CAUSE_VIRTUAL_INSTRUCTION)
  csrs medeleg, t0

  # TW must be clear for the VTW case.
  li t0, MSTATUS_TW
  csrc mstatus, t0

  # Enter HS-mode.
  li t0, MSTATUS_MPP
  csrc mstatus, t0
  li t0, MSTATUS_MPP & (MSTATUS_MPP >> 1)
  csrs mstatus, t0
  la t0, hs_mode
  csrw mepc, t0
  mret

.align 4
hs_mode:
  la t0, hs_trap_handler
  csrw stvec, t0

  # Keep synchronous exceptions in HS-mode.
  csrw hedeleg, zero

  # Delegate VSSIP to VS-mode.
  li t0, MIP_VSSIP
  csrw hideleg, t0

  # Enable VS-local SSIP through the VSIE view.
  li t0, SIP_SSIP
  csrs vsie, t0

  # Make VSSIP pending through HVIP.
  li t0, MIP_VSSIP
  csrs hvip, t0

  # Verify the pending and locally enabled VS interrupt.
  li t0, SIP_SSIP
  csrr t1, vsip
  and t1, t1, t0
  beqz t1, fail_pending

  csrr t1, vsie
  and t1, t1, t0
  beqz t1, fail_local_enable

  # Disable global VS SIE.
  li t0, SSTATUS_SIE
  csrc vsstatus, t0
  csrr t1, vsstatus
  and t1, t1, t0
  bnez t1, fail_global_sie

  # TW=0 and VTW=1.
  li t0, HSTATUS_VTW
  csrs hstatus, t0

  # Enter VS-mode.
  li t0, HSTATUS_SPV
  csrs hstatus, t0
  li t0, SSTATUS_SPP
  csrs sstatus, t0
  la t0, guest
  csrw sepc, t0
  sret

.align 4
guest:
wfi_instruction:
  wfi

  # If WFI retires instead of trapping, this ECALL must fail the test.
  ecall

.align 4
hs_trap_handler:
  csrr t0, scause
  li t1, CAUSE_VIRTUAL_INSTRUCTION
  bne t0, t1, fail_wrong_cause

  # Verify that the exception came from the WFI instruction.
  csrr t0, sepc
  la t1, wfi_instruction
  bne t0, t1, fail_wrong_pc

  # Verify that the trap originated in VS-mode.
  csrr t0, hstatus
  andi t0, t0, HSTATUS_SPV
  beqz t0, fail_wrong_origin

  j pass

fail_pending:
  li a0, 11
  j return_to_caller

fail_local_enable:
  li a0, 12
  j return_to_caller

fail_global_sie:
  li a0, 13
  j return_to_caller

fail_wrong_cause:
  li a0, 14
  j return_to_caller

fail_wrong_pc:
  li a0, 15
  j return_to_caller

fail_wrong_origin:
  li a0, 16
  j return_to_caller

pass:
  li a0, 0
  j return_to_caller

return_to_caller:
  mv ra, s1
  ret
