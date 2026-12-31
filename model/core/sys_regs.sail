// =======================================================================================
// This Sail RISC-V architecture model, comprising all files and
// directories except where otherwise noted is subject the BSD
// two-clause license in the LICENSE file.
//
// SPDX-License-Identifier: BSD-2-Clause
// =======================================================================================

// Machine-mode, hypervisor-mode and supervisor-mode state definitions.

// privilege level

register cur_privilege : Privilege

// current instruction bits, used for illegal instruction exceptions

register cur_inst : xlenbits

// State projections
//
// Some machine state is processed via projections from machine-mode views to
// views from lower privilege levels.  So, for e.g. when mstatus is read from
// lower privilege levels, we use 'lowering_' projections:
//
// mstatus  ->  sstatus
//
// Similarly, when machine state is written from lower privileges, that state is
// lifted into the appropriate value for the machine-mode state.
//
// sstatus  ->  mstatus
//
// In addition, several fields in machine state registers are WARL or WLRL,
// requiring that values written to the registers be legalized.  For each such
// register, there will be an associated 'legalize_' function.  These functions
// will need to be supplied externally, and will depend on the legal values
// supported by a platform/implementation (or misa).  The legalize_ functions
// generate a legal value from the current value and the written value.  In more
// complex cases, they will also implicitly read the current values of misa,
// mstatus, etc.
//
// Each register definition below is followed by custom projections
// and choice of legalizations if needed.  For now, we typically
// implement the simplest legalize_ alternatives.


// M-mode registers

bitfield Misa : xlenbits = {
  MXL  : xlen - 1 .. xlen - 2,

  Z    : 25,
  Y    : 24,
  X    : 23,
  W    : 22,
  V    : 21,
  U    : 20,
  T    : 19,
  S    : 18,
  R    : 17,
  Q    : 16,
  P    : 15,
  O    : 14,
  N    : 13,
  M    : 12,
  L    : 11,
  K    : 10,
  J    : 9,
  I    : 8,
  H    : 7,
  G    : 6,
  F    : 5,
  E    : 4,
  D    : 3,
  C    : 2,
  B    : 1,
  A    : 0
}
register misa : Misa =
  [ Mk_Misa(zeros()) with
    // MXL is a read-only field that specifies the native XLEN.
    MXL = architecture_bits(if xlen == 32 then RV32 else RV64),
  ]

// Whether FIOM bit of menvcfg/senvcfg is enabled. It must be enabled if
// supervisor mode is implemented and non-bare addressing modes are supported.
let sys_enable_writable_fiom : bool = config base.writable_fiom

// Which G-stage translation modes hgatp supports. HBare is always supported.
// Shgatpa requires an SvNNx4 mode for every SvNN mode supported in satp,
// which validate_config() checks.
let sys_hgatp_sv32x4_supported : bool = config extensions.H.hgatp_modes.Sv32x4
let sys_hgatp_sv39x4_supported : bool = config extensions.H.hgatp_modes.Sv39x4
let sys_hgatp_sv48x4_supported : bool = config extensions.H.hgatp_modes.Sv48x4
let sys_hgatp_sv57x4_supported : bool = config extensions.H.hgatp_modes.Sv57x4

// Which VS-stage translation modes vsatp supports. Bare is always supported.
// Shvsatpa requires vsatp to support every mode supported in satp, which
// validate_config() checks.
let sys_vsatp_sv32_supported : bool = config extensions.H.vsatp_modes.Sv32
let sys_vsatp_sv39_supported : bool = config extensions.H.vsatp_modes.Sv39
let sys_vsatp_sv48_supported : bool = config extensions.H.vsatp_modes.Sv48
let sys_vsatp_sv57_supported : bool = config extensions.H.vsatp_modes.Sv57

// Whether each exception writes the transformed instruction to mtinst/htinst.
let sys_misaligned_load_writes_tinst : bool = config extensions.H.transformed_instruction.load_address_misaligned
let sys_load_access_fault_writes_tinst : bool = config extensions.H.transformed_instruction.load_access_fault
let sys_load_page_fault_writes_tinst : bool = config extensions.H.transformed_instruction.load_page_fault
let sys_load_guest_page_fault_writes_tinst : bool = config extensions.H.transformed_instruction.load_guest_page_fault
let sys_misaligned_samo_writes_tinst : bool = config extensions.H.transformed_instruction.samo_address_misaligned
let sys_samo_access_fault_writes_tinst : bool = config extensions.H.transformed_instruction.samo_access_fault
let sys_samo_page_fault_writes_tinst : bool = config extensions.H.transformed_instruction.samo_page_fault
let sys_samo_guest_page_fault_writes_tinst : bool = config extensions.H.transformed_instruction.samo_guest_page_fault

// Whether a guest-page fault writes the faulting guest physical address to
// htval/mtval2, or writes zero instead. Shtvala requires the address to be
// written, which validate_config() checks.
let sys_guest_page_fault_writes_htval : bool = config extensions.H.guest_page_fault_writes_htval

// Whether an implicit access to a VS-stage PTE sets the D bit of a writable G-stage PTE
let sys_implicit_vs_pte_access_sets_gstage_d : bool = config extensions.H.implicit_vs_pte_access_sets_gstage_d

// Which HPM counters are supported (as a bit mask). Bits [2 .. 0] are ignored.
let sys_writable_hpm_counters : bits(32) = config base.writable_hpm_counters

// Supervisor timecmp
function clause currentlyEnabled(Ext_Sstc) = hartSupports(Ext_Sstc) & currentlyEnabled(Ext_S)

// This function allows an extension to veto a write to Misa
// if it would violate an alignment restriction on
// unsetting C. If it returns true the write will have no effect.
val ext_veto_disable_C : unit -> bool

private function legalize_misa(m : Misa, v : xlenbits) -> Misa = {
  let v = Mk_Misa(v);

  // Determine new values for each field taking dependencies into account
  let A = if hartSupports(Ext_A) then { if config extensions.A.mutable_misa then v[A] else m[A] } else 0b0;
  let B = if hartSupports(Ext_B) then { if config extensions.B.mutable_misa then v[B] else m[B] } else 0b0;
  let C = if hartSupports(Ext_C) then { if config extensions.C.mutable_misa then v[C] else m[C] } else 0b0;
  let M = if hartSupports(Ext_M) then { if config extensions.M.mutable_misa then v[M] else m[M] } else 0b0;
  let F = if hartSupports(Ext_F) then { if config extensions.F.mutable_misa then v[F] else m[F] } else 0b0;
  let D = if hartSupports(Ext_D) & F == 0b1 then { if config extensions.D.mutable_misa then v[D] else m[D] } else 0b0;
  // let Q = if hartSupports(Ext_Q) & F == 0b1 & D == 0b1 then { if config extensions.Q.mutable_misa then v[Q] else m[Q] } else 0b0;
  let V = if hartSupports(Ext_V) & F == 0b1 & D == 0b1 then { if config extensions.V.mutable_misa then v[V] else m[V] } else 0b0;
  let U = if hartSupports(Ext_U) then { if config extensions.U.mutable_misa then v[U] else m[U] } else 0b0;
  let S = if hartSupports(Ext_S) & U == 0b1 then { if config extensions.S.mutable_misa then v[S] else m[S] } else 0b0;
  let H = if hartSupports(Ext_H) & S == 0b1 & U == 0b1 then { if config extensions.H.mutable_misa then v[H] else m[H] } else 0b0;
  // Suppress updates to MISA if by disabling C next PC would become misaligned or an extension vetoes
  if   (C == 0b0 & m[C] == 0b1 & (nextPC[1] == 0b1 | ext_veto_disable_C()))
  then m
  else [m with
    A, B, C, D, F, H, M, S, U, V,
    // Writable I is not currently supported.
    I = bool_to_bit(not(base_E_enabled)),
    E = bool_to_bit(base_E_enabled),
  ]
}

// When `misa` is written, update these other CSRs as well.  This is
// for efficiency; the alternative is to legalize these CSRs against
// the latest `misa` whenever they are read, which is particularly
// inefficient since `mstatus` and the interrupt registers are
// read very often.
val update_mstatus_for_misa : unit -> unit
val update_menvcfg_for_misa : unit -> unit
val update_mseccfg_for_misa : unit -> unit
val update_mideleg_for_misa : unit -> unit
val update_medeleg_for_misa : unit -> unit
val update_mie_for_misa     : unit -> unit
val update_mip_for_misa     : unit -> unit

function update_csrs_for_misa() -> unit = {
  // Though CSR Field Modulation provides flexibility, these updates
  // are in the order of dependencies (e.g. `mip` depends on `menvcfg`).
  update_mstatus_for_misa();
  update_menvcfg_for_misa();
  update_mseccfg_for_misa();
  update_mideleg_for_misa();
  update_medeleg_for_misa();
  update_mie_for_misa();
  update_mip_for_misa();
}

mapping clause csr_name_map = 0x301  <-> "misa"
function clause is_CSR_accessible(0x301, _, _) = true // misa
function clause read_CSR(0x301) = if plat_implements_misa then misa.bits else zeros()
function clause write_CSR(0x301, value) = {
  misa = legalize_misa(misa, value);
  update_csrs_for_misa();
  Ok(misa.bits)
}

