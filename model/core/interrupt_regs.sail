// =======================================================================================
// This Sail RISC-V architecture model, comprising all files and
// directories except where otherwise noted is subject the BSD
// two-clause license in the LICENSE file.
//
// SPDX-License-Identifier: BSD-2-Clause
// =======================================================================================

// Registers for S-level and VS-level timer interrupts introduced by
// the Sstc extension.  See `extensions/Sstc/sstc.sail`.
register stimecmp  : bits(64)
register vstimecmp : bits(64)

// State and access functions for hgeie, hgeip, hvip, mip, hip, sip, mie,
// hie, sie, medeleg, mideleg, hedeleg, hideleg, vsip and vsie.
// These are surprisingly complex, especially SEIP which also breaks the
// standard CSR read-modify-write system.

// Guest External Interrupt Registers

// Bits GEILEN:1 of hgeip and hgeie are implemented, all other bit positions
// are read-only zero.
let hgei_mask : xlenbits = zero_extend(ones(geilen) @ 0b0)

private function legalize_hgeie(v : xlenbits) -> xlenbits = v & hgei_mask

register hgeie : xlenbits = zeros()

// hgeip is read-only to software and has no state of its own. Its bits are
// driven by the interrupt controller, so like the other platform interrupts
// they are pulled in on read.
// Defined in sys/simple_interrupt_generator_regs.sail.
val guest_external_interrupts_pending : unit -> xlenbits

function read_hgeip() -> xlenbits = guest_external_interrupts_pending() & hgei_mask

function selected_vgein_in_hgeip() -> bits(1) = {
  let vgein = unsigned(hstatus[VGEIN]);
  if vgein > 0 & vgein <= geilen then {
    let hgeip = read_hgeip();
    [hgeip[vgein]]
  } else 0b0
}

mapping clause csr_name_map = 0x607 <-> "hgeie"
mapping clause csr_name_map = 0xE12 <-> "hgeip"

function clause is_CSR_accessible(0x607, _, _) = currentlyEnabled(Ext_H) // hgeie
function clause is_CSR_accessible(0xE12, _, _) = currentlyEnabled(Ext_H) // hgeip

function clause read_CSR(0x607) = hgeie
function clause read_CSR(0xE12) = read_hgeip()

function clause write_CSR(0x607, value) = { hgeie = legalize_hgeie(value); Ok(hgeie) }

register hvip : Minterrupts

private function supported_interrupts_mask(i : Minterrupts) -> Minterrupts =
  Mk_Minterrupts(
    [Mk_Minterrupts(ones()) with
      MEI   = bool_to_bit(plat_has_mei),
      MSI   = bool_to_bit(plat_has_msi),
      MTI   = bool_to_bit(plat_has_mti),
      SEI   = bool_to_bit(plat_has_sei),
      SSI   = bool_to_bit(plat_has_ssi),
      STI   = bool_to_bit(plat_has_sti),
      LCOFI = if currentlyEnabled(Ext_Sscofpmf) then 0b1 else 0b0,
    ].bits & i.bits
  )

private function legalize_mip(o : Minterrupts, v : xlenbits) -> Minterrupts = {
  // The only writable bits are the S-mode bits.
  let v = Mk_Minterrupts(v);
  supported_interrupts_mask([o with
    LCOFI = if currentlyEnabled(Ext_Sscofpmf) then v[LCOFI] else 0b0,
    SEI = if currentlyEnabled(Ext_S) then v[SEI] else 0b0,
    SSI = if currentlyEnabled(Ext_S) then v[SSI] else 0b0,
    STI = if currentlyEnabled(Ext_S) then (
      // STI is read only if Sstc is enabled and STCE is set (it is equal to stimecmp <= mtime).
      if currentlyEnabled(Ext_Sstc) & menvcfg[STCE] == 0b1 then o[STI] else v[STI]
    ) else 0b0,
    // SGEIP is purely a function of hgeip and hgeie, so it is not stored here.
    // external_interrupts_pending() supplies it when mip is read.
    SGEI = 0b0,
    // "VSEIP is read-only in hip, and is the logical-OR of these interrupt sources:
    // * bit VSEIP of hvip;
    // * the bit of hgeip selected by hstatus.VGEIN; and
    // * any other platform-specific external interrupt signal directed to VS-Level"
    // The hgeip term is OR-ed in by external_interrupts_pending() and there are
    // no platform-specific VS-level signals, so only hvip is stored.
    VSEI = if currentlyEnabled(Ext_H) then hvip[VSEI] else 0b0,
    // " VSTIP is read-only in hip, and is the logical-OR of
    // * hvip.VSTIP; and
    // * any other platform-specific timer interrupt signal directed to VS-Level"
    VSTI = if currentlyEnabled(Ext_H) then (
      if currentlyEnabled(Ext_Sstc) & read_henvcfg()[STCE] == 0b1
      then o[VSTI]    // update_mip() updates it, preserve
      else hvip[VSTI] // software-only, use hvip
    ) else 0b0,
    VSSI = if currentlyEnabled(Ext_H) then v[VSSI] else 0b0,
  ])
}

