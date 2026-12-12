#include "common/encoding.h"

#define VFWMACCBF16_VF_VM 25
#define VFWMACCBF16_VF_VS2 20
#define VFWMACCBF16_VF_FS1 15
#define VFWMACCBF16_VF_VD 7

#define FFLAGS_NV 0x10

.macro vfwmaccbf16_vf vd, fs1, vs2, vm
    .4byte (MATCH_VFWMACCBF16_VF | (\vm << VFWMACCBF16_VF_VM) | \
            (\vs2 << VFWMACCBF16_VF_VS2) | \
            (\fs1 << VFWMACCBF16_VF_FS1) | \
            (\vd << VFWMACCBF16_VF_VD))
.endm

.global main
main:
    # Save the return address and original trap vector.
    mv s1, ra
    csrr s2, mtvec

    # Enable floating-point and vector state.
    li t0, MSTATUS_FS | MSTATUS_VS
    csrs mstatus, t0

    # Put a properly NaN-boxed BF16 signaling NaN in f1.
    li t0, 0xffff7f81
    fmv.w.x f1, t0

    # Use known vector operands and one active element.
    vsetivli zero, 1, e16, m1, ta, ma
    vmv.v.i v16, 0

    # An active signaling-NaN scalar must set NV. This is a control for the
    # inactive-element checks below.
    csrw fflags, zero
    vfwmaccbf16_vf 8, 1, 16, 1
    csrr t0, fflags
    li t1, FFLAGS_NV
    bne t0, t1, fail

    # A masked-off signaling-NaN scalar must not set any exception flag.
    vmclr.m v0
    csrw fflags, zero
    vfwmaccbf16_vf 8, 1, 16, 0
    csrr t0, fflags
    bnez t0, fail

    # With vl=0, all elements are tail elements and must not set flags.
    vsetivli zero, 0, e16, m1, ta, ma
    csrw fflags, zero
    vfwmaccbf16_vf 8, 1, 16, 1
    csrr t0, fflags
    bnez t0, fail

    # Widening at LMUL=8 would require an EMUL of 16 for vd. The instruction
    # encoding is reserved and must raise an illegal-instruction exception.
    vsetivli zero, 1, e16, m8, ta, ma
    la t0, invalid_emul_trap_handler
    csrw mtvec, t0

invalid_emul_instruction:
    # vd=v0, fs1=f1, vs2=v16, unmasked.
    vfwmaccbf16_vf 0, 1, 16, 1
    j fail

.balign 4
invalid_emul_trap_handler:
    # Restore the original trap vector before checking the exception.
    csrw mtvec, s2
    la t2, fail

    csrr t0, mcause
    li t1, CAUSE_ILLEGAL_INSTRUCTION
    bne t0, t1, 1f

    csrr t0, mepc
    la t1, invalid_emul_instruction
    bne t0, t1, 1f

    la t2, pass
1:
    csrw mepc, t2
    mret

pass:
    csrw mtvec, s2
    li a0, 0
    mv ra, s1
    ret

fail:
    csrw mtvec, s2
    li a0, 1
    mv ra, s1
    ret
