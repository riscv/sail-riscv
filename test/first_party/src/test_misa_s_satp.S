#include "common/encoding.h"

#define MISA_S 18

.global main
main:
  mv s1, ra

  # set handler
  la t0, trap_access
  csrw mtvec, t0

  li   t0, 1 << MISA_S
  csrc misa, t0        # clear misa.S

test_access:
  # ensure that access to satp is prevented
  csrw satp, x0

  .balign 4
trap_access:
  csrr t0, mepc
  la t1, test_access
  bne t0, t1, fail
  j pass

pass:
  li a0, 0
  mv ra, s1
  ret

fail:
  li a0, 1
  mv ra, s1
  ret