private function sgeie_writable(d : Minterrupts) -> bool =
  currentlyEnabled(Ext_H)
  & d[SGEI] == 0b1
  & (geilen > 0 | plat_sgeie_writable_when_geilen_zero)

private function legalize_mie(o : Minterrupts, d : Minterrupts, v : xlenbits) -> Minterrupts = {
  let v = Mk_Minterrupts(v);
  supported_interrupts_mask([o with
    LCOFI = if currentlyEnabled(Ext_Sscofpmf) then v[LCOFI] else 0b0,
    MEI  = v[MEI],
    MTI  = v[MTI],
    MSI  = v[MSI],
    SEI  = if currentlyEnabled(Ext_S) then v[SEI] else 0b0,
    STI  = if currentlyEnabled(Ext_S) then v[STI] else 0b0,
    SSI  = if currentlyEnabled(Ext_S) then v[SSI] else 0b0,
    SGEI = if sgeie_writable(d) then v[SGEI] else 0b0,
    VSEI = if currentlyEnabled(Ext_H) then v[VSEI] else 0b0,
    VSTI = if currentlyEnabled(Ext_H) then v[VSTI] else 0b0,
    VSSI = if currentlyEnabled(Ext_H) then v[VSSI] else 0b0,
  ])
}

private function legalize_mideleg(_o : Minterrupts, v : xlenbits) -> Minterrupts = {
  // Bits in `plat_mideleg_read_only_one_bits` are read-only one. Config
  // validation ensures that they are only set for supported lower-level (i.e.
  // not machine-level or reserved) interrupts.
  let v = Mk_Minterrupts((v & plat_mideleg_delegatable_bits) | plat_mideleg_read_only_one_bits);
  // Using `v` allows bits to be set for interrupts designated for
  // platform use. This is useful for bit-matching test frameworks
  // like ACT, but these bits do not affect the model as those
  // interrupts are not known. (Even if the corresponding bits are set
  // in `mip` and `mie` (see `sys/sys_control.sail:getPendingSet()`,
  // they will not be used (see
  // `sys/sys_control.sail:findPendingInterrupt()`).
  //
  // Note also that M-mode interrupts (MTI, MSI, MEI) can be delegated;
  // see https://github.com/riscv/riscv-isa-manual/issues/3162
  [v with
    LCOFI = if currentlyEnabled(Ext_Sscofpmf) then v[LCOFI] else 0b0,
    SEI   = if currentlyEnabled(Ext_S) then v[SEI] else 0b0,
    STI   = if currentlyEnabled(Ext_S) then v[STI] else 0b0,
    SSI   = if currentlyEnabled(Ext_S) then v[SSI] else 0b0,
    // VS-mode interrupts are always delegated when H-extension is present
    VSEI = if currentlyEnabled(Ext_H) then 0b1 else 0b0,
    VSTI = if currentlyEnabled(Ext_H) then 0b1 else 0b0,
    VSSI = if currentlyEnabled(Ext_H) then 0b1 else 0b0,
    // "if any guest external interrupts are implemented (GEILEN is nonzero),
    //  bit 12 of mideleg ... is also read-only one."
    SGEI = if not(currentlyEnabled(Ext_H)) then 0b0 else if geilen > 0 then 0b1 else v[SGEI],
  ]
}

