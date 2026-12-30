#include "common/encoding.h"

# Two chained load triggers match addresses in [lo, hi). A strided load whose
# elements are all outside that range must not fire them, even if one element
# matches >= lo and another one matches < hi.

#define MCONTROL6_M_LOAD ((6 << (__riscv_xlen - 4)) | (1 << 6) | 1)

.global main
main:
  li t0, MSTATUS_VS | MSTATUS_MIE
  csrs mstatus, t0
  la t0, handler
  csrw mtvec, t0

  # Trigger 0: >= lo, chained to trigger 1: < hi.
  la t1, lo
  la t2, hi
  csrwi tselect, 1
  csrw tdata2, t2
  li t0, MCONTROL6_M_LOAD | (3 << 7)
  csrw tdata1, t0
  csrwi tselect, 0
  csrw tdata2, t1
  li t0, MCONTROL6_M_LOAD | (2 << 7) | (1 << 11)
  csrw tdata1, t0

  vsetivli zero, 2, e32, m1, ta, ma

  # Element 0 is at hi, element 1 is at lo - 4.
  li a1, 0
  li a0, 1
  li t0, -12
  vlse32.v v8, (t2), t0
  bnez a1, 1f

  # Element 0 is at hi, element 1 is at lo.
  li a0, 2
  li t0, -8
  vlse32.v v8, (t2), t0
  li t0, 1
  bne a1, t0, 1f

  # It fired on element 1.
  li a0, 3
  bne a2, t0, 1f
  bne a3, t1, 1f
  li a0, 0
1:
  csrwi tselect, 0
  csrw tdata1, zero
  csrwi tselect, 1
  csrw tdata1, zero
  ret

.align 4
handler:
  # Count the breakpoints and skip the load.
  csrr a4, mcause
  li a5, CAUSE_BREAKPOINT
  bne a4, a5, 2f
  addi a1, a1, 1
  csrr a2, vstart
  csrr a3, mtval
  csrw vstart, zero
  csrr a4, mepc
  addi a4, a4, 4
  csrw mepc, a4
  mret
2:
  li a0, 4
  la a4, 1b
  csrw mepc, a4
  mret

.data
.align 4
  .word 0, 0, 0
  .word 1
lo:
  .word 2, 3
hi:
  .word 4
