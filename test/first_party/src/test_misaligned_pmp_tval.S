#include "common/encoding.h"

# A misaligned load that straddles a PMP boundary should report the
# address of the part that faulted in mtval, not the original address.

.global main
main:
  # U can access everything below `boundary` and nothing above it.
  la t0, boundary
  srli t0, t0, 2
  csrw pmpaddr0, t0
  li t0, PMP_TOR | PMP_R | PMP_W | PMP_X
  csrw pmpcfg0, t0
  la t0, handler
  csrw mtvec, t0

  # Do the load with U privilege through MPRV.
  li t0, MSTATUS_MPP
  csrc mstatus, t0
  li t0, MSTATUS_MPRV
  csrs mstatus, t0
  la t1, boundary
  lw t2, -2(t1)
  li t0, MSTATUS_MPRV
  csrc mstatus, t0
  # No trap.
  li a0, 1
  ret

.align 4
handler:
  li t0, MSTATUS_MPRV
  csrc mstatus, t0
  li a0, 2
  csrr t0, mcause
  li t1, CAUSE_LOAD_ACCESS
  bne t0, t1, 1f
  li a0, 3
  csrr t0, mtval
  la t1, boundary
  bne t0, t1, 1f
  li a0, 0
1:
  la t0, done
  csrw mepc, t0
  li t0, MSTATUS_MPP
  csrs mstatus, t0
  mret

done:
  ret

.data
.align 12
.zero 4096
boundary:
.zero 4096