bitfield Medeleg : bits(64) = {
  SAMO_GPage_Fault  : 23,
  Virtual_Instr     : 22,
  Load_GPage_Fault  : 21,
  Fetch_GPage_Fault : 20,
  Hardware_Error    : 19,
  Software_Check    : 18,
  Double_Trap       : 16,
  SAMO_Page_Fault   : 15,
  Load_Page_Fault   : 13,
  Fetch_Page_Fault  : 12,
  MEnvCall          : 11,
  VSEnvCall         : 10,
  SEnvCall          : 9,
  UEnvCall          : 8,
  SAMO_Access_Fault : 7,
  SAMO_Addr_Align   : 6,
  Load_Access_Fault : 5,
  Load_Addr_Align   : 4,
  Breakpoint        : 3,
  Illegal_Instr     : 2,
  Fetch_Access_Fault: 1,
  Fetch_Addr_Align  : 0
}

private function legalize_medeleg(_o : Medeleg, v : bits(64)) -> Medeleg = {
  // Using `v` allows bits for custom exceptions to be set. This is
  // useful for bit-matching test frameworks like ACT, but these bits
  // do not affect the model as those exceptions are not known (see
  // `sys/sys_control.sail:exception_delegatee()`).
  let v = Mk_Medeleg(v & plat_medeleg_delegatable_bits);
  [v with
    SAMO_GPage_Fault  = if currentlyEnabled(Ext_H) then v[SAMO_GPage_Fault]  else 0b0,
    Virtual_Instr     = if currentlyEnabled(Ext_H) then v[Virtual_Instr]     else 0b0,
    Load_GPage_Fault  = if currentlyEnabled(Ext_H) then v[Load_GPage_Fault]  else 0b0,
    Fetch_GPage_Fault = if currentlyEnabled(Ext_H) then v[Fetch_GPage_Fault] else 0b0,
    VSEnvCall         = if currentlyEnabled(Ext_H) then v[VSEnvCall]         else 0b0,
    // M-EnvCalls and DoubleTrap cannot be delegated.
    Double_Trap       = 0b0,
    MEnvCall          = 0b0,
    // medeleg[3] is hardwired to 0 when using `tcontrol`-based
    // reentrancy handling for breakpoints in Sdtrig.
    Breakpoint        = if currentlyEnabled(Ext_Sdtrig) & sdtrig_breakpoint_reentrancy == Use_tcontrol
                        then 0b0 else v[Breakpoint],
  ]
}

// Note that mip's MEIP and SEIP had special handling. MEIP is always
// read-only zero in mip, and SEIP is software-writable. But there are also
// external platform MEIP/SEIP inputs that are OR'd into mip when it is
// read, both for dispatching interrupts, and when writing rd with CSR
// instructions but NOT when it is used as a value for read-modify-write.
//
// For instance if the external platform is asserting SEIP and you do
// `csrsi mip, 0`, it does NOT change the software-writable value of SEIP to be 1.
//
// We could store MEIP here directly since it is never software-writable, but
// for consistency with SEIP we don't.


register mie     : Minterrupts // Enabled
register mip     : Minterrupts // Pending
register medeleg : Medeleg     // Exception delegation to S-mode
register mideleg : Minterrupts // Interrupt delegation to S-mode

mapping clause csr_name_map = 0x304  <-> "mie"
mapping clause csr_name_map = 0x344  <-> "mip"
mapping clause csr_name_map = 0x302  <-> "medeleg"
mapping clause csr_name_map = 0x312  <-> "medelegh"
mapping clause csr_name_map = 0x303  <-> "mideleg"

function clause is_CSR_accessible(0x304, _, _) = true // mie
function clause is_CSR_accessible(0x344, _, _) = true // mip
function clause is_CSR_accessible(0x302, _, _) = currentlyEnabled(Ext_S) // medeleg
function clause is_CSR_accessible(0x312, _, _) = delegh_csrs_are_defined & currentlyEnabled(Ext_S) & xlen == 32 // medelegh
function clause is_CSR_accessible(0x303, _, _) = currentlyEnabled(Ext_S) // mideleg

enum XipReadType = {
  IncludePlatformInterrupts,
  ExcludePlatformInterrupts,
}

