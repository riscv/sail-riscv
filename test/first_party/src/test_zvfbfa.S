#include "common/encoding.h"

// Basic checks for Zvfbfa (vtype.altfmt = 1).
//
// vtype is written with vsetvl so that the assembler does not need to know
// about the `e16alt`/`e8alt` syntax.

#define VTYPE_ALTFMT (1 << 8)
#define VTYPE_E8     (0 << 3)
#define VTYPE_E16    (1 << 3)
#define VTYPE_E32    (2 << 3)

#define FFLAGS_NV 0x10

// Raw encodings of `vsetvli t2, t0, zimm` and `vsetivli t2, uimm, zimm`.
#define VSETVLI_T2_T0(zimm) (((zimm) << 20) | (5 << 15) | (7 << 12) | (7 << 7) | 0x57)
#define VSETIVLI_T2(uimm, zimm) ((3 << 30) | ((zimm) << 20) | ((uimm) << 15) | (7 << 12) | (7 << 7) | 0x57)

// Set vtype to `vtype` (LMUL=1, tu, mu) with AVL `avl`.
.macro set_vtype vtype, avl
  li t0, \avl
  li t1, \vtype
  vsetvl zero, t0, t1
.endm

// Check that element 0 of `vreg`, masked to `mask`, equals `expected`.
.macro check_elem0 vreg, mask, expected
  vmv.x.s t0, \vreg
  li t1, \mask
  and t0, t0, t1
  li t1, \expected
  bne t0, t1, fail
.endm

// Check that fflags equals `expected`.
.macro check_fflags expected
  csrr t0, fflags
  li t1, \expected
  bne t0, t1, fail
.endm

// Check that `insn` raises an illegal-instruction exception.
.macro expect_illegal insn:vararg
  la s3, 1f
  li s4, 0
1:
  \insn
  beqz s4, fail
.endm

