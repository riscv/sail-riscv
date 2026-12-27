#include "common/encoding.h"

# A fault-only-first load accepts any in-bounds vstart in the default
# configuration, where `extensions.V.vstart.zero_required.fault_only_first` is
# false. The other setting is covered by test_vleff_nonzero_vstart_illegal.S.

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

  # Buffer the load below reads from.
  la a0, scratch

  # s4 collects one bit per case that does not behave as expected, so that
  # the failure output names every case that is wrong.
  li s4, 0

  # The load must run to completion and clear vstart.
  vsetivli zero, 4, e8, m1, ta, ma
  li t0, 2
  csrw vstart, t0
  vle8ff.v v2, (a0)
  csrr t0, vstart
  beqz t0, end
  ori s4, s4, 0b01

end:
  mv a0, s4
  mv ra, t6
  ret

.balign 4
trap_handler:
  # No trap is expected at all, so stop the test rather than resuming the
  # instruction that trapped, which would just trap again.
  ori s4, s4, 0b10
  la t0, end
  csrw mepc, t0
  mret

.bss
.balign 16
scratch:
  .space 64