function read_mip(read_type : XipReadType) -> Minterrupts =
  match read_type {
    IncludePlatformInterrupts => {
      // TODO: currently, `misa.{S,H}` checks are done within the
      // external interrupt controllers.  Those checks need to be
      // moved to within the hart.
      let platform_interrupts =
        supported_interrupts_mask([external_interrupts_pending(hgeie) with
          SSI = if currentlyEnabled(Ext_S) then supervisor_software_interrupt_pending() else 0b0,
        ]);
      Mk_Minterrupts(mip.bits | platform_interrupts.bits)
    },
    ExcludePlatformInterrupts => mip,
  }

// This should be called once at the start of instruction execution.
// It updates the bits in `mip` that are written by platform-specific
// interrupt controllers, except those for external interrupts.
function update_mip() -> unit = {
  let old_mip = mip.bits;

  // This updates `mip` for any timer interrupts that may now have
  // fired, and for any machine-level software interrupts arising from
  // the CLINT.  Currently, the only timer support is from the CLINT;
  // so without a CLINT, no non-virtual timer interrupts can fire.
  // This may need to change when we support other or multiple
  // interrupt controllers.

  let platform_has_timer = plat_have_clint;

  let cur_mtime = get_mtime();
  let hart_mtimecmp = get_hart_mtimecmp();

  // Build a new value for mip that will be input
  // to the mask for supported interrupts.
  var new_mip = mip;

  new_mip[MSI] = machine_software_interrupt_pending();

  if platform_has_timer then {
    new_mip[MTI] = bool_to_bit(hart_mtimecmp <=_u cur_mtime);

    if currentlyEnabled(Ext_Sstc) & menvcfg[STCE] == 0b1 then {
      new_mip[STI] = bool_to_bit(stimecmp <=_u cur_mtime);
    };
  };

  if currentlyEnabled(Ext_H) then {
    new_mip[VSEI] = hvip[VSEI];

    // VSTI is the OR of hvip.VSTI and the hardware timer comparator.
    // The comparator result changes when mtime ticks, htimedelta changes,
    // vstimecmp changes, OR the enable bits become 1.
    // Rather than tracking all these events individually, we rely on this function
    // being called for interrupt dispatch at every instruction to re-evaluate and update mip[VSTI].
    // This is sufficient per the spec's "eventually" requirement.
    //
    // NOTE: If the result of this comparison changes, it is guaranteed to be reflected in VSTIP eventually,
    // but not necessarily immediately. The interrupt remains posted until vstimecmp becomes greater
    // than (time + htimedelta), typically as a result of writing vstimecmp. The interrupt will be
    // taken based on the standard interrupt enable and delegation rules while V=1.
    new_mip[VSTI] = hvip[VSTI]
                    | (if currentlyEnabled(Ext_Sstc) & read_henvcfg()[STCE] == 0b1 & platform_has_timer
                       then bool_to_bit(vstimecmp <=_u (cur_mtime + htimedelta))
                       else 0b0);
  };

  // Apply the mask.
  mip = supported_interrupts_mask(new_mip);

  if old_mip != mip.bits then {
    csr_write_callback(csr_name_map("mip"), read_mip(IncludePlatformInterrupts).bits);
  }
}

function write_mip(value : xlenbits) -> unit = {
  mip = legalize_mip(mip, value);
}

// When `misa` is written, these functions legalize the corresponding CSR values.

function update_mip_for_misa() = {
  mip = legalize_mip(mip, mip.bits);
  csr_write_callback(csr_name_map("mip"), mip.bits);
}

function update_mie_for_misa() = {
  mie = legalize_mie(mie, mideleg, mie.bits);
  csr_write_callback(csr_name_map("mie"), mie.bits);
}

function update_mideleg_for_misa() = {
  mideleg = legalize_mideleg(mideleg, mideleg.bits);
  let csr_reg = csr_name_map("mideleg");
  if is_CSR_accessible(csr_reg, Machine, CSRWrite) then {
    csr_write_callback(csr_reg, mideleg.bits);
  }
}

function update_medeleg_for_misa() = {
  medeleg = legalize_medeleg(medeleg, medeleg.bits);
  let csr_reg = csr_name_map("medeleg");
  if is_CSR_accessible(csr_reg, Machine, CSRWrite) then {
    long_csr_write_callback(csr_reg, csr_name_map("medelegh"), medeleg.bits);
  }
}