function clause currentlyEnabled(Ext_U) = hartSupports(Ext_U) & misa[U] == 0b1 & currentlyEnabled(Ext_Zicsr)
function clause currentlyEnabled(Ext_S) = hartSupports(Ext_S) & misa[S] == 0b1 & currentlyEnabled(Ext_Zicsr)
function clause currentlyEnabled(Ext_H) =
  hartSupports(Ext_H) & misa[H] == 0b1 & misa[I] == 0b1 &
  currentlyEnabled(Ext_S) &
  (currentlyEnabled(Ext_Sv32) | currentlyEnabled(Ext_Sv39))
// This will need adjusting for dynamic XLEN.
function clause currentlyEnabled(Ext_Ssu64xl) = hartSupports(Ext_Ssu64xl) & currentlyEnabled(Ext_S)

function clause currentlyEnabled(Ext_Svbare) = hartSupports(Ext_Svbare) & currentlyEnabled(Ext_S)
function clause currentlyEnabled(Ext_Sv32) = hartSupports(Ext_Sv32) &  currentlyEnabled(Ext_S)
function clause currentlyEnabled(Ext_Sv39) = hartSupports(Ext_Sv39) &  currentlyEnabled(Ext_S)
function clause currentlyEnabled(Ext_Sv48) = hartSupports(Ext_Sv48) &  currentlyEnabled(Ext_S)
function clause currentlyEnabled(Ext_Sv57) = hartSupports(Ext_Sv57) &  currentlyEnabled(Ext_S)

function virtual_memory_supported() -> bool = {
  currentlyEnabled(Ext_Sv32) | currentlyEnabled(Ext_Sv39) | currentlyEnabled(Ext_Sv48) | currentlyEnabled(Ext_Sv57)
}

function inVirtualPrivilege() -> bool = privLevel_is_virtual(cur_privilege)

// This measure needs to be > currentlyEnabled_measure(Ext_Sv{32,39,48,57}),
// currently all equal to 2, see currentlyEnabled_measure in extensions.sail
termination_measure virtual_memory_supported(_) = 3

//
// Note: the only valid combinations of supported modes are M, M+U, M+S+U.
function lowest_supported_privLevel() -> Privilege =
  if currentlyEnabled(Ext_U) then User else Machine

function have_nominal_privLevel(priv : nom_priv_bits) -> bool =
  match priv {
    0b00 => currentlyEnabled(Ext_U),
    0b01 => currentlyEnabled(Ext_S),
    0b10 => false,
    0b11 => true,
  }

// WARL for mstatus.MPP (and later mnstatus.MNPP): keep a legal write, else either
// map to the least-privileged implemented mode or retain the previous legal value.
function legalize_nominal_privLevel(requested : nom_priv_bits, previous : nom_priv_bits) -> nom_priv_bits =
  if have_nominal_privLevel(requested) then requested
  else match illegal_privilege_reserved_behavior {
    IllegalPriv_Lowest => privLevel_to_bits(lowest_supported_privLevel()),
    IllegalPriv_Ignore =>
      if have_nominal_privLevel(previous) then previous
      else privLevel_to_bits(lowest_supported_privLevel()),
  }

bitfield Mstatus : bits(64) = {
  SD   : xlen - 1,

  MDT  : 42,
  MPELP: 41,

  MPV  : 39,
  GVA  : 38,

  MBE  : 37,
  SBE  : 36,

  SXL  : 35 .. 34,
  UXL  : 33 .. 32,

  SDT  : 24,
  SPELP: 23,
  TSR  : 22,
  TW   : 21,
  TVM  : 20,
  MXR  : 19,
  SUM  : 18,
  MPRV : 17,

  XS   : 16 .. 15,
  FS   : 14 .. 13,

  MPP  : 12 .. 11,
  VS   : 10 .. 9,
  SPP  : 8,

  MPIE : 7,
  SPIE : 5,

  MIE  : 3,
  SIE  : 1,
}

private function legalize_mstatus(o : Mstatus, v : bits(64)) -> Mstatus = {
  // Populate all defined fields using the bits of v, stripping anything
  // that does not have a matching bitfield entry. The SD bits are handled
  // explicitly later depending on xlen.
  let v = Mk_Mstatus(v);

  let o = [o with
    MDT   = if currentlyEnabled(Ext_Smdbltrp) then v[MDT] else 0b0,
    MPELP = if hartSupports(Ext_Zicfilp) then v[MPELP] else 0b0,
    MPV   = if currentlyEnabled(Ext_H) then v[MPV] else 0b0,
    GVA   = if currentlyEnabled(Ext_H) then v[GVA] else 0b0,
    // We don't currently support changing MBE and SBE.
    // MBE = v[MBE],
    // SBE = v[SBE],
    // We don't support dynamic changes to SXL and UXL.
    // SXL = if xlen == 64 then v[SXL] else o[SXL],
    // UXL = if xlen == 64 then v[UXL] else o[UXL],
    // If Ssdbltrp is disabled via menvcfg[DTE] then status[SDT] is read-only zero.
    SDT = if currentlyEnabled(Ext_Ssdbltrp) then v[SDT] else 0b0,
    SPELP = if hartSupports(Ext_Zicfilp) & currentlyEnabled(Ext_S) then v[SPELP] else 0b0,
    TSR = if currentlyEnabled(Ext_S) then v[TSR] else 0b0,
    TW = if currentlyEnabled(Ext_U) then v[TW] else 0b0,
    TVM = if virtual_memory_supported() then v[TVM] else 0b0,
    MXR = if virtual_memory_supported() then v[MXR] else 0b0,
    SUM = if virtual_memory_supported() then v[SUM] else 0b0,
    MPRV = if currentlyEnabled(Ext_U) then v[MPRV] else 0b0,

    // We don't have any extension context yet.
    XS = extStatus_map(Off),

    // TODO: handle dynamically changing misa.{S,F,V}.  When doing
    // this, consider factoring out the common bits of
    // `legalize_mstatus()` and `update_mstatus_for_misa()`.
    //
    // Validate FS and VS against their allowed set.
    FS = legalize_extStatus(plat_mstatus_legal_fs, v[FS]),
    VS = legalize_extStatus(plat_mstatus_legal_vs, v[VS]),

    MPP = legalize_nominal_privLevel(v[MPP], o[MPP]),
    SPP = if currentlyEnabled(Ext_S) then v[SPP] else 0b0,
    MPIE = v[MPIE],
    SPIE = if currentlyEnabled(Ext_S) then v[SPIE] else 0b0,
    // "When the MDT bit is set to 1 by an explicit CSR write, the MIE (Machine Interrupt Enable) bit is cleared to 0."
    MIE = if not(currentlyEnabled(Ext_Smdbltrp) & v[MDT] == 0b1) then v[MIE] else 0b0,
    // "When the SDT bit is set to 1 by an explicit CSR write, the SIE (Supervisor Interrupt Enable) bit is cleared to 0."
    SIE = if not(currentlyEnabled(Ext_Ssdbltrp) & v[SDT] == 0b1) & currentlyEnabled(Ext_S) then v[SIE] else 0b0,
  ];

  // TODO: When dynamic SXL/UXL changes are supported,
  // make sure PMM bits in menvcfg and senvcfg are
  // cleared (0b00) when switching from 64-bit to 32-bit.
  // menvcfg[PMM] = if .. 0b00 else menvcfg[PMM]
  // senvcfg[PMM] = if .. 0b00 else senvcfg[PMM]

  // Set dirty bit to OR of other status bits.
  let dirty = extStatus_map(o[FS]) == Dirty |
              extStatus_map(o[XS]) == Dirty |
              extStatus_map(o[VS]) == Dirty;

  [o with SD = bool_to_bit(dirty)]
}

register mstatus : Mstatus = {
  // Initialise SXL and UXL.
  let mxl = architecture_bits(if xlen == 32 then RV32 else RV64);
  [ Mk_Mstatus(zeros()) with
    // These fields do not exist on RV32 and are read-only zero
    // if the corresponding mode is not supported.
    SXL = if xlen != 32 & hartSupports(Ext_S) then mxl else zeros(),
    UXL = if xlen != 32 & hartSupports(Ext_U) then mxl else zeros(),
  ]
}

mapping clause csr_name_map = 0x300  <-> "mstatus"
mapping clause csr_name_map = 0x310  <-> "mstatush"

function clause is_CSR_accessible(0x300, _, _) = true // mstatus
function clause is_CSR_accessible(0x310, _, _) = mstatush_is_defined & xlen == 32 // mstatush

// If `menvcfg[DTE]` is cleared while `mstatus[SDT]` is set,
// `mstatus[SDT]` should read as 0.  Any read of the full `mstatus` CSR
// must go through this function instead of using `mstatus.bits`
// directly.
function read_mstatus() -> Mstatus =
  [mstatus with SDT = if currentlyEnabled(Ext_Ssdbltrp) then mstatus[SDT] else 0b0]

