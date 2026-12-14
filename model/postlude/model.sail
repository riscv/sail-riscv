// =======================================================================================
// This Sail RISC-V architecture model, comprising all files and
// directories except where otherwise noted is subject the BSD
// two-clause license in the LICENSE file.
//
// SPDX-License-Identifier: BSD-2-Clause
// =======================================================================================

// Reset of hart state whose reset values the Privileged ISA leaves unspecified.
// Sstc timer-compare CSRs are first; mtimecmp, htimedelta, etc. can join later.
function reset_reserved() -> unit = {
  reset_sstc();
}

// Chip reset. This only does the minimum resets required by the RISC-V spec,
// plus implementation-defined reset of unspecified state.
function reset() -> unit = {
  // Come out of WFI/WRS.
  hart_state = HART_ACTIVE();

  reset_sys();
  reset_reserved();
  reset_vmem();

  reset_elp(); // initialize Zicfilp expected landing pad

  reset_triggers(); // initialize tinfos

  // To allow model extensions (code outside this repo) to perform additional reset.
  ext_reset();
}

// Initialize model state. This is only called once; not for every chip reset.
function init_model(config_filename : string) -> unit = {
  assert(config_is_valid(), (if   config_filename == ""
                             then "Default config"
                             else "Config in " ^ config_filename)
                             ^ " is invalid.");
  reset();
}

// For compatibility with the de facto boot interface, set a0=mhartid, a1=&dtb.
// The C++ code always places the DTB at the start of the ROM.
//
// See https://github.com/torvalds/linux/blob/master/Documentation/arch/riscv/boot.rst
function init_boot_requirements() -> unit = {
  X(Regno(10)) = mhartid;
  X(Regno(11)) = trunc(config memory.dtb_address : bits(64));
}