function clause read_CSR(0x304) = mie.bits
function clause read_CSR(0x344) = read_mip(ExcludePlatformInterrupts).bits
function clause read_CSR(0x302) = medeleg.bits[xlen - 1 .. 0]
function clause read_CSR(0x312 if xlen == 32) = medeleg.bits[63 .. 32]
function clause read_CSR(0x303) = mideleg.bits

function clause write_CSR(0x304, value) = { mie = legalize_mie(mie, mideleg, value); Ok(mie.bits) }
function clause write_CSR(0x344, value) = { write_mip(value); Ok(read_mip(IncludePlatformInterrupts).bits) }
function clause write_CSR((0x302, value) if xlen == 64) = { medeleg = legalize_medeleg(medeleg, value); Ok(medeleg.bits) }
function clause write_CSR((0x302, value) if xlen == 32) = { medeleg = legalize_medeleg(medeleg, medeleg.bits[63 .. 32] @ value); Ok(medeleg.bits[31 .. 0]) }
function clause write_CSR((0x312, value) if xlen == 32) = { medeleg = legalize_medeleg(medeleg, value @ medeleg.bits[31 .. 0]); Ok(medeleg.bits[63 .. 32]) }
function clause write_CSR(0x303, value) = {
  mideleg = legalize_mideleg(mideleg, value);
  // SGEIE in mie is read-only zero while mideleg.SGEI is zero.
  if not(sgeie_writable(mideleg)) & mie[SGEI] == 0b1 then {
    mie[SGEI] = 0b0;
    csr_write_callback(csr_name_map("mie"), mie.bits);
  };
  Ok(mideleg.bits)
}

// mideleg is not reset, but its configured read-only-one bits must
// read as one at startup.
function reset_mideleg() -> unit = {
  if hartSupports(Ext_S) then {
    mideleg = legalize_mideleg(mideleg, mideleg.bits);
    csr_write_callback(csr_name_map("mideleg"), mideleg.bits);
  }
}

private function legalize_hvip(h : Minterrupts, v : xlenbits) -> Minterrupts = {
  let v = Mk_Minterrupts(v);
  [h with
    VSEI = v[VSEI],
    VSTI = v[VSTI],
    VSSI = v[VSSI],
  ]
}

private function legalize_hie(m : Minterrupts, d : Minterrupts, v : xlenbits) -> Minterrupts = {
  let v = Mk_Minterrupts(v);
  supported_interrupts_mask([m with
    SGEI = if sgeie_writable(d) then v[SGEI] else 0b0,
    VSEI = v[VSEI],
    VSTI = v[VSTI],
    VSSI = v[VSSI],
  ])
}

// NOTE: Only VSSI is writable in hip (SGEI, VSEI, VSTI are read-only)
private function legalize_hip(m : Minterrupts, v : xlenbits) -> Minterrupts = {
  let v = Mk_Minterrupts(v);
  supported_interrupts_mask([m with VSSI = v[VSSI]])
}

// NOTE: hvip.VSSI is an alias of mip.VSSI, so always read the
// actual value from mip. The remaining bits come from hvip.
private function lower_mip_to_hvip(m : Minterrupts, h : Minterrupts) -> Minterrupts = {
  [h with VSSI = m[VSSI]]
}

private function lower_mie_to_hie(m : Minterrupts) -> Minterrupts = {
  [Mk_Minterrupts(zeros()) with
    SGEI = m[SGEI],
    VSEI = m[VSEI],
    VSTI = m[VSTI],
    VSSI = m[VSSI],
  ]
}

private function lower_mip_to_hip(m : Minterrupts) -> Minterrupts = {
  [Mk_Minterrupts(zeros()) with
    SGEI = m[SGEI],
    VSEI = m[VSEI],
    VSTI = m[VSTI],
    VSSI = m[VSSI],
  ]
}

mapping clause csr_name_map = 0x645 <-> "hvip"
mapping clause csr_name_map = 0x604 <-> "hie"
mapping clause csr_name_map = 0x644 <-> "hip"

function clause is_CSR_accessible(0x645, _, _) = currentlyEnabled(Ext_H) // hvip
function clause is_CSR_accessible(0x604, _, _) = currentlyEnabled(Ext_H) // hie
function clause is_CSR_accessible(0x644, _, _) = currentlyEnabled(Ext_H) // hip

