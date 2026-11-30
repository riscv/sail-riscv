#include "common/encoding.h"

// Verify that a misaligned LR/SC or AMO reports a page fault before an access
// fault (riscv/riscv-isa-manual#3469), both when the address is in an invalid
// page and when it crosses from a valid page into an invalid page, and raises
// an access fault when all touched pages are valid.
// Run under both the default config and misaligned_lrsc_none_amo_access_fault.json.

#if __riscv_xlen == 32
// Sv32 megapages. Page A holds the program, page B is left invalid.
#define PAGE_A     0x80000000
#define PAGE_B     0x80400000
#define VPN_IDX_A  512
#define PTE_SHIFT  2
#define SATP_MODE_BITS (SATP32_MODE * SATP_MODE_SV32)
#else
// Sv39 gigapages. Page A holds the program, page B is left invalid.
#define PAGE_A     0x80000000
#define PAGE_B     0xC0000000
#define VPN_IDX_A  2
#define PTE_SHIFT  3
#define SATP_MODE_BITS ((SATP_MODE & ~(SATP_MODE << 1)) * SATP_MODE_SV39)
#endif

#define INVALID_ADDR   (PAGE_B + 0x41)
#define STRADDLE_ADDR  (PAGE_B - 2)

// Run the instruction with address in t0, expecting `cause` and `mtval` == t2.
// s1 holds the case number returned on failure.
#define CHECK_TRAP(n, cause, ...)                  \
  li s1, n;                                        \
  la s2, 1f;                                       \
  __VA_ARGS__;                                     \
  j fail;                                          \
1:                                                 \
  li t1, cause;                                    \
  bne s3, t1, fail;                                \
  bne s4, t2, fail

.global main
main:
  // Identity map page A, leaving every other page invalid.
  li t0, PAGE_A
  srli t0, t0, RISCV_PGSHIFT - PTE_PPN_SHIFT
  ori t0, t0, PTE_V | PTE_R | PTE_W | PTE_X | PTE_A | PTE_D
  la t1, page_table
  li t2, VPN_IDX_A
  slli t2, t2, PTE_SHIFT
  add t1, t1, t2
#if __riscv_xlen == 32
  sw t0, 0(t1)
#else
  sd t0, 0(t1)
#endif

  li t0, SATP_MODE_BITS
  la t1, page_table
  srli t1, t1, RISCV_PGSHIFT
  or t0, t0, t1
  csrw satp, t0
  sfence.vma

  la t0, mtrap
  csrw mtvec, t0

  // Translate M-mode data accesses as S-mode (MPRV = 1, MPP = S).
  li t0, MSTATUS_MPP
  csrc mstatus, t0
  li t0, MSTATUS_MPRV | (MSTATUS_MPP & (MSTATUS_MPP >> 1))
  csrs mstatus, t0

  // A misaligned address in an invalid page.
  li t0, INVALID_ADDR
  li t2, INVALID_ADDR
  CHECK_TRAP(1, CAUSE_LOAD_PAGE_FAULT, lr.w a0, (t0))
  CHECK_TRAP(2, CAUSE_STORE_PAGE_FAULT, sc.w a0, a1, (t0))
  CHECK_TRAP(3, CAUSE_STORE_PAGE_FAULT, amoadd.w a0, a1, (t0))

  // A misaligned address crossing from page A into the invalid page B.
  li t0, STRADDLE_ADDR
  li t2, PAGE_B
  CHECK_TRAP(4, CAUSE_LOAD_PAGE_FAULT, lr.w a0, (t0))
  CHECK_TRAP(5, CAUSE_STORE_PAGE_FAULT, sc.w a0, a1, (t0))
  CHECK_TRAP(6, CAUSE_STORE_PAGE_FAULT, amoadd.w a0, a1, (t0))

  // A misaligned address in the valid page A, crossing a 4 KiB boundary.
  la t0, buffer
  li t1, 4096 - 2
  add t0, t0, t1
  mv t2, t0
  CHECK_TRAP(7, CAUSE_LOAD_ACCESS, lr.w a0, (t0))
  CHECK_TRAP(8, CAUSE_STORE_ACCESS, sc.w a0, a1, (t0))
  CHECK_TRAP(9, CAUSE_STORE_ACCESS, amoadd.w a0, a1, (t0))

  li s1, 0
  j done

fail:
  // The case number is in s1.
done:
  li t0, MSTATUS_MPRV
  csrc mstatus, t0
  csrw satp, zero
  sfence.vma
  la t0, trap_handler
  csrw mtvec, t0
  mv a0, s1
  ret

// Record the trap, restore MPP = S (trapping into M-mode sets MPP = M), and resume at s2.
.align 4
mtrap:
  csrr s3, mcause
  csrr s4, mtval
  li t1, MSTATUS_MPP
  csrc mstatus, t1
  li t1, MSTATUS_MPP & (MSTATUS_MPP >> 1)
  csrs mstatus, t1
  jr s2

.bss
.align 12
page_table:
  .zero 4096
buffer:
  .zero 8192
