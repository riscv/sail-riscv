#include "common/encoding.h"

// A test for the `extensions.H.sgeie_writable_when_geilen_zero`
// configuration parameter. The override config sets GEILEN to 0, makes
// `mideleg`.SGEI writable and SGEIE writable.
//
// See RISC-V Privileged ISA: "For bits of mideleg that are zero, the
// corresponding bits in hideleg, hip, and hie are read-only zeros." and
// "SGEIE, VSEIE, VSTIE, and VSSIE in mie are aliases for the same bits
// in hie."

.global main
main:
  # Save the return address.
  mv s1, ra

  li s2, MIP_SGEIP

  # hgeie is read-only zero when GEILEN is 0.
hgeie_zero:
  li t0, -1
  csrw hgeie, t0
  csrr t0, hgeie
  bnez t0, fail

  # mideleg.SGEI is writable.
mideleg_writable:
  csrs mideleg, s2
  csrr t0, mideleg
  and t0, t0, s2
  bne t0, s2, fail

  # While mideleg.SGEI is one, SGEIE is writable through both hie and
  # mie, and both views agree.
sgeie_writable:
  csrw mie, zero
  csrs hie, s2
  csrr t0, mie
  and t0, t0, s2
  bne t0, s2, fail
  csrc mie, s2
  csrr t0, hie
  and t0, t0, s2
  bnez t0, fail
  csrs mie, s2
  csrr t0, hie
  and t0, t0, s2
  bne t0, s2, fail

  # Clearing mideleg.SGEI makes SGEIE read-only zero.
mideleg_clear:
  csrc mideleg, s2
  csrr t0, mie
  and t0, t0, s2
  bnez t0, fail
  csrr t0, hie
  and t0, t0, s2
  bnez t0, fail
  csrs hie, s2
  csrr t0, hie
  and t0, t0, s2
  bnez t0, fail
  csrs mie, s2
  csrr t0, mie
  and t0, t0, s2
  bnez t0, fail

  # SGEIE does not come back when mideleg.SGEI is set again.
mideleg_set_again:
  csrs mideleg, s2
  csrr t0, mie
  and t0, t0, s2
  bnez t0, fail

  # SGEIP never becomes pending.
sgeip_zero:
  csrr t0, mip
  and t0, t0, s2
  bnez t0, fail
  csrr t0, hip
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
