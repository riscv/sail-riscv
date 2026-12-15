#include "common/encoding.h"

# Segment 1 of a fault-only-first load faults on field 0, and field 1 has a
# load trigger. vl should be trimmed to 1 without reaching the trigger.

.global main
main:
  li t0, MSTATUS_VS
  csrs mstatus, t0
  la t0, handler
  csrw mtvec, t0

  # No access to field 0 of segment 1, full access to everything else.
  la t1, data
  addi t0, t1, 8
  srli t0, t0, 2
  csrw pmpaddr0, t0
  li t0, 0xFFFFFFFF
  csrw pmpaddr1, t0
  li t0, (PMP_NAPOT | PMP_R | PMP_W | PMP_X) << 8 | PMP_NA4
  csrw pmpcfg0, t0

  # mcontrol6 load trigger on field 1 of segment 1, for M and U.
  csrw tselect, zero
  addi t0, t1, 12
  csrw tdata2, t0
  li t0, (6 << (__riscv_xlen - 4)) | (1 << 6) | (1 << 3) | 1
  csrw tdata1, t0

  vsetivli zero, 4, e32, m1, ta, ma

  # Do the load with U privilege through MPRV. MIE lets the trigger fire in M.
  li t0, MSTATUS_MPP
  csrc mstatus, t0
  li t0, MSTATUS_MPRV | MSTATUS_MIE
  csrs mstatus, t0
  vlseg2e32ff.v v8, (t1)
  csrc mstatus, t0

  csrw tdata1, zero
  li a0, 1
  csrr t0, vl
  li t1, 1
  bne t0, t1, 1f
  li a0, 2
  vmv.x.s t0, v8
  li t1, 11
  bne t0, t1, 1f
  li a0, 3
  vmv.x.s t0, v9
  li t1, 22
  bne t0, t1, 1f
  li a0, 0
1:
  ret

.align 4
handler:
  # Any trap is a failure.
  li t0, MSTATUS_MPRV
  csrc mstatus, t0
  csrw tdata1, zero
  li a0, 4
  la t0, 1b
  csrw mepc, t0
  li t0, MSTATUS_MPP
  csrs mstatus, t0
  mret

.data
.align 4
data:
  .word 11, 22, 33, 44, 55, 66, 77, 88
