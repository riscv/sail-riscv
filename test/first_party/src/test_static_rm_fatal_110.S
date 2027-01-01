// Verify that a reserved static rounding mode (rm = 0b110) triggers a fatal
// Sail reserved_behavior exception under the default Static_RM_Fatal setting.


.option norvc

.balign 4
.global main
main:
  // fadd.s f0, f0, f0 with rm = 0b110 -> 0x00006053
  .word 0x00006053
  li a0, 1
  ret