// Clearing `misa[{U,S,H}]` can affect `mstatus[{MPP,MPV}]` and other
// fields, so this function should be called after a write to `misa`.
// This effectively legalizes `mstatus` on a `misa` write.  An
// alternative is to always legalize `mstatus` when it is read, but
// that causes a significant performance regression as `mstatus` is
// read for every memory access and for interrupt dispatch between
// every instruction.  This splits the difference: writes to `misa`
// legalize `mstatus` for the new `misa`, but changes to `menvcfg[DTE]`
// are legalized for `mstatus` when it is read (to avoid having to
// update `mstatus` when `menvcfg` is written).
function update_mstatus_for_misa() -> unit = {
  let mxl = architecture_bits(if xlen == 32 then RV32 else RV64);

  mstatus = [mstatus with
    MPV   = if currentlyEnabled(Ext_H)    then mstatus[MPV] else 0b0,
    GVA   = if currentlyEnabled(Ext_H)    then mstatus[GVA] else 0b0,

    SXL   = if xlen != 32 & currentlyEnabled(Ext_S) then mxl else zeros(),
    UXL   = if xlen != 32 & currentlyEnabled(Ext_U) then mxl else zeros(),

    SPELP = if hartSupports(Ext_Zicfilp) & currentlyEnabled(Ext_S) then mstatus[SPELP] else 0b0,
    TSR   = if currentlyEnabled(Ext_S)    then mstatus[TSR] else 0b0,
    TW    = if currentlyEnabled(Ext_U)    then mstatus[TW] else 0b0,
    TVM   = if virtual_memory_supported() then mstatus[TVM] else 0b0,
    MXR   = if virtual_memory_supported() then mstatus[MXR] else 0b0,
    SUM   = if virtual_memory_supported() then mstatus[SUM] else 0b0,
    MPRV  = if currentlyEnabled(Ext_U)    then mstatus[MPRV] else 0b0,

    // If misa.S is cleared while MPP == 01 (i.e. S) and misa.U == 1,
    // this will make MPP read as 00 (i.e. U).  The reasoning here is
    // the following line of the spec:
    //   "Setting xPP to the least-privileged supported mode on an
    //   xRET helps identify software bugs in the management of the
    //   two-level privilege-mode stack."
    MPP   = if have_nominal_privLevel(mstatus[MPP]) then mstatus[MPP] else privLevel_to_bits(lowest_supported_privLevel()),
    SPP   = if currentlyEnabled(Ext_S)    then mstatus[SPP] else 0b0,
    SPIE  = if currentlyEnabled(Ext_S)    then mstatus[SPIE] else 0b0,
    SIE   = if currentlyEnabled(Ext_S)    then mstatus[SIE] else 0b0,
  ];

  long_csr_write_callback(csr_name_map("mstatus"), csr_name_map("mstatush"), read_mstatus().bits);
}

function clause read_CSR(0x300) = read_mstatus().bits[xlen - 1 .. 0]
function clause read_CSR(0x310 if xlen == 32) = read_mstatus().bits[63 .. 32]

function clause write_CSR((0x300, value) if xlen == 64) = { mstatus = legalize_mstatus(mstatus, value); Ok(read_mstatus().bits) }
function clause write_CSR((0x300, value) if xlen == 32) = { mstatus = legalize_mstatus(mstatus, mstatus.bits[63 .. 32] @ value); Ok(read_mstatus().bits[31 .. 0]) }
function clause write_CSR((0x310, value) if xlen == 32) = { mstatus = legalize_mstatus(mstatus, value @ mstatus.bits[31 .. 0]); Ok(read_mstatus().bits[63 .. 32]) }

bitfield Hstatus : bits(64) = {
  HUPMM : 49 .. 48,
  VSXL  : 33 .. 32,
  HUKTE : 24,
  VTSR  : 22,
  VTW   : 21,
  VTVM  : 20,
  VGEIN : 17 .. 12,
  HU    : 9,
  SPVP  : 8,
  SPV   : 7,
  GVA   : 6,
  VSBE  : 5,
}

private function legalize_hstatus(h : Hstatus, v : bits(64)) -> Hstatus = {
  let v = Mk_Hstatus(v);
  [h with
    // HUPMM controls pointer masking for HLV.*/HSV in U-mode (effective VU)
    HUPMM = if currentlyEnabled(Ext_Ssnpm) & is_supported_pmm(PM_SSNPM, pmm_mode(v[HUPMM])) then v[HUPMM] else h[HUPMM],
    // We don't currently support changing VSXL
    // VSXL = v[VSXL]
    HUKTE = if currentlyEnabled(Ext_Svukte) then v[HUKTE] else 0b0,
    VTSR  = v[VTSR],
    VTW   = v[VTW],
    VTVM  = v[VTVM],
    // "VGEIN is a WLRL field that must be able to hold values between zero and
    //  the maximum guest external interrupt number (known as GEILEN), inclusive."
    //  Being WLRL, an out-of-range value keeps the previous one.
    VGEIN = if unsigned(v[VGEIN]) <= geilen then v[VGEIN] else h[VGEIN],
    HU    = v[HU],
    SPVP  = v[SPVP],
    SPV   = v[SPV],
    GVA   = v[GVA],
    // We don't currently support changing VSBE
    // VSBE  = v[VSBE],
  ]
}

register hstatus : Hstatus = [Mk_Hstatus(zeros()) with
  VSXL = architecture_bits(if xlen == 32 then RV32 else RV64)
]

mapping clause csr_name_map = 0x600 <-> "hstatus"
function clause is_CSR_accessible(0x600, _, _) = currentlyEnabled(Ext_H) // hstatus
function clause read_CSR(0x600) = hstatus.bits[xlen - 1 .. 0]
function clause write_CSR(0x600, value) = { hstatus = legalize_hstatus(hstatus, zero_extend(value)); Ok(hstatus.bits[xlen - 1 .. 0]) }

bitfield Seccfg : bits(64) = {
  // Pointer Masking Extension
  PMM    : 33 .. 32,
  // Enable Zicfilp in M-mode
  MLPE   : 10,
  // Enable access to SEED in S-mode
  SSEED  : 9,
  // Enable access to SEED in U-mode
  USEED  : 8,
}

private function legalize_mseccfg(o : Seccfg, v : bits(64)) -> Seccfg = {
  let sseed_read_only_zero =
      (config extensions.Zkr.sseed_read_only_zero : bool)
    | not(currentlyEnabled(Ext_S))
    | not(currentlyEnabled(Ext_Zkr));
  let useed_read_only_zero =
      (config extensions.Zkr.useed_read_only_zero : bool)
    | not(currentlyEnabled(Ext_U))
    | not(currentlyEnabled(Ext_Zkr));

  let v = Mk_Seccfg(v);
  [o with
    PMM   = if currentlyEnabled(Ext_Smmpm) & is_supported_pmm(PM_SMMPM, pmm_mode(v[PMM])) then v[PMM] else o[PMM],
    MLPE  = if hartSupports(Ext_Zicfilp) then v[MLPE] else 0b0,
    SSEED = if sseed_read_only_zero then 0b0 else v[SSEED],
    USEED = if useed_read_only_zero then 0b0 else v[USEED],
  ]
}

register mseccfg : Seccfg = legalize_mseccfg(Mk_Seccfg(zeros()), zeros())

function update_mseccfg_for_misa() -> unit = {
  mseccfg = legalize_mseccfg(mseccfg, mseccfg.bits);
  let csr_reg = csr_name_map("mseccfg");
  if is_CSR_accessible(csr_reg, Machine, CSRWrite) then {
    long_csr_write_callback(csr_reg, csr_name_map("mseccfgh"), mseccfg.bits);
  }
}

mapping clause csr_name_map = 0x747  <-> "mseccfg"
mapping clause csr_name_map = 0x757  <-> "mseccfgh"

// For Sm1p12 and later, "mseccfg exists if Zkr is implemented, or if it is required by other processor features."
function clause is_CSR_accessible(0x747, _, _) = mseccfg_csrs_are_defined & (currentlyEnabled(Ext_Zkr) | hartSupports(Ext_Zicfilp) | currentlyEnabled(Ext_Smmpm)) // mseccfg
function clause is_CSR_accessible(0x757, _, _) = mseccfg_csrs_are_defined & (currentlyEnabled(Ext_Zkr) | hartSupports(Ext_Zicfilp)) & xlen == 32 // mseccfgh

function clause read_CSR(0x747) = mseccfg.bits[xlen - 1 .. 0]
function clause read_CSR(0x757 if xlen == 32) = mseccfg.bits[63 .. 32]

function clause write_CSR((0x747, value) if xlen == 32) = {
  mseccfg = legalize_mseccfg(mseccfg, mseccfg.bits[63 .. 32] @ value);
  Ok(mseccfg.bits[31 .. 0])
}
function clause write_CSR((0x747, value) if xlen == 64) = {
  mseccfg = legalize_mseccfg(mseccfg, value);
  Ok(mseccfg.bits)
}
function clause write_CSR((0x757, value) if xlen == 32) = {
  mseccfg = legalize_mseccfg(mseccfg, value @ mseccfg.bits[31 .. 0]);
  Ok(mseccfg.bits[63 .. 32])
}


// envcfg Resisters
bitfield MEnvcfg : bits(64) = {
  // Supervisor TimeCmp Extension
  STCE   : 63,
  // Page Based Memory Types Extension
  PBMTE  : 62,
  // Svadu
  ADUE   : 61,
  // Smcdeleg
  CDE    : 60,
  // Double Trap
  DTE    : 59,
  // Pointer Masking Extension
  PMM    : 33 .. 32,
  // Cache Block Zero instruction Enable
  CBZE   : 7,
  // Cache Block Clean and Flush instruction Enable
  CBCFE  : 6,
  // Cache Block Invalidate instruction Enable
  CBIE   : 5 .. 4,
  // Shadow Stack Enable
  SSE    : 3,
  // Landing Pad Enable
  LPE    : 2,
  // Fence of I/O implies Memory
  FIOM   : 0,
}

