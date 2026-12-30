#include "common/encoding.h"

#define MISA_S 18

.global main
main:
  mv s1, ra

  li   t0, 1 << MISA_S
  csrc misa, t0        # clear misa.S
  # ensure that the architecture lookup does not cause a Sail assert
  csrw satp, x0

pass:
  li a0, 0
  mv ra, s1
  ret
