// Verify that a reserved static rounding mode (rm = 0b101) triggers a fatal
// Sail reserved_behavior exception under the default Static_RM_Fatal setting.


.option norvc

.balign 4
.global main
main:
  // fadd.s f0, f0, f0 with rm = 0b101 -> 0x00005053
  .word 0x00005053
  li a0, 1
  ret
