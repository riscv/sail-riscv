#include "common/encoding.h"

// A test for SGEIE when GEILEN is 0 and
// `extensions.H.sgeie_writable_when_geilen_zero` is false. The override
// config sets GEILEN to 0 and makes `mideleg`.SGEI writable. SGEIE in
// `hie` and `mie` is read-only zero regardless of `mideleg`.SGEI.

.global main
main:
  # Save the return address.
  mv s1, ra

  li s2, MIP_SGEIP

  # mideleg.SGEI is writable.
mideleg_writable:
  csrs mideleg, s2
  csrr t0, mideleg
  and t0, t0, s2
  bne t0, s2, fail

  # SGEIE is read-only zero through both hie and mie.
sgeie_read_only_zero:
  csrs hie, s2
  csrr t0, hie
  and t0, t0, s2
  bnez t0, fail
  csrs mie, s2
  csrr t0, mie
  and t0, t0, s2
  bnez t0, fail

  # The same holds while mideleg.SGEI is zero.
mideleg_clear:
  csrc mideleg, s2
  csrs hie, s2
  csrr t0, hie
  and t0, t0, s2
  bnez t0, fail
  csrs mie, s2
  csrr t0, mie
  and t0, t0, s2
  bnez t0, fail

pass:
  csrw mie, zero
  li a0, 0
  mv ra, s1
  ret

fail:
  li a0, 1
  mv ra, s1
  ret