// NOTE: senvcfg's actual width is SXLEN, but this cannot currently be expressed in Sail,
// as PMM occupies bits above 31 and conditional enable/disable of bits is not supported.
bitfield SEnvcfg : bits(64) = {
  // Pointer Masking Extension
  PMM    : 33 .. 32,
  // Supervisor Memory Constant Timing Enable
  UKTE   : 8,
  // Cache Block Zero instruction Enable
  CBZE   : 7,
  // Cache Block Clean and Flush instruction Enable
  CBCFE  : 6,
  // Cache Block Invalidate instruction Enable
  CBIE   : 5 .. 4,
  // Shadow Stack Enable
  SSE    : 3,
  // Landing Pad Enable
  LPE    : 2,
  // Fence of I/O implies Memory
  FIOM   : 0,
}

bitfield HEnvcfg : bits(64) = {
  STCE  : 63,
  PBMTE : 62,
  ADUE  : 61,
  DTE   : 59,
  PMM   : 33 .. 32,
  CBZE  : 7,
  CBCFE : 6,
  CBIE  : 5 .. 4,
  SSE   : 3,
  LPE   : 2,
  FIOM  : 0,
}

function cbie_is_legal(legal : AllowedCBIE, cbie : bits(2)) -> bool = match legal {
  CBIE_None               => cbie == 0b00,
  CBIE_AllowFlush         => cbie == 0b00 | cbie == 0b01,
  CBIE_AllowInval         => cbie == 0b00 | cbie == 0b11,
  CBIE_AllowFlushAndInval => cbie == 0b00 | cbie == 0b01 | cbie == 0b11,
}

private function legalize_xenvcfg_cbie(legal : AllowedCBIE, old_cbie : bits(2), new_cbie : bits(2)) -> bits(2) = {
  if new_cbie == 0b10
  then match xenvcfg_cbie_reserved_behavior {
    Xenvcfg_Fatal => reserved_behavior("xenvcfg.CBIE = 0b10"),
    Xenvcfg_ClearPermissions => 0b00,
    Xenvcfg_Ignore => old_cbie,
  }
  else if cbie_is_legal(legal, new_cbie) then new_cbie
  else old_cbie
}

private function legalize_menvcfg(o : MEnvcfg, v : bits(64)) -> MEnvcfg = {
  let v = Mk_MEnvcfg(v);
  [o with
    FIOM = if sys_enable_writable_fiom then v[FIOM] else 0b0,
    LPE  = if hartSupports(Ext_Zicfilp) then v[LPE] else 0b0,
    SSE  = if hartSupports(Ext_Zicfiss) then v[SSE] else 0b0,
    CBZE = if currentlyEnabled(Ext_Zicboz) then v[CBZE] else 0b0,
    CBCFE = if currentlyEnabled(Ext_Zicbom) then v[CBCFE] else 0b0,
    CBIE = if currentlyEnabled(Ext_Zicbom) then legalize_xenvcfg_cbie(menvcfg_legal_cbie, o[CBIE], v[CBIE]) else 0b00,
    STCE = if currentlyEnabled(Ext_Sstc) then v[STCE] else 0b0,
    PMM = if currentlyEnabled(Ext_Smnpm) & is_supported_pmm(PM_SMNPM, pmm_mode(v[PMM])) then v[PMM] else o[PMM],
    DTE = if hartSupports(Ext_Ssdbltrp) then v[DTE] else 0b0,
    ADUE = if currentlyEnabled(Ext_Svadu) then v[ADUE] else 0b0,
    CDE = if currentlyEnabled(Ext_Smcdeleg) then v[CDE] else 0b0,
    PBMTE = if currentlyEnabled(Ext_Svpbmt) then v[PBMTE] else 0b0,
    // Other extensions are not implemented yet so all other fields are read only zero.
  ]
}

private function legalize_senvcfg(o : SEnvcfg, v : bits(64)) -> SEnvcfg = {
  let v = Mk_SEnvcfg(v);
  [o with
    FIOM = if sys_enable_writable_fiom then v[FIOM] else 0b0,
    LPE = if hartSupports(Ext_Zicfilp) then v[LPE] else 0b0,
    // In this implementation, menvcfg[SSE] does not control the writes to senvcfg[SSE],
    // but does control the reads.  This way, senvcfg[SSE] does not have to be modified
    // when menvcfg[SSE] is cleared.  The "CSR Field Modulation" section of the
    // privileged specification has relevant discussion.  However, henvcfg[SSE] does
    // control these writes (to conditionally ensure senvcfg[SSE] is read-only zero),
    // see `write_CSR` for senvcfg.
    SSE = if hartSupports(Ext_Zicfiss) then v[SSE] else 0b0,
    CBZE = if currentlyEnabled(Ext_Zicboz) then v[CBZE] else 0b0,
    CBCFE = if currentlyEnabled(Ext_Zicbom) then v[CBCFE] else 0b0,
    CBIE = if currentlyEnabled(Ext_Zicbom) then legalize_xenvcfg_cbie(senvcfg_legal_cbie, o[CBIE], v[CBIE]) else 0b00,
    PMM = if currentlyEnabled(Ext_Ssnpm) & is_supported_pmm(PM_SSNPM, pmm_mode(v[PMM])) then v[PMM] else o[PMM],
    UKTE = if currentlyEnabled(Ext_Svukte) then v[UKTE] else 0b0,
    // Other extensions are not implemented yet so all other fields are read only zero.
  ]
}

// Initialised to legal values in case some bits are hard-coded to 1.
register menvcfg : MEnvcfg = legalize_menvcfg(Mk_MEnvcfg(zeros()), zeros())

function update_menvcfg_for_misa() -> unit = {
  menvcfg = legalize_menvcfg(menvcfg, menvcfg.bits);
  let csr_reg = csr_name_map("menvcfg");
  if is_CSR_accessible(csr_reg, Machine, CSRWrite) then {
    long_csr_write_callback(csr_reg, csr_name_map("menvcfgh"), menvcfg.bits);
  }
}

private function legalize_henvcfg(h : HEnvcfg, v : bits(64)) -> HEnvcfg = {
  let v = Mk_HEnvcfg(v);
  [h with
    STCE  = if currentlyEnabled(Ext_Sstc) & menvcfg[STCE] == 0b1 then v[STCE]  else 0b0,
    PBMTE = if currentlyEnabled(Ext_Svpbmt) & menvcfg[PBMTE] == 0b1 then v[PBMTE] else 0b0,
    ADUE  = if currentlyEnabled(Ext_Svadu) & menvcfg[ADUE] == 0b1 then v[ADUE] else 0b0,
    DTE   = if currentlyEnabled(Ext_Ssdbltrp) then v[DTE] else 0b0,
    PMM  = if currentlyEnabled(Ext_Ssnpm) & is_supported_pmm(PM_SSNPM, pmm_mode(v[PMM])) then v[PMM] else h[PMM],
    CBZE  = if currentlyEnabled(Ext_Zicboz) then v[CBZE]  else 0b0,
    CBCFE = if currentlyEnabled(Ext_Zicbom) then v[CBCFE] else 0b0,
    CBIE  = if currentlyEnabled(Ext_Zicbom) then legalize_xenvcfg_cbie(henvcfg_legal_cbie, h[CBIE], v[CBIE]) else 0b00,
    SSE   = if currentlyEnabled(Ext_Zicfiss) & menvcfg[SSE] == 0b1 then v[SSE] else 0b0,
    LPE   = if hartSupports(Ext_Zicfilp) then v[LPE]  else 0b0,
    FIOM  = if sys_enable_writable_fiom  then v[FIOM] else 0b0,
  ]
}

// This register is private to ensure that it is read using `read_senvcfg()`.
private register senvcfg : SEnvcfg = legalize_senvcfg(Mk_SEnvcfg(zeros()), zeros())

// This register is private to ensure that it is read using `read_henvcfg()`.
private register henvcfg : HEnvcfg = legalize_henvcfg(Mk_HEnvcfg(zeros()), zeros())

function read_henvcfg() -> HEnvcfg =
  [henvcfg with
    STCE  = menvcfg[STCE]  & henvcfg[STCE],
    PBMTE = menvcfg[PBMTE] & henvcfg[PBMTE],
    ADUE  = menvcfg[ADUE]  & henvcfg[ADUE],
    DTE   = menvcfg[DTE]   & henvcfg[DTE],
    SSE   = menvcfg[SSE]   & henvcfg[SSE],
  ]

// "When menvcfg.SSE is 0, the henvcfg.SSE and senvcfg.SSE fields are read-only zero."
// When henvcfg.SSE is 0 and V=1 the senvcfg.SSE field is also read-only zero.
// This function should be used for any read of the `senvcfg` CSR that includes the SSE bit.
function read_senvcfg() -> SEnvcfg =
  [senvcfg with SSE = menvcfg[SSE] & senvcfg[SSE] &
                      (if inVirtualPrivilege() then henvcfg[SSE] else 0b1)]

mapping clause csr_name_map = 0x30A  <-> "menvcfg"
mapping clause csr_name_map = 0x31A  <-> "menvcfgh"
mapping clause csr_name_map = 0x10A  <-> "senvcfg"
mapping clause csr_name_map = 0x60A <-> "henvcfg"
mapping clause csr_name_map = 0x61A <-> "henvcfgh"

function clause is_CSR_accessible(0x30A, _, _) = currentlyEnabled(Ext_U) & xenvcfg_csrs_are_defined // menvcfg
function clause is_CSR_accessible(0x31A, _, _) = currentlyEnabled(Ext_U) & (xlen == 32) & xenvcfg_csrs_are_defined // menvcfgh

