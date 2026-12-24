// =======================================================================================
// This Sail RISC-V architecture model, comprising all files and
// directories except where otherwise noted is subject the BSD
// two-clause license in the LICENSE file.
//
// SPDX-License-Identifier: BSD-2-Clause
// =======================================================================================

// This aggregates the information from the interrupts controllers in
// the system, which currently are the CLINT and the SIG.

function legalize_external_interrupts(ext_ints : Minterrupts, guest_ext_ints : xlenbits, hgeie_val : xlenbits) -> Minterrupts =
  [Mk_Minterrupts(zeros()) with
    MEI  = ext_ints[MEI],
    // SEIP is read-only zero if the hart does not support supervisor mode.
    SEI  = if currentlyEnabled(Ext_S) then ext_ints[SEI] else 0b0,
    SGEI = if currentlyEnabled(Ext_H) then bool_to_bit((guest_ext_ints & hgeie_val) != zeros()) else 0b0,
    VSEI = if currentlyEnabled(Ext_H) then selected_vgein_in_hgeip() else 0b0,
  ]

// The CLINT doesn't deal with external interrupts, so the only source
// of external interrupts currently is the SIG.

function external_interrupts_pending(hgeie_val : xlenbits) -> Minterrupts =
  if plat_have_sig
  then legalize_external_interrupts(sig_external_interrupts_pending(), sig_guest_external_interrupts_pending(), hgeie_val)
  else Mk_Minterrupts(zeros())

function guest_external_interrupts_pending() -> xlenbits =
  if plat_have_sig
  then sig_guest_external_interrupts_pending()
  else zeros()

function machine_software_interrupt_pending() -> bits(1) =
  (if plat_have_clint then clint_machine_software_interrupt_pending() else 0b0)
  | (if plat_have_sig then sig_machine_software_interrupt_pending() else 0b0)

function supervisor_software_interrupt_pending() -> bits(1) =
  if plat_have_sig then sig_supervisor_software_interrupt_pending() else 0b0

// The only source of time currently is the CLINT.

function get_mtime() -> bits(64) =
  if plat_have_clint then clint_get_mtime() else zeros()

function get_hart_mtimecmp() -> bits(64) =
  if plat_have_clint then clint_get_hart_mtimecmp() else zeros()

function tick_clock() -> unit = {
  if   should_inc_mcycle(cur_privilege)
  then mcycle = mcycle + 1;

  clint_tick_clock()
}
