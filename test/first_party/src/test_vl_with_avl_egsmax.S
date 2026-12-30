#include "common/encoding.h"

  // For vector crypto extensions, `vl` needs to consider `EGSMAX` in addition
  // to the user-specified `AVL`.
  //
  // This uses AVL = 20, VLMAX = 16 (VLEN = 256, e16, m1),
  // and requires extensions.V.vl_use_ceil = true.
  // Expected a0 = 16 (a multiple of 8, which is the EGS of Zvksh).
.global main
main:
  mv s1, ra

  # Enable vector.
  li t0, MSTATUS_VS
  csrs mstatus, t0

  # Set vl.
  li a1, 20
  vsetvli a0, a1, e16, m1, ta, ma
  li t0, 16
  bne a0, t0, fail

pass:
  li a0, 0
  mv ra, s1
  ret

fail:
  li a0, 1
  mv ra, s1
  ret