// This should ideally also check `xstateen.ENVCFG`, but due to module
// interdependency issues, that is handled by `stateen_allows_CSR_access`.
function clause is_CSR_accessible(0x10A, _, _) = currentlyEnabled(Ext_S) & xenvcfg_csrs_are_defined // senvcfg

function clause is_CSR_accessible(0x60A, _, _) = currentlyEnabled(Ext_H) // henvcfg
function clause is_CSR_accessible(0x61A, _, _) = currentlyEnabled(Ext_H) & xlen == 32 // henvcfgh

function clause read_CSR(0x30A) = menvcfg.bits[xlen - 1 .. 0]
function clause read_CSR(0x31A if xlen == 32) = menvcfg.bits[63 .. 32]
function clause read_CSR(0x10A) = read_senvcfg().bits[xlen - 1 .. 0]

function clause read_CSR(0x60A) = read_henvcfg().bits[xlen - 1 .. 0]
function clause read_CSR(0x61A if xlen == 32) = read_henvcfg().bits[63 .. 32]

// Writing `menvcfg` affects how bits of multiple other CSRs are read,
// e.g. `{m,s,vs}status.SDT`, `henvcfg.{DTE, STCE}`, `{h,s}envcfg.{SSE}`.
//
// This is handled as follows: `{h,s}envcfg` are read using `read_*()`
// read accessors, `sstatus` is always dynamically constructed from
// `mstatus`. `vsstatus` is legalized for CSR reads and reads of
// `vsstatus.SDT` are always guarded by `read_henvcfg[DTE]`.
// `read_mstatus()` is used to access the bits of `mstatus`.
function clause write_CSR((0x30A, value) if xlen == 32) = { menvcfg = legalize_menvcfg(menvcfg, menvcfg.bits[63 .. 32] @ value); Ok(menvcfg.bits[31 .. 0]) }
function clause write_CSR((0x30A, value) if xlen == 64) = { menvcfg = legalize_menvcfg(menvcfg, value); Ok(menvcfg.bits) }
function clause write_CSR((0x31A, value) if xlen == 32) = { menvcfg = legalize_menvcfg(menvcfg, value @ menvcfg.bits[31 .. 0]); Ok(menvcfg.bits[63 .. 32]) }
function clause write_CSR(0x10A, value) = {
  let new = legalize_senvcfg(senvcfg, zero_extend(value));
  // When V is 1 and henvcfg[SSE] is 0 the senvcfg[SSE] field is read only zero.
  // senvcfg has no VS copy, so a write from a virtual mode
  // must not change the bit that HS mode later reads back.
  senvcfg = if inVirtualPrivilege() & read_henvcfg()[SSE] == 0b0
            then [new with SSE = senvcfg[SSE]]
            else new;
  Ok(read_senvcfg().bits[xlen - 1 .. 0])
}
function clause write_CSR((0x60A, value) if xlen == 32) = { henvcfg = legalize_henvcfg(henvcfg, henvcfg.bits[63 .. 32] @ value); Ok(read_henvcfg().bits[xlen - 1 .. 0]) }
function clause write_CSR((0x60A, value) if xlen == 64) = { henvcfg = legalize_henvcfg(henvcfg, value); Ok(read_henvcfg().bits) }
function clause write_CSR((0x61A, value) if xlen == 32) = { henvcfg = legalize_henvcfg(henvcfg, value @ henvcfg.bits[31 .. 0]); Ok(read_henvcfg().bits[63 .. 32]) }

// Return whether or not FIOM is currently active, based on the current
// privilege and the menvcfg/senvcfg settings. This means that I/O fences
// imply memory fence.
function is_fiom_active() -> bool = {
  match cur_privilege {
    Machine           => false,
    Supervisor        => menvcfg[FIOM] == 0b1,
    User              => (menvcfg[FIOM] | senvcfg[FIOM]) == 0b1,
    VirtualSupervisor => (menvcfg[FIOM] | henvcfg[FIOM]) == 0b1,
    VirtualUser       => (menvcfg[FIOM] | henvcfg[FIOM] | senvcfg[FIOM]) == 0b1,
  }
}

function clause currentlyEnabled(Ext_Ssdbltrp) =
  hartSupports(Ext_Ssdbltrp) & currentlyEnabled(Ext_S) & menvcfg[DTE] == 0b1

// registers for trap handling

bitfield Mtvec : xlenbits = {
  Base : xlen - 1 .. 2,
  Mode : 1 .. 0
}
register mtvec : Mtvec  // Trap Vector

// PUBLIC: invoked from set_{ms}tvec() [exceptions/sys_exceptions.sail]
function legalize_tvec(
  o : Mtvec,
  v : xlenbits,
  direct_supported : bool,
  direct_alignment_exp : tvec_alignment,
  vectored_supported : bool,
  vectored_alignment_exp : tvec_alignment
) -> Mtvec = {
  let v = Mk_Mtvec(v);
  // Legalize mode.
  let v : Mtvec = match trapVectorMode(v[Mode]) {
    TV_Direct => if direct_supported then v else [v with Mode = o[Mode]],
    TV_Vector => if vectored_supported then v else [v with Mode = o[Mode]],
    _         => match xtvec_mode_reserved_behavior {
      Xtvec_Fatal => reserved_behavior("Tried to write a reserved value (" ^ dec_str(unsigned(v[Mode])) ^ ") to the MODE field of xtvec."),
      Xtvec_Ignore => [v with Mode = o[Mode]],
    },
  };
  // Legalize alignment.
  let base_alignment : tvec_alignment = match trapVectorMode(v[Mode]) {
    TV_Direct   => direct_alignment_exp,
    TV_Vector   => vectored_alignment_exp,
    TV_Reserved => // This should never happen due to the check above.
                   internal_error(__FILE__, __LINE__, "Reserved mode in xtvec."),
  };
  // v[Base] doesn't contain the lowest 2 bits, and hence is at least 4-byte aligned.
  if base_alignment > 2
  then [v with Base = [v[Base] with (base_alignment - 3) .. 0 = zeros()]]
  else v;
}

bitfield Mcause : xlenbits = {
  IsInterrupt : xlen - 1,
  Cause       : xlen - 2 .. 0
}

// The Exception Code is a WLRL field of the `{ms}cause` CSRs.  The
// read-legal is implemented by preserving the previous value.
//
// scause/vscause must also hold any Exception Code in 0-31,
// interrupt or exception alike, so a code that fits in 5 bits
// is kept as written. mcause has no such requirement.
function legalize_cause(o : Mcause, v : xlenbits, is_scause : bool) -> Mcause = {
  let v = Mk_Mcause(v);
  let code = v[Cause];
  if is_scause & unsigned(code) <= 31 then return v;
  if v[IsInterrupt] == 0b1 then {
    // No platform interrupts are currently supported.
    let is_platform_interrupt = (code & sign_extend(0xF0)) != zeros();
    if is_platform_interrupt then return o;
    // The code should now be in the domain of the `interruptType_bits` mapping.
    let intr = interruptType_bits(code[5 .. 0]);
    if is_reserved_interrupt(intr) then return o;
    // The LCOFI interrupt 13 depends on Sscofpmf.
    if intr == I_COF & not(hartSupports(Ext_Sscofpmf))
    then return o;
    if is_hypervisor_interrupt(intr) & not(hartSupports(Ext_H))
    then return o;
  } else {
    // Reserved and custom exceptions with set bits above index 5 are not supported.
    if (code & sign_extend(0xC0)) != zeros() then return o;
    let code = code[5 .. 0];
    if not(exceptionType_bits_backwards_matches(code))
    then return o;
    let exc = exceptionType_bits(code);
    // This doesn't allow custom exceptions to be written.  Currently,
    // a custom exception is only used for an old version of CHERI, but
    // the current version should now have exception codes in the standard space.
    if is_reserved_or_custom_exception(exc) then return o;
    if exc == E_Double_Trap() & not(hartSupports(Ext_Ssdbltrp))
    then return o;
    if exc == E_Software_Check() & not(hartSupports(Ext_Zicfilp) | hartSupports(Ext_Zicfiss))
    then return o;
    // The hardware-error exception code was introduced in version 1.13.
    if exc == E_Hardware_Error() & (priv_isa_version < Privileged_ISA_1_13)
    then return o;
    if is_hypervisor_exception(exc) & not(hartSupports(Ext_H))
    then return o;
  };
  v
}

register mcause : Mcause
mapping clause csr_name_map = 0x342  <-> "mcause"
function clause is_CSR_accessible(0x342, _, _) = true // mcause
function clause read_CSR(0x342) = mcause.bits
function clause write_CSR(0x342, value) = { mcause = legalize_cause(mcause, value, false); Ok(mcause.bits) }

// Interpreting the trap-vector address
function tvec_addr(m : Mtvec, c : Mcause) -> option(xlenbits) = {
  let base : xlenbits = m[Base] @ 0b00;
  match trapVectorMode(m[Mode]) {
    TV_Direct => Some(base),
    TV_Vector => if   c[IsInterrupt] == 0b1
                 then Some(base + (zero_extend(c[Cause]) << 2))
                 else Some(base),
    TV_Reserved => None()
  }
}

// Exception PC

register mepc : xlenbits

// The xepc legalization zeroes xepc[1:0] when Zca is not supported.
// When Zca is supported (whether it is enabled or not), it zeroes only xepc[0].
// PUBLIC: invoked from set_xepc() [exceptions/sys_exceptions.sail]
function legalize_xepc(v : xlenbits) -> xlenbits = {
  if   hartSupports(Ext_Zca)
  then [v with 0 = 0b0]
  else [v with 1..0 = zeros()]
}