.global main
main:
  mv s1, ra
  csrr s0, mtvec
  la t0, illegal_handler
  csrw mtvec, t0

  li t0, MSTATUS_VS | MSTATUS_FS
  csrs mstatus, t0
  // Round to nearest, ties to even.
  csrwi frm, 0

  // vsetvl with altfmt=1 and SEW=16 is legal.
  li t0, 1
  li t1, VTYPE_ALTFMT | VTYPE_E16
  vsetvl t2, t0, t1
  li t3, 1
  bne t2, t3, fail
  csrr t0, vtype
  bne t0, t1, fail

  // vsetvli and vsetivli with altfmt=1 (e16alt and e8alt).
  li t0, 1
  .word VSETVLI_T2_T0(VTYPE_ALTFMT | VTYPE_E16)
  li t3, 1
  bne t2, t3, fail
  csrr t0, vtype
  li t1, VTYPE_ALTFMT | VTYPE_E16
  bne t0, t1, fail
  .word VSETIVLI_T2(1, VTYPE_ALTFMT | VTYPE_E8)
  bne t2, t3, fail
  csrr t0, vtype
  li t1, VTYPE_ALTFMT | VTYPE_E8
  bne t0, t1, fail

  // A nonzero reserved vtr bit sets vtype.vill.
  li t0, 1
  .word VSETVLI_T2_T0((1 << 9) | VTYPE_ALTFMT | VTYPE_E16)
  bnez t2, fail
  csrr t0, vtype
  bgez t0, fail
  .word VSETIVLI_T2(1, (1 << 9) | VTYPE_E16)
  bnez t2, fail
  csrr t0, vtype
  bgez t0, fail

  set_vtype VTYPE_ALTFMT | VTYPE_E16, 1

  // vfadd.vv: 1.0 + 2.0 = 3.0
  li t0, 0x3f80
  vmv.v.x v1, t0
  li t0, 0x4000
  vmv.v.x v2, t0
  vfadd.vv v3, v1, v2
  check_elem0 v3, 0xffff, 0x4040

  // vfmul.vf with a NaN-boxed BF16 scalar: 3.0 * 1.5 = 4.5
  li t0, 0x3fc0
  fmv.h.x f1, t0
  vfmul.vf v4, v3, f1
  check_elem0 v4, 0xffff, 0x4090

  // vfmacc.vv: 4.5 + 3.0 * 2.0 = 10.5
  vfmacc.vv v4, v3, v2
  check_elem0 v4, 0xffff, 0x4128

  // vfwcvt.f.f.v: BF16 3.0 -> FP32 3.0
  vfwcvt.f.f.v v8, v3
  set_vtype VTYPE_E32, 1
  check_elem0 v8, 0xffffffff, 0x40400000

  // vfncvt.f.f.w: FP32 pi -> BF16 (RNE)
  li t0, 0x40490fdb
  vmv.v.x v10, t0
  set_vtype VTYPE_ALTFMT | VTYPE_E16, 1
  vfncvt.f.f.w v12, v10
  check_elem0 v12, 0xffff, 0x4049

  // vfwcvt.f.x.v with SEW=8: int8 -3 -> BF16 -3.0
  set_vtype VTYPE_ALTFMT | VTYPE_E8, 1
  li t0, -3
  vmv.v.x v14, t0
  vfwcvt.f.x.v v16, v14
  set_vtype VTYPE_E16, 1
  check_elem0 v16, 0xffff, 0xc040

  // vfncvt.x.f.w with SEW=8: BF16 127.5 rounds to 128, which saturates to
  // 127 and raises only the invalid flag (no inexact).
  set_vtype VTYPE_E16, 1
  li t0, 0x42ff
  vmv.v.x v18, t0
  set_vtype VTYPE_ALTFMT | VTYPE_E8, 1
  csrw fflags, zero
  vfncvt.x.f.w v20, v18
  check_fflags FFLAGS_NV
  check_elem0 v20, 0xff, 0x7f

  // vfncvt.xu.f.w with SEW=8: BF16 -1.0 saturates to 0 and raises invalid.
  set_vtype VTYPE_E16, 1
  li t0, 0xbf80
  vmv.v.x v18, t0
  set_vtype VTYPE_ALTFMT | VTYPE_E8, 1
  csrw fflags, zero
  vfncvt.xu.f.w v20, v18
  check_fflags FFLAGS_NV
  check_elem0 v20, 0xff, 0

  // vfrec7.v: 1/2^127 is subnormal and is not exactly representable in BF16.
  // It is rounded towards zero and no flags are raised.
  set_vtype VTYPE_ALTFMT | VTYPE_E16, 1
  li t0, 0x7f00
  vmv.v.x v1, t0
  csrw fflags, zero
  vfrec7.v v2, v1
  check_fflags 0
  check_elem0 v2, 0xffff, 0x003f

  // vfclass.v: -0.0 -> negative zero (bit 3)
  li t0, 0x8000
  vmv.v.x v1, t0
  vfclass.v v2, v1
  check_elem0 v2, 0xffff, 0x8

  // vfmin/vfmax return the other operand for a NaN input, and only raise
  // invalid for a signaling NaN.
  li t0, 0x7fc0
  vmv.v.x v1, t0
  li t0, 0x3f80
  vmv.v.x v2, t0
  csrw fflags, zero
  vfmin.vv v3, v1, v2
  check_fflags 0
  check_elem0 v3, 0xffff, 0x3f80
  li t0, 0x7f81
  vmv.v.x v5, t0
  vfmax.vv v3, v5, v2
  check_fflags FFLAGS_NV
  check_elem0 v3, 0xffff, 0x3f80

  // vfmin.vv: -0.0 is smaller than +0.0.
  li t0, 0x8000
  vmv.v.x v6, t0
  vmv.v.i v7, 0
  vfmin.vv v3, v7, v6
  check_elem0 v3, 0xffff, 0x8000

  // vmfeq is quiet, vmflt and vmfge are signaling for a quiet NaN.
  csrw fflags, zero
  vmfeq.vv v3, v1, v2
  check_fflags 0
  check_elem0 v3, 0x1, 0
  vmflt.vv v3, v1, v2
  check_fflags FFLAGS_NV
  check_elem0 v3, 0x1, 0
  csrw fflags, zero
  vmfge.vf v3, v1, f1
  check_fflags FFLAGS_NV
  check_elem0 v3, 0x1, 0

  // Ordered compares: 1.0 < 2.0, 1.0 <= 1.0, 2.0 > 1.5 (f1).
  li t0, 0x4000
  vmv.v.x v4, t0
  csrw fflags, zero
  vmflt.vv v3, v2, v4
  check_elem0 v3, 0x1, 1
  vmfle.vv v3, v2, v2
  check_elem0 v3, 0x1, 1
  vmfgt.vf v3, v4, f1
  check_elem0 v3, 0x1, 1
  vmfgt.vf v3, v2, f1
  check_elem0 v3, 0x1, 0
  check_fflags 0

  // Instructions that are not part of Zvfbfa are reserved when altfmt=1,
  // even when vl=0.
  set_vtype VTYPE_ALTFMT | VTYPE_E16, 0
  expect_illegal vfdiv.vv v3, v1, v2
  expect_illegal vfdiv.vf v3, v1, f1
  expect_illegal vfrdiv.vf v3, v1, f1
  expect_illegal vfsqrt.v v3, v1
  expect_illegal vfredusum.vs v3, v1, v2
  expect_illegal vfcvt.x.f.v v3, v1
  expect_illegal vfwcvt.x.f.v v8, v1

  // altfmt=1 with SEW=32 is reserved and sets vtype.vill.
  li t0, 1
  li t1, VTYPE_ALTFMT | VTYPE_E32
  vsetvl t2, t0, t1
  bnez t2, fail
  csrr t0, vtype
  bgez t0, fail

pass:
  li a0, 0
  j done
fail:
  li a0, 1
done:
  csrw mtvec, s0
  mv ra, s1
  ret

.p2align 6
illegal_handler:
  csrr t0, mcause
  li t1, CAUSE_ILLEGAL_INSTRUCTION
  bne t0, t1, 1f
  csrr t0, mepc
  bne t0, s3, 1f
  li s4, 1
  addi t0, t0, 4
  csrw mepc, t0
  mret
1:
  la t0, fail
  csrw mepc, t0
  mret