function clause read_CSR(0x645) = lower_mip_to_hvip(mip, hvip).bits
function clause read_CSR(0x604) = lower_mie_to_hie(mie).bits
function clause read_CSR(0x644) = lower_mip_to_hip(read_mip(IncludePlatformInterrupts)).bits

function clause write_CSR(0x645, value) = {
  hvip = legalize_hvip(hvip, value);
  // NOTE: `hvip.VSSI` is an alias of `mip.VSSI`, so always write the
  // actual value to `mip`.
  var new_mip = mip;
  new_mip[VSSI] = hvip[VSSI];
  mip = supported_interrupts_mask(new_mip);
  // Restore the alias.
  hvip[VSSI] = mip[VSSI];

  Ok(hvip.bits)
}
function clause write_CSR(0x604, value) = { mie = legalize_hie(mie, mideleg, value); Ok(lower_mie_to_hie(mie).bits) }
function clause write_CSR(0x644, value) = { mip = legalize_hip(mip, value); Ok(lower_mip_to_hip(read_mip(IncludePlatformInterrupts)).bits) }

// hedeleg is writable only for the synchronous exceptions that may be
// delegated to VS-mode. Codes 0-8, 12, 13, 15, 18 (only from priv 1.13 or
// with Zicfilp/Zicfiss), 19 (only from priv 1.13), everything else is
// read-only zero. 0 may be read-only-zero when IALIGN != 32.
function hedeleg_writable_mask() -> bits(64) =
  [Mk_Medeleg(0x00000000000CB1FF) with
    Fetch_Addr_Align = if plat_hedeleg_zero_writable then 0b1 else 0b0,
    Software_Check = if priv_isa_version >= Privileged_ISA_1_13 | hartSupports(Ext_Zicfiss) | hartSupports(Ext_Zicfilp) then 0b1 else 0b0,
    Hardware_Error = if priv_isa_version >= Privileged_ISA_1_13 then 0b1 else 0b0
  ].bits

private function legalize_hedeleg(_m : Medeleg, v : bits(64)) -> Medeleg =
  Mk_Medeleg(v & hedeleg_writable_mask())

private function legalize_hideleg(m : Minterrupts, v : xlenbits) -> Minterrupts = {
  let v = Mk_Minterrupts(v);
  [m with
    VSEI  = v[VSEI],
    VSTI  = v[VSTI],
    VSSI  = v[VSSI],
    LCOFI = if currentlyEnabled(Ext_Shlcofideleg) & mideleg[LCOFI] == 0b1 then v[LCOFI] else 0b0,
  ]
}

register hedeleg : Medeleg
register hideleg : Minterrupts

mapping clause csr_name_map = 0x602  <-> "hedeleg"
mapping clause csr_name_map = 0x603  <-> "hideleg"
mapping clause csr_name_map = 0x612  <-> "hedelegh"

function clause is_CSR_accessible(0x602, _, _) = currentlyEnabled(Ext_H) // hedeleg
function clause is_CSR_accessible(0x612, _, _) = delegh_csrs_are_defined & currentlyEnabled(Ext_H) & xlen == 32 // hedelegh
function clause is_CSR_accessible(0x603, _, _) = currentlyEnabled(Ext_H) // hideleg

function clause read_CSR(0x602) = hedeleg.bits[xlen - 1 .. 0]
function clause read_CSR(0x612 if xlen == 32) = hedeleg.bits[63 .. 32]
function clause read_CSR(0x603) = hideleg.bits[xlen - 1 .. 0] & mideleg.bits

function clause write_CSR((0x602, value) if xlen == 64) = { hedeleg = legalize_hedeleg(hedeleg, value); Ok(hedeleg.bits) }
function clause write_CSR((0x602, value) if xlen == 32) = { hedeleg = legalize_hedeleg(hedeleg, hedeleg.bits[63 .. 32] @ value); Ok(hedeleg.bits[31 .. 0]) }
function clause write_CSR((0x612, value) if xlen == 32) = { hedeleg = legalize_hedeleg(hedeleg, value @ hedeleg.bits[31 .. 0]); Ok(hedeleg.bits[63 .. 32]) }
function clause write_CSR(0x603, value) = { hideleg = legalize_hideleg(hideleg, value); Ok(hideleg.bits) }