// Align value to min supported PC alignment. This is used to
// legalize xepc reads.
function align_pc(addr : xlenbits) -> xlenbits = {
  if currentlyEnabled(Ext_Zca)
  then [addr with 0 = 0b0]
  else [addr with 1..0 = zeros()]
}

// "If the hardware platform specifies that no exceptions set mtval to a nonzero value, then mtval is read-only zero."
function mtval_is_readonly_zero() -> bool =
  not(illegal_instruction_writes_xtval | virtual_instruction_writes_xtval | software_breakpoint_writes_xtval | hardware_breakpoint_writes_xtval |
      misaligned_load_writes_xtval | load_access_fault_writes_xtval | load_page_fault_writes_xtval | load_guest_page_fault_writes_xtval |
      misaligned_samo_writes_xtval | samo_access_fault_writes_xtval | samo_page_fault_writes_xtval | samo_guest_page_fault_writes_xtval |
      misaligned_fetch_writes_xtval | fetch_access_fault_writes_xtval | fetch_page_fault_writes_xtval | fetch_guest_page_fault_writes_xtval |
      hardware_error_exception_writes_xtval | reserved_exceptions_write_xtval | hartSupports(Ext_Zicfiss) | hartSupports(Ext_Zicfilp))

// auxiliary exception registers

register mtval    : xlenbits
register mscratch : xlenbits

mapping clause csr_name_map = 0x343  <-> "mtval"
mapping clause csr_name_map = 0x340  <-> "mscratch"

function clause is_CSR_accessible(0x343, _, _) = true // mtval
function clause is_CSR_accessible(0x340, _, _) = true // mscratch

function clause read_CSR(0x343) = mtval
function clause read_CSR(0x340) = mscratch

function clause write_CSR(0x343, value) = { mtval = if mtval_is_readonly_zero() then zeros() else value; Ok(mtval) }
function clause write_CSR(0x340, value) = { mscratch = value; Ok(mscratch) }

// counters

bitfield Counteren : bits(32) = {
  HPM  : 31 .. 3,
  IR   : 2,
  TM   : 1,
  CY   : 0
}

function clause currentlyEnabled(Ext_Sscounterenw) = hartSupports(Ext_Sscounterenw) & currentlyEnabled(Ext_S)

// Which bits of `scounteren` are writable.
let sys_scounteren_writable_bits : bits(32) = config base.scounteren_writable_bits

// scounteren
private function legalize_scounteren(_c : Counteren, v : xlenbits) -> Counteren =
  Mk_Counteren(v[31 .. 0] & sys_scounteren_writable_bits)

register scounteren : Counteren
mapping clause csr_name_map = 0x106  <-> "scounteren"
function clause is_CSR_accessible(0x106, _, _) = currentlyEnabled(Ext_S) // scounteren
function clause read_CSR(0x106) = zero_extend(scounteren.bits)
function clause write_CSR(0x106, value) = { scounteren = legalize_scounteren(scounteren, value); Ok(zero_extend(scounteren.bits)) }

// Which bits of `hcounteren` are writable.
let sys_hcounteren_writable_bits : bits(32) = config base.hcounteren_writable_bits

// hcounteren
private function legalize_hcounteren(_c : Counteren, v : xlenbits) -> Counteren =
  Mk_Counteren(v[31 .. 0] & sys_hcounteren_writable_bits)

register hcounteren : Counteren
mapping clause csr_name_map = 0x606 <-> "hcounteren"
function clause is_CSR_accessible(0x606, _, _) = currentlyEnabled(Ext_H)
function clause read_CSR(0x606) = zero_extend(hcounteren.bits)
function clause write_CSR(0x606, value) = { hcounteren = legalize_hcounteren(hcounteren, value); Ok(zero_extend(hcounteren.bits)) }

// Which bits of `mcounteren` are writable.
let sys_mcounteren_writable_bits : bits(32) = config base.mcounteren_writable_bits

// mcounteren
function legalize_mcounteren(_c : Counteren, v : xlenbits) -> Counteren = {
  Mk_Counteren(v[31 .. 0] & sys_mcounteren_writable_bits)
}

register mcounteren : Counteren
mapping clause csr_name_map = 0x306  <-> "mcounteren"
function clause is_CSR_accessible(0x306, _, _) = currentlyEnabled(Ext_U) // mcounteren
function clause read_CSR(0x306) = zero_extend(mcounteren.bits)
function clause write_CSR(0x306, value) = { mcounteren = legalize_mcounteren(mcounteren, value); Ok(zero_extend(mcounteren.bits)) }

// mcountinhibit
bitfield Counterin : bits(32) = {
  HPM  : 31 .. 3,
  IR : 2,
  CY : 0
}

private function legalize_mcountinhibit(_c : Counterin, v : xlenbits) -> Counterin = {
  Mk_Counterin(v[31 .. 0] & plat_mcountinhibit_writable_bits)
}

// "If mcountinhibit is not implemented, the model should behave as if the register was zero."
register mcountinhibit : Counterin = Mk_Counterin(zeros())
mapping clause csr_name_map = 0x320  <-> "mcountinhibit"
function clause is_CSR_accessible(0x320, _, _) = plat_have_mcountinhibit // mcountinhibit
function clause read_CSR(0x320) = zero_extend(mcountinhibit.bits)
function clause write_CSR(0x320, value) = { mcountinhibit = legalize_mcountinhibit(mcountinhibit, value); Ok(zero_extend(mcountinhibit.bits)) }

// scountinhibit, masked alias of mcountinhibit for delegated counters
mapping clause csr_name_map = 0x120  <-> "scountinhibit"
function clause is_CSR_accessible(0x120, priv, _) =
  currentlyEnabled(Ext_Ssccfg) & menvcfg[CDE] == 0b1 & priv != VirtualSupervisor
function clause read_CSR(0x120) = zero_extend(mcountinhibit.bits & mcounteren.bits)
function clause write_CSR(0x120, value) = {
  let mask = mcounteren.bits;
  mcountinhibit = legalize_mcountinhibit(mcountinhibit, zero_extend((mcountinhibit.bits & ~(mask)) | (value[31 .. 0] & mask)));
  Ok(zero_extend(mcountinhibit.bits & mask))
}

register mcycle : bits(64)

// minstret
//
// minstret is an architectural register, and can be written to.  The
// spec says that minstret increments on instruction retires need to
// occur before any explicit writes to instret.  However, in our
// simulation loop, we need to execute an instruction to find out
// whether it retired, and hence can only increment instret after
// execution.  To avoid doing this in the case minstret was explicitly
// written to, we track whether it should increment in a separate
// model-internal register.
register minstret : bits(64)

// Should minstret be incremented when the instruction is retired.
register minstret_increment : bool

// machine information registers
register mvendorid : bits(32) = to_bits_checked(config platform.vendorid : int)
register mimpid    : xlenbits = to_bits_checked(config platform.impid : int)
register marchid   : xlenbits = to_bits_checked(config platform.archid : int)
register mhartid   : xlenbits = to_bits_checked(config platform.hartid : int)

register mconfigptr : xlenbits = zeros()

mapping clause csr_name_map = 0xF11  <-> "mvendorid"
mapping clause csr_name_map = 0xF12  <-> "marchid"
mapping clause csr_name_map = 0xF13  <-> "mimpid"
mapping clause csr_name_map = 0xF14  <-> "mhartid"
mapping clause csr_name_map = 0xF15  <-> "mconfigptr"

function clause is_CSR_accessible(0xf11, _, _) = true // mvendorid
function clause is_CSR_accessible(0xf12, _, _) = true // marchdid
function clause is_CSR_accessible(0xf13, _, _) = true // mimpid
function clause is_CSR_accessible(0xf14, _, _) = true // mhartid
function clause is_CSR_accessible(0xf15, _, _) = mconfigptr_is_defined // mconfigptr

function clause read_CSR(0xF11) = zero_extend(mvendorid)
function clause read_CSR(0xF12) = marchid
function clause read_CSR(0xF13) = mimpid
function clause read_CSR(0xF14) = mhartid
function clause read_CSR(0xF15) = mconfigptr

// Additional M-mode registers introduced by hypervisor extension

// TODO: Add config options and legalization functions for mtinst and mtval2
register mtinst : xlenbits
register mtval2 : xlenbits

mapping clause csr_name_map = 0x34A  <-> "mtinst"
mapping clause csr_name_map = 0x34B  <-> "mtval2"

function clause is_CSR_accessible(0x34A, _, _) = currentlyEnabled(Ext_H) // mtinst
function clause is_CSR_accessible(0x34B, _, _) = currentlyEnabled(Ext_H) | hartSupports(Ext_Ssdbltrp) // mtval2

function clause read_CSR(0x34A) = mtinst
function clause read_CSR(0x34B) = mtval2

function clause write_CSR(0x34A, value) = { mtinst = value; Ok(mtinst) }
function clause write_CSR(0x34B, value) = { mtval2 = value; Ok(mtval2) }

// HS-mode registers

register htimedelta : bits(64)

mapping clause csr_name_map = 0x605 <-> "htimedelta"
mapping clause csr_name_map = 0x615 <-> "htimedeltah"

function clause is_CSR_accessible(0x605, _, _) = currentlyEnabled(Ext_H) // htimedelta
function clause is_CSR_accessible(0x615, _, _) = currentlyEnabled(Ext_H) & xlen == 32 // htimedeltah

