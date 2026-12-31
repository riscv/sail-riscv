#include "common/encoding.h"

// Not all supported toolchains know Zvabd, so encode the instructions here.
// The register arguments are numbers. src1 is vs1 for .vv and rs1 for .vx.
#define VABD 0x15
#define VABDU 0x16

#define OPMVV 2
#define OPMVX 6

.macro zvabd funct6, funct3, vd, vs2, src1
  .4byte ((\funct6 << 26) | (1 << 25) | (\vs2 << 20) | (\src1 << 15) | \
          (\funct3 << 12) | (\vd << 7) | 0x57)
.endm

// Run an instruction with a register that is not a multiple of LMUL.
// This is reserved, and the model raises an illegal instruction exception.
.macro test_illegal funct6, funct3, vd, vs2, src1
  la t3, 1f
  la t4, 2f
1:
  zvabd \funct6, \funct3, \vd, \vs2, \src1
  j fail
2:
.endm

.macro test_all funct6
  // Aligned groups are fine. t3 is 0, so any exception fails the test.
  li t3, 0
  zvabd \funct6, OPMVV, 2, 4, 6
  zvabd \funct6, OPMVX, 2, 4, 5

  test_illegal \funct6, OPMVV, 3, 4, 6
  test_illegal \funct6, OPMVV, 2, 5, 6
  test_illegal \funct6, OPMVV, 2, 4, 7
  test_illegal \funct6, OPMVX, 3, 4, 5
  test_illegal \funct6, OPMVX, 2, 5, 5
.endm

.global main
main:
  // Save the return address and the original trap vector.
  mv t6, ra
  csrr t5, mtvec

  // Enable vector.
  li t0, MSTATUS_VS
  csrs mstatus, t0

  la t0, trap_handler
  csrw mtvec, t0

  vsetivli zero, 4, e32, m2, ta, ma

  test_all VABD
  test_all VABDU

  li a0, 0
  j done
fail:
  li a0, 1
done:
  csrw mtvec, t5
  mv ra, t6
  ret

// Continue at t4 after an illegal instruction exception at t3.
.balign 4
trap_handler:
  la t2, fail
  csrr t0, mcause
  li t1, CAUSE_ILLEGAL_INSTRUCTION
  bne t0, t1, 1f
  csrr t0, mepc
  bne t0, t3, 1f
  mv t2, t4
1:
  csrw mepc, t2
  mret