bitfield Sinterrupts : xlenbits = {
  LCOFI : 13, // local-counter-overflow interrupts

  MEI   : 11, // external interrupts
  SEI   : 9,

  MTI   : 7,  // timers interrupts
  STI   : 5,

  MSI   : 3,  // software interrupts
  SSI   : 1,
}

// sip
// Provides the sip read view of mip (m) as delegated by mideleg (d).
private function lower_mip(m : Minterrupts, d : Minterrupts) -> Sinterrupts = {
  let s : Sinterrupts = Mk_Sinterrupts(zeros());

  [s with
    LCOFI = m[LCOFI] & d[LCOFI],
    MEI = m[MEI] & d[MEI],
    SEI = m[SEI] & d[SEI],
    MTI = m[MTI] & d[MTI],
    STI = m[STI] & d[STI],
    MSI = m[MSI] & d[MSI],
    SSI = m[SSI] & d[SSI],
  ]
}

// Provides the sie read view of mie (m) as delegated by mideleg (d).
private function lower_mie(m : Minterrupts, d : Minterrupts) -> Sinterrupts = {
  let s : Sinterrupts = Mk_Sinterrupts(zeros());

  [s with
    LCOFI = m[LCOFI] & d[LCOFI],
    MEI = m[MEI] & d[MEI],
    SEI = m[SEI] & d[SEI],
    MTI = m[MTI] & d[MTI],
    STI = m[STI] & d[STI],
    MSI = m[MSI] & d[MSI],
    SSI = m[SSI] & d[SSI],
  ]
}

// Returns vsip view of mip (m) as delegated by hideleg (d)
// Standard S-mode bits in vsip are aliases of corresponding VS-mode bits in
// hip if delegated by hideleg
private function lower_mip_to_vsip(m : Minterrupts, d : Minterrupts) -> Sinterrupts = {
  [Mk_Sinterrupts(zeros()) with
    SEI   = m[VSEI] & d[VSEI],
    STI   = m[VSTI] & d[VSTI],
    SSI   = m[VSSI] & d[VSSI],
    LCOFI = lower_mip(m, mideleg)[LCOFI] & d[LCOFI],
  ]
}

// Returns vsie view of mie (m) as delegated by hideleg (d)
private function lower_mie_to_vsie(m : Minterrupts, d : Minterrupts) -> Minterrupts = {
  let vs = Mk_Minterrupts(zeros());
  // Standard S-mode bits in vsie are aliases of corresponding VS-mode bits in
  // hie if delegated by hideleg
  [vs with
    SEI   = m[VSEI] & d[VSEI],
    STI   = m[VSTI] & d[VSTI],
    SSI   = m[VSSI] & d[VSSI],
    LCOFI = lower_mie(m, mideleg)[LCOFI] & d[LCOFI],
  ]
}

// Returns the new value of mip from the previous mip (o) and the written sip (s) as delegated by mideleg (d).
private function lift_sip(o : Minterrupts, d : Minterrupts, s : Sinterrupts) -> Minterrupts = {
  [o with
    SSI   = if d[SSI] == 0b1 then s[SSI] else o[SSI],
    LCOFI = if d[LCOFI] == 0b1 then s[LCOFI] else o[LCOFI],
  ]
}

private function legalize_sip(m : Minterrupts, d : Minterrupts, v : xlenbits) -> Minterrupts = {
  supported_interrupts_mask(lift_sip(m, d, Mk_Sinterrupts(v)))
}

// Virtual Supervisor
// Returns new mip from previous mip (m) and the written vsip (v) as delegated by hideleg (d)
private function legalize_vsip(m : Minterrupts, d : Minterrupts, v : xlenbits) -> Minterrupts = {
  let v = Mk_Minterrupts(v);
  supported_interrupts_mask([m with
    VSSI  = if d[VSSI] == 0b1 then v[SSI] else m[VSSI],
    LCOFI = if d[LCOFI] == 0b1 then lift_sip(m, mideleg, Mk_Sinterrupts(v.bits))[LCOFI] else m[LCOFI],
  ])
}

function read_sip(read_type : XipReadType) -> Sinterrupts = {
  if inVirtualPrivilege()
  then lower_mip_to_vsip(read_mip(read_type), hideleg)
  else lower_mip(read_mip(read_type), mideleg)
}