function clause read_CSR(0x605) = htimedelta[xlen - 1 .. 0]
function clause read_CSR(0x615 if xlen == 32) = htimedelta[63 .. 32]

function clause write_CSR(0x605, value) = { htimedelta[xlen - 1 .. 0] = value; Ok(htimedelta[xlen - 1 .. 0]) }
function clause write_CSR((0x615, value) if xlen == 32) = { htimedelta[63 .. 32] = value; Ok(htimedelta[63 .. 32]) }

register htval  : xlenbits
register htinst : xlenbits

mapping clause csr_name_map = 0x643 <-> "htval"
mapping clause csr_name_map = 0x64A <-> "htinst"

function clause is_CSR_accessible(0x643, _, _) = currentlyEnabled(Ext_H) // htval
function clause is_CSR_accessible(0x64A, _, _) = currentlyEnabled(Ext_H) // htinst

function clause read_CSR(0x643) = htval
function clause read_CSR(0x64A) = htinst

function clause write_CSR(0x643, value) = { htval = value; Ok(htval) }
function clause write_CSR(0x64A, value) = { htinst = value; Ok(htinst) }

// S-mode registers

// sstatus reveals a subset of mstatus
bitfield Sstatus : bits(64) = {
  SD    : xlen - 1,

  UXL   : 33 .. 32,
  SDT   : 24,
  SPELP : 23,
  MXR   : 19,
  SUM   : 18,
  XS    : 16 .. 15,
  FS    : 14 .. 13,
  VS    : 10 .. 9,
  SPP   : 8,
  SPIE  : 5,
  SIE   : 1,
}
// sstatus is a view of mstatus, so there is no register defined.

private function lower_mstatus(m : Mstatus, virt : bool) -> Sstatus = {
  let s = Mk_Sstatus(zeros());

  [s with
    SD = m[SD],
    UXL = m[UXL],
    // "When menvcfg.DTE is zero, [...]. When Ssdbltrp is not
    // implemented sstatus.SDT, vsstatus.SDT, and henvcfg.DTE bits are read-only zero."
    // "When henvcfg.DTE is zero, the implementation behaves as though Ssdbltrp is
    // not implemented for VS-mode and the vsstatus.SDT bit is read-only zero."
    SDT = if currentlyEnabled(Ext_Ssdbltrp) & (not(virt) | read_henvcfg()[DTE] == 0b1)
          then m[SDT] else 0b0,
    SPELP = m[SPELP],
    MXR = m[MXR],
    SUM = m[SUM],
    XS = m[XS],
    FS = m[FS],
    VS = m[VS],
    SPP = m[SPP],
    SPIE = m[SPIE],
    SIE = m[SIE],
  ]
}

private function lift_sstatus(m : Mstatus, s : Sstatus) -> Mstatus = {
  let dirty = extStatus_map(s[FS]) == Dirty | extStatus_map(s[XS]) == Dirty |
              extStatus_map(s[VS]) == Dirty;

  [m with
    SD = bool_to_bit(dirty),
    UXL = s[UXL],
    SDT = s[SDT],
    SPELP = s[SPELP],
    MXR = s[MXR],
    SUM = s[SUM],
    XS = s[XS],
    FS = s[FS],
    VS = s[VS],
    SPP = s[SPP],
    SPIE = s[SPIE],
    SIE = s[SIE],
  ]
}

private function legalize_sstatus(m : Mstatus, v : xlenbits, virt : bool) -> Mstatus = {
  let s = Mk_Sstatus(zero_extend(v));
  let s = [s with SDT = if virt & read_henvcfg()[DTE] == 0b0 then 0b0 else s[SDT]];
  legalize_mstatus(m, lift_sstatus(m, s).bits)
}

// Unlike sstatus, which is only a view of mstatus, vsstatus is a real register
// holding a full Mstatus. Reading individual sstatus fields off it is fine, but
// anything reporting the whole value must lower it first, as read_CSR does.
register vsstatus : Mstatus = [Mk_Mstatus(zeros()) with
  UXL = architecture_bits(if xlen == 32 then RV32 else RV64)
]

mapping clause csr_name_map = 0x200  <-> "vsstatus"
function clause is_CSR_accessible(0x200, _, _) = currentlyEnabled(Ext_H) // vsstatus
function clause read_CSR(0x200) = lower_mstatus(vsstatus, true).bits[xlen - 1 .. 0]
function clause write_CSR(0x200, value) = { vsstatus = legalize_sstatus(vsstatus, value, true); Ok(lower_mstatus(vsstatus, true).bits[xlen - 1 .. 0]) }

mapping clause csr_name_map = 0x100  <-> "sstatus"
function clause is_CSR_accessible(0x100, _, _) = currentlyEnabled(Ext_S) // sstatus
function clause read_CSR(0x100) =
  (if inVirtualPrivilege()
   then lower_mstatus(vsstatus, true)
   else lower_mstatus(mstatus, false)).bits[xlen - 1 .. 0]
function clause write_CSR(0x100, value) =
  if inVirtualPrivilege()
  then { vsstatus = legalize_sstatus(vsstatus, value, true); Ok(lower_mstatus(vsstatus, true).bits[xlen - 1 .. 0]) }
  else { mstatus  = legalize_sstatus(mstatus, value, false); Ok(lower_mstatus(mstatus, false).bits[xlen - 1 .. 0]) }

// Virtual Supervisor related state registers
register vstvec    : Mtvec
register vsscratch : xlenbits
register vsepc     : xlenbits
register vscause   : Mcause
register vstval    : xlenbits

mapping clause csr_name_map = 0x240  <-> "vsscratch"
mapping clause csr_name_map = 0x242  <-> "vscause"
mapping clause csr_name_map = 0x243  <-> "vstval"

function clause is_CSR_accessible(0x240, _, _) = currentlyEnabled(Ext_H) // vsscratch
function clause is_CSR_accessible(0x242, _, _) = currentlyEnabled(Ext_H) // vscause
function clause is_CSR_accessible(0x243, _, _) = currentlyEnabled(Ext_H) // vstval

function clause read_CSR(0x240) = vsscratch
function clause read_CSR(0x242) = vscause.bits
function clause read_CSR(0x243) = vstval

function clause write_CSR(0x240, value) = { vsscratch = value; Ok(vsscratch) }
function clause write_CSR(0x242, value) = { vscause = legalize_cause(vscause, value, true); Ok(vscause.bits) }
function clause write_CSR(0x243, value) = { vstval = value; Ok(vstval) }

// other non-VM related supervisor state
register stvec    : Mtvec
register sscratch : xlenbits
register sepc     : xlenbits
register scause   : Mcause
register stval    : xlenbits

mapping clause csr_name_map = 0x140  <-> "sscratch"
mapping clause csr_name_map = 0x142  <-> "scause"
mapping clause csr_name_map = 0x143  <-> "stval"

function clause is_CSR_accessible(0x140, _, _) = currentlyEnabled(Ext_S) // sscratch
function clause is_CSR_accessible(0x142, _, _) = currentlyEnabled(Ext_S) // scause
function clause is_CSR_accessible(0x143, _, _) = currentlyEnabled(Ext_S) // stval

function clause read_CSR(0x140) = if inVirtualPrivilege() then vsscratch else sscratch
function clause read_CSR(0x142) = if inVirtualPrivilege() then vscause.bits else scause.bits
function clause read_CSR(0x143) = if inVirtualPrivilege() then vstval else stval

function clause write_CSR(0x140, value) = if inVirtualPrivilege() then { vsscratch = value; Ok(vsscratch) } else { sscratch = value; Ok(sscratch) }
function clause write_CSR(0x142, value) = if inVirtualPrivilege() then { vscause = legalize_cause(vscause, value, true); Ok(vscause.bits) } else { scause = legalize_cause(scause, value, true); Ok(scause.bits) }
function clause write_CSR(0x143, value) = if inVirtualPrivilege() then { vstval = value; Ok(vstval) } else { stval = value; Ok(stval) }

//
// Hypervisor guest address translation and protection (hgatp) layout.
bitfield Hgatp64 : bits(64) = {
  Mode : 63 .. 60,
  VMID : 57 .. 44,
  PPN  : 43 .. 0
}

bitfield Hgatp32 : bits(32) = {
  Mode : 31,
  VMID : 28 .. 22,
  PPN  : 21 .. 0
}

register hgatp : xlenbits

function legalize_hgatp(
  arch : Architecture,
  prev_value : xlenbits,
  written_value : xlenbits,
) -> xlenbits = {
  // Unlike satp, a write to hgatp with an unsupported MODE value is not ignored.
  // Instead, the fields are WARL in the normal way: VMID and PPN take the written
  // values and only MODE keeps its previous value. This applies to reserved MODE
  // encodings too.
  if xlen == 32 then {
    let v = Mk_Hgatp32(written_value);
    // Force 16 KiB alignment with PPN[1:0] = 0b00
    let h = Mk_Hgatp32(v[Mode] @ 0b00 @ v[VMID] @ v[PPN][21 .. 2] @ 0b00);
    // Bits above the number of implemented physical address bits
    // are read only zero, since the G-stage root page table lives
    // in real physical memory.
    let h = [h with
      // VMID bits above the number of implemented VMID bits are read only zero.
      VMID = if vmidlen == 0 then zeros() else zero_extend(h[VMID][vmidlen - 1 .. 0]),
      PPN = zero_extend(h[PPN][physaddr_bits - pagesize_bits - 1 .. 0]),
    ];
    match hgatpMode_of_bits(arch, 0b000 @ h[Mode]) {
      None() => [h with Mode = Mk_Hgatp32(prev_value)[Mode]].bits,
      Some(mode) => match mode {
        HBare => h.bits,
        Sv32x4 if sys_hgatp_sv32x4_supported => h.bits,
        _ => [h with Mode = Mk_Hgatp32(prev_value)[Mode]].bits,
      }
    }
  } else if xlen == 64 then {
    let v = Mk_Hgatp64(written_value);
    // Force 16 KiB alignment with PPN[1:0] = 0b00
    let h = Mk_Hgatp64(v[Mode] @ 0b00 @ v[VMID] @ v[PPN][43 .. 2] @ 0b00);
    // PPN field size is 44 bits, and bits above the number of
    // implemented physical address bits are read only zero, since
    // the G-stage root page table lives in real physical memory.
    let h = [h with
      // VMID bits above the number of implemented VMID bits are read only zero.
      VMID = if vmidlen == 0 then zeros() else zero_extend(h[VMID][vmidlen - 1 .. 0]),
      PPN = zero_extend(h[PPN][min(physaddr_bits - pagesize_bits, 44) - 1 .. 0]),
    ];
    match hgatpMode_of_bits(arch, h[Mode]) {
      None() => [h with Mode = Mk_Hgatp64(prev_value)[Mode]].bits,
      Some(mode) => match mode {
        HBare => h.bits,
        Sv39x4 if sys_hgatp_sv39x4_supported => h.bits,
        Sv48x4 if sys_hgatp_sv48x4_supported => h.bits,
        Sv57x4 if sys_hgatp_sv57x4_supported => h.bits,
        _ => [h with Mode = Mk_Hgatp64(prev_value)[Mode]].bits,
      }
    }
  } else {
    internal_error(__FILE__, __LINE__, "Unsupported xlen " ^ dec_str(xlen))
  }
}

//
// S-mode address translation and protection (satp) layout.

bitfield Satp64 : bits(64) = {
  Mode : 63 .. 60,
  Asid : 59 .. 44,
  PPN  : 43 .. 0
}

bitfield Satp32 : bits(32) = {
  Mode : 31,
  Asid : 30 .. 22,
  PPN  : 21 .. 0
}

register satp : xlenbits
register vsatp : xlenbits

// ASID is 9b in Sv32, 16b in Sv39/Sv48/Sv57
function get_asid(stage : TranslationStage) -> asidbits = {
  match stage {
    S_Stage  => if xlen == 32 then Mk_Satp32(satp)[Asid]  else Mk_Satp64(satp)[Asid],
    VS_Stage => if xlen == 32 then Mk_Satp32(vsatp)[Asid] else Mk_Satp64(vsatp)[Asid],
    G_Stage  => zeros(),
  }
}

function get_vmid(stage : TranslationStage) -> vmidbits =
  if stage == S_Stage then zeros() else if xlen == 32 then Mk_Hgatp32(hgatp)[VMID] else Mk_Hgatp64(hgatp)[VMID]

function legalize_satp(
  arch : Architecture,
  is_vsatp : bool,
  prev_value : xlenbits,
  written_value : xlenbits,
) -> xlenbits = {
  // Note that the legalization below allows Bare-mode satp with non-zero
  // values for PPN and ASID.  These values and their effect are UNSPECIFIED
  // according to the spec.
  //
  // vsatp.PPN points into guest-physical, not real physical, address
  // space. It is the root of the VS-stage page table, which is itself
  // G-stage translated before touching real memory. So it must not be
  // masked to physaddr_bits, which only bounds real physical memory.
  if xlen == 32 then {
    let s = Mk_Satp32(written_value);
    let sv32_supported = if is_vsatp then sys_vsatp_sv32_supported else currentlyEnabled(Ext_Sv32);
    // Check for a legal mode before setting other fields.
    let is_mode_legal : bool = match satpMode_of_bits(arch, 0b000 @ s[Mode]) {
      None()  => false,
      Some(Sv_mode) => match Sv_mode {
        // vsatp.MODE resets to 0, so Bare is always supported there.
        Bare => is_vsatp | currentlyEnabled(Ext_Svbare),
        Sv32 => sv32_supported,
        _    => false,
      }
    };
    if not(is_mode_legal) then return prev_value;
    // ASID bits above the number of implemented ASID bits are read only zero.
    let s = [s with
      Asid = if asidlen == 0 then zeros() else zero_extend(s[Asid][asidlen - 1 .. 0]),
    ];
    // vsatp's PPN addresses guest-physical memory, bounded only by
    // the field's own width, not the host's physaddr_bits.
    let s = if is_vsatp then s else [s with
      PPN = zero_extend(s[PPN][physaddr_bits - pagesize_bits - 1 .. 0]),
    ];
    s.bits
  } else if xlen == 64 then {
    let s = Mk_Satp64(written_value);
    // NOTE: Sv32 is not listed because VSXLEN=XLEN here, hstatus.VSXL is
    // read-only. It could be added if changing VSXL is supported.
    let sv39_supported = if is_vsatp then sys_vsatp_sv39_supported else currentlyEnabled(Ext_Sv39);
    let sv48_supported = if is_vsatp then sys_vsatp_sv48_supported else currentlyEnabled(Ext_Sv48);
    let sv57_supported = if is_vsatp then sys_vsatp_sv57_supported else currentlyEnabled(Ext_Sv57);
    // Check for a legal mode before setting other fields.
    let is_mode_legal : bool = match satpMode_of_bits(arch, s[Mode]) {
      None()  => false,
      Some(Sv_mode) =>  match Sv_mode {
        // vsatp.MODE resets to 0, so Bare is always supported there.
        Bare => is_vsatp | currentlyEnabled(Ext_Svbare),
        Sv39 => sv39_supported,
        Sv48 => sv48_supported,
        Sv57 => sv57_supported,
        _    => false,
      }
    };
    if not(is_mode_legal) then return prev_value;
    // ASID bits above the number of implemented ASID bits are read only zero.
    let s = [s with
      Asid = if asidlen == 0 then zeros() else zero_extend(s[Asid][asidlen - 1 .. 0]),
    ];
    // vsatp's PPN addresses guest-physical memory, bounded only by
    // the field's own width, not the host's physaddr_bits.
    let s = if is_vsatp then s else [s with
      PPN = zero_extend(s[PPN][min(physaddr_bits - pagesize_bits, 44) - 1 .. 0]),
    ];
    s.bits
  } else {
    internal_error(__FILE__, __LINE__, "Unsupported xlen" ^ dec_str(xlen))
  }
}

//
// Entropy Source - Platform access to random bits.
// NOTE: This would be better placed in platform.sail, but that file
// appears _after_ this one in the compile order meaning the valspec
// for this function is unavailable when it's first encountered in
// read_seed_csr. Hence it appears here.
val get_16_random_bits = impure {
    interpreter: "Platform.get_16_random_bits",
    cpp: "plat_get_16_random_bits",
    lem: "plat_get_16_random_bits"
} : unit -> bits(16)


enum FeatureEnabledResult = {FEATURE_ENABLED, FEATURE_ILLEGAL, FEATURE_VIRTUAL}

// Several features are controlled by enable bits in machine/supervisor/hypervisor
// CSRs (m/s/henvcfg, m/s/hcounteren, etc.). This function abstracts that logic,
// returning whether the feature is enabled, and if not, whether the failure should
// raise an illegal-instruction or virtual-instruction exception.
function feature_enabled_for_priv(p : Privilege, machine_enable_bit : bits(1), supervisor_enable_bit : bits(1), hypervisor_enable_bit : bits(1)) -> FeatureEnabledResult = match p {
  Machine           => FEATURE_ENABLED,
  Supervisor        => if machine_enable_bit == 0b1 then FEATURE_ENABLED else FEATURE_ILLEGAL,
  User              => if machine_enable_bit == 0b1 & (not(currentlyEnabled(Ext_S)) | supervisor_enable_bit == 0b1)
                       then FEATURE_ENABLED else FEATURE_ILLEGAL,
  VirtualSupervisor => if machine_enable_bit == 0b0 then FEATURE_ILLEGAL
                       else if hypervisor_enable_bit == 0b0 then FEATURE_VIRTUAL
                       else FEATURE_ENABLED,
  VirtualUser       => if machine_enable_bit == 0b0 then FEATURE_ILLEGAL
                       else if hypervisor_enable_bit == 0b0 | supervisor_enable_bit == 0b0 then FEATURE_VIRTUAL
                       else FEATURE_ENABLED,
}

// Return true if the counter is enabled.
function counter_enabled(index: range(0, 31), priv : Privilege) -> bool =
  match feature_enabled_for_priv(priv, mcounteren.bits[index], scounteren.bits[index], hcounteren.bits[index]) {
    FEATURE_ENABLED => true,
    _               => false,
  }

// Return the effective architecture for the given privilege mode
function architecture(priv : Privilege) -> Architecture = {
  if   xlen == 32
  then return RV32;

  architecture_bits(match priv {
    Machine           => misa[MXL],
    Supervisor        => mstatus[SXL],
    User              => mstatus[UXL],
    VirtualSupervisor => hstatus[VSXL],
    VirtualUser       => vsstatus[UXL],
  })
}

function in32BitMode() -> bool = {
  architecture(cur_privilege) == RV32
}