function write_sip(value : xlenbits) -> unit = {
  mip = if inVirtualPrivilege()
        then legalize_vsip(mip, hideleg, value)
        else legalize_sip(mip, mideleg, value);
}

mapping clause csr_name_map = 0x144  <-> "sip"
function clause is_CSR_accessible(0x144, _, _) = currentlyEnabled(Ext_S) // sip
function clause read_CSR(0x144) = read_sip(ExcludePlatformInterrupts).bits
function clause write_CSR(0x144, value) = { write_sip(value); Ok(read_sip(IncludePlatformInterrupts).bits) }

// sie
// Returns the new value of mie from the previous mie (o) and the written sie (s) as delegated by mideleg (d).
private function lift_sie(o : Minterrupts, d : Minterrupts, s : Sinterrupts) -> Minterrupts = {
  [o with
    MEI   = if d[MEI] == 0b1 then s[MEI] else o[MEI],
    SEI   = if d[SEI] == 0b1 then s[SEI] else o[SEI],
    MTI   = if d[MTI] == 0b1 then s[MTI] else o[MTI],
    STI   = if d[STI] == 0b1 then s[STI] else o[STI],
    MSI   = if d[MSI] == 0b1 then s[MSI] else o[MSI],
    SSI   = if d[SSI] == 0b1 then s[SSI] else o[SSI],
    LCOFI = if d[LCOFI] == 0b1 then s[LCOFI] else o[LCOFI],
  ]
}

private function legalize_sie(m : Minterrupts, d : Minterrupts, v : xlenbits) -> Minterrupts = {
  supported_interrupts_mask(lift_sie(m, d, Mk_Sinterrupts(v)))
}

// Returns new mie from previous mie (m) and the written vsie (v) as delegated by hideleg (d)
private function legalize_vsie(m : Minterrupts, d : Minterrupts, v : xlenbits) -> Minterrupts = {
  let v = Mk_Minterrupts(v);
  supported_interrupts_mask([m with
    VSEI  = if d[VSEI] == 0b1 then v[SEI] else m[VSEI],
    VSTI  = if d[VSTI] == 0b1 then v[STI] else m[VSTI],
    VSSI  = if d[VSSI] == 0b1 then v[SSI] else m[VSSI],
    LCOFI = if d[LCOFI] == 0b1 then lift_sie(m, mideleg, Mk_Sinterrupts(v.bits))[LCOFI] else m[LCOFI],
  ])
}

mapping clause csr_name_map = 0x104  <-> "sie"
function clause is_CSR_accessible(0x104, _, _) = currentlyEnabled(Ext_S) // sie
function clause read_CSR(0x104) =
  if inVirtualPrivilege()
  then lower_mie_to_vsie(mie, hideleg).bits
  else lower_mie(mie, mideleg).bits
function clause write_CSR(0x104, value) =
  if inVirtualPrivilege()
  then { mie = legalize_vsie(mie, hideleg, value); Ok(lower_mie_to_vsie(mie, hideleg).bits) }
  else { mie = legalize_sie(mie, mideleg, value); Ok(lower_mie(mie, mideleg).bits) }

// Reserved for AIA (Smaia/Ssaia). In the base H extension vsie/vsip are pure
// views of mie/mip (see the accessors below), so these hold no state yet.
register vsie : xlenbits
register vsip : xlenbits

mapping clause csr_name_map = 0x204  <-> "vsie"
mapping clause csr_name_map = 0x244  <-> "vsip"

function clause is_CSR_accessible(0x204, _, _) = currentlyEnabled(Ext_H) // vsie
function clause is_CSR_accessible(0x244, _, _) = currentlyEnabled(Ext_H) // vsip

function clause read_CSR(0x204) = lower_mie_to_vsie(mie, hideleg).bits
function clause read_CSR(0x244) = lower_mip_to_vsip(read_mip(IncludePlatformInterrupts), hideleg).bits

function clause write_CSR(0x204, value) = { mie = legalize_vsie(mie, hideleg, value); Ok(lower_mie_to_vsie(mie, hideleg).bits) }
function clause write_CSR(0x244, value) = { mip = legalize_vsip(mip, hideleg, value); Ok(lower_mip_to_vsip(read_mip(IncludePlatformInterrupts), hideleg).bits) }
