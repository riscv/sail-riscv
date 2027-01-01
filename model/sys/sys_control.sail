// =======================================================================================
// This Sail RISC-V architecture model, comprising all files and
// directories except where otherwise noted is subject the BSD
// two-clause license in the LICENSE file.
//
// SPDX-License-Identifier: BSD-2-Clause
// =======================================================================================

// Machine-mode and supervisor-mode functionality.

function effectivePrivilege(access : MemoryAccessType(mem_payload), m : Mstatus, priv : Privilege) -> Privilege =
  if   not(is_implicit_access(access)) & m[MPRV] == 0b1
  // MPV is ignored when MPP=3, as there is no virtual machine mode
  then privLevel_bits(m[MPP], if m[MPP] == 0b11 then 0b0 else m[MPV])
  else priv

// CSR access control

function csrAccess(csr : csreg) -> csrRW = csr[11..10]
function csrPriv(csr : csreg) -> nom_priv_bits = csr[9..8]

// When hypervisor is enabled, `Supervisor` (HS-mode) and
// `VirtualSupervisor` (VS-mode) privileges are encoded as `0b01` in
// `privLevel_bits()`, but the CSR addresses for hypervisor and VS
// CSRs encode the required privilege as `0b10`.  This overrides
// the encoding in `privLevel_bits()` for the purposes of CSR privilege
// checks.
private function privLevel_to_CSR_privbits(p : Privilege) -> nom_priv_bits =
  match p {
    User              => 0b00,
    VirtualUser       => 0b00,
    // Note that this `if` is not strictly necessary. We could return
    // 0b10 unconditionally if other checks ensure that hypervisor
    // CSRs do not exist if H is not enabled.
    Supervisor        => if currentlyEnabled(Ext_H) then 0b10 else 0b01,
    VirtualSupervisor => 0b01,
    Machine           => 0b11,
  }

// Check that the CSR access is made with sufficient privilege.
function check_CSR_priv(csr : csreg, p : Privilege) -> bool =
  privLevel_to_CSR_privbits(p) >=_u csrPriv(csr)

// Check that the CSR access isn't a write to a read-only CSR.
function check_CSR_access(csr : csreg, access_type : CSRAccessType) -> bool =
  not((access_type == CSRWrite | access_type == CSRReadWrite) & (csrAccess(csr) == 0b11))

function check_CSR(csr : csreg, p : Privilege, access_type : CSRAccessType) -> bool =
    check_CSR_priv(csr, p)
  & check_CSR_access(csr, access_type)
  & is_CSR_accessible(csr, p, access_type)
  & stateen_allows_CSR_access(csr, p, access_type)

function check_CSR_result(csr : csreg, p : Privilege, access_type : CSRAccessType) -> CSRCheckResult = {
  if check_CSR(csr, p, access_type) then
    CSR_Check_OK()
  else if (p == VirtualSupervisor | p == VirtualUser) & is_CSR_exception_virtual(csr, p, access_type) then
    CSR_Virtual()
  else
    CSR_Illegal()
}

// Exception delegation: given an exception and the privilege at which
// it occurred, returns the privilege at which it should be handled.
function exception_delegatee(e : ExceptionType, p : Privilege) -> Privilege = {
  let idx = unsigned(exceptionType_bits(e));
  // Note that `medeleg` can have bits set for custom exceptions (see
  // `core/interrupt_regs.sail:legalize_medeleg()`).
  let super = bit_to_bool(medeleg.bits[idx]);
  let virtual = bit_to_bool(hedeleg.bits[idx]) & inVirtualPrivilege();

  let deleg = if currentlyEnabled(Ext_S) & super
              then if currentlyEnabled(Ext_H) & virtual
                   then VirtualSupervisor
                   else Supervisor
              else Machine;

  // Cannot delegate to a less privileged mode.
  if privLevel_to_bits(deleg) >=_u privLevel_to_bits(p)
  then deleg else p
}

// "Multiple simultaneous interrupts destined for M-mode are handled
// in the following decreasing priority order: MEI, MSI, MTI, SEI,
// SSI, STI, LCOFI."
//
// "Multiple simultaneous interrupts destined for HS-mode are handled
// in the following decreasing priority order: SEI, SSI, STI, SGEI,
// VSEI, VSSI, VSTI, LCOFI."
function findPendingInterrupt(ip : xlenbits) -> option(InterruptType) = {
  let ip = Mk_Minterrupts(ip);
  if      ip[MEI]   == 0b1 then Some(I_M_External)
  else if ip[MSI]   == 0b1 then Some(I_M_Software)
  else if ip[MTI]   == 0b1 then Some(I_M_Timer)
  else if ip[SEI]   == 0b1 then Some(I_S_External)
  else if ip[SSI]   == 0b1 then Some(I_S_Software)
  else if ip[STI]   == 0b1 then Some(I_S_Timer)
  else if ip[SGEI]  == 0b1 then Some(I_SG_External)
  // NOTE: VSEI, VSSI, and VSTI only reach here via the pending_s set,
  // i.e. when hideleg leaves them undelegated and they are taken in
  // HS-mode. getPendingSet() translates them to their S-level
  // counterparts on the pending_vs path, so they are zero there.
  else if ip[VSEI]  == 0b1 then Some(I_VS_External)
  else if ip[VSSI]  == 0b1 then Some(I_VS_Software)
  else if ip[VSTI]  == 0b1 then Some(I_VS_Timer)
  else if ip[LCOFI] == 0b1 then Some(I_COF)
  else                          None()
}

// Given the current privilege level, return the pending set
// of interrupts for the highest privilege that has any pending.
//
// We don't use the lowered views of {xie,xip} here, since the spec
// allows for example the M_Timer to be delegated to the S-mode.
//
// This is used when the hart is in the Active state.
function getPendingSet(priv : Privilege) -> option((xlenbits, Privilege)) = {
  // If no interrupts are enabled, the pending set will be empty.
  if mie.bits == zeros() then return None();
  // If S-mode is not currently enabled then ignore mideleg.
  let mideleg_bits = if currentlyEnabled(Ext_S) then mideleg.bits else zeros();
  // If HS-mode is not currently enabled then ignore hideleg.
  let hideleg_bits = if currentlyEnabled(Ext_H) then hideleg.bits else zeros();

  // Read mip with the external platform interrupts ORed in.
  let pending    = read_mip(IncludePlatformInterrupts).bits & mie.bits;
  // Note that `mideleg` can have bits set for interrupts designated
  // for platform use (see
  // `core/interrupt_regs.sail:legalize_mideleg()`), but those
  // interrupts are not known in `findPendingInterrupt()` above.
  let pending_m  = pending & ~(mideleg_bits);
  let pending_s  = pending &   mideleg_bits  & ~(hideleg_bits);
  let pending_vs = pending &   mideleg_bits  &   hideleg_bits;

  let mIE  = (priv == Machine           & mstatus[MIE] == 0b1)  | priv != Machine;
  let sIE  = (priv == Supervisor        & mstatus[SIE] == 0b1)  | priv == User | priv == VirtualSupervisor | priv == VirtualUser;
  let vsIE = (priv == VirtualSupervisor & vsstatus[SIE] == 0b1) | priv == VirtualUser;

  if      mIE  & (pending_m  != zeros()) then Some((pending_m, Machine))
  else if sIE  & (pending_s  != zeros()) then Some((pending_s, Supervisor))
  else if vsIE & (pending_vs != zeros()) then {
    // Translate VS-level interrupts to their S-level counterpart
    let vs = Mk_Minterrupts(pending_vs);
    let translated = [vs with
      SEI = vs[VSEI], VSEI = 0b0,
      SSI = vs[VSSI], VSSI = 0b0,
      STI = vs[VSTI], VSTI = 0b0,
    ];
    Some((translated.bits, VirtualSupervisor))
  }
  else None()
}

// Check if a locally enabled interrupt is pending.
//
// This does not examine the global enable bits (MIE and SIE in
// mstatus) and their delegation in mideleg. It does honor the
// local interrupt enables in mie.
//
// This is used when the hart is in the Waiting state, caused by
// instructions such as WFI and WRS.{NTO,STO}.
//
// The relevant detail in the privileged spec is:
// https://riscv.github.io/riscv-isa-manual/snapshot/privileged/#wfi
//
// "The operation of WFI must be unaffected by the global interrupt
// bits in mstatus (MIE and SIE) and the delegation register mideleg
// (i.e., the hart must resume if a locally enabled interrupt becomes
// pending, even if it has been delegated to a less-privileged mode),
// but should honor the individual interrupt enables (e.g, MTIE)
// (i.e., implementations should avoid resuming the hart if the
// interrupt is pending but not individually enabled)."
function shouldWakeForInterrupt() -> bool = {
  (read_mip(IncludePlatformInterrupts).bits & mie.bits) != zeros()
}

// Examine the current interrupt state and return an interrupt to be *
// handled (if any), and the privilege it should be handled at.
function dispatchInterrupt(priv : Privilege) -> option((InterruptType, Privilege)) = {
  match getPendingSet(priv) {
    None()       => None(),
    Some(ip, p)  => match findPendingInterrupt(ip) {
                      None()  => None(),
                      Some(i) => Some((i, p)),
                    }
  }
}

// trap value
function tval(excinfo : option(xlenbits)) -> xlenbits = {
  match (excinfo) {
    Some(e) => e,
    None()  => zeros()
  }
}

function track_trap(p : Privilege, is_interrupt : bool, cause : exc_code) -> unit = {
  long_csr_write_callback(csr_name_map("mstatus"), csr_name_map("mstatush"), read_mstatus().bits);
  match (p) {
    Machine => {
      csr_write_callback(csr_name_map("mcause"), mcause.bits);
      csr_write_callback(csr_name_map("mtval"), mtval);
      csr_write_callback(csr_name_map("mepc"), mepc);
      if currentlyEnabled(Ext_H) then {
        csr_write_callback(csr_name_map("mtval2"), mtval2);
        csr_write_callback(csr_name_map("mtinst"), mtinst);
      };
    },
    Supervisor => {
      csr_write_callback(csr_name_map("scause"), scause.bits);
      csr_write_callback(csr_name_map("stval"), stval);
      csr_write_callback(csr_name_map("sepc"), sepc);
      if currentlyEnabled(Ext_H) then {
        csr_write_callback(csr_name_map("hstatus"), hstatus.bits[xlen - 1 .. 0]);
        csr_write_callback(csr_name_map("htval"), htval);
        csr_write_callback(csr_name_map("htinst"), htinst);
      };
    },
    User              => internal_error(__FILE__, __LINE__, "Invalid privilege level"),
    VirtualUser       => internal_error(__FILE__, __LINE__, "Invalid privilege level"),
    VirtualSupervisor => {
      csr_write_callback(csr_name_map("vscause"), vscause.bits);
      csr_write_callback(csr_name_map("vstval"), vstval);
      csr_write_callback(csr_name_map("vsepc"), vsepc);
      csr_write_callback(csr_name_map("vsstatus"), vsstatus.bits[xlen - 1 .. 0]);
    },
  };

  trap_callback(is_interrupt, cause);
}

// Compute the value to write to xtval on a trap.
function xtval_exception_value(e : ExceptionType, excinfo : xlenbits) -> option(xlenbits) = {
  if match e {
    E_Illegal_Instr() => illegal_instruction_writes_xtval,
    E_Virtual_Instr() => virtual_instruction_writes_xtval,
    E_Breakpoint(Brk_Software) => software_breakpoint_writes_xtval,
    E_Breakpoint(Brk_Hardware) => hardware_breakpoint_writes_xtval,
    E_Load_Addr_Align() => misaligned_load_writes_xtval,
    E_Load_Access_Fault() => load_access_fault_writes_xtval,
    E_Load_Page_Fault() => load_page_fault_writes_xtval,
    E_Load_GPage_Fault() => load_guest_page_fault_writes_xtval,
    E_SAMO_Addr_Align() => misaligned_samo_writes_xtval,
    E_SAMO_Access_Fault() => samo_access_fault_writes_xtval,
    E_SAMO_Page_Fault() => samo_page_fault_writes_xtval,
    E_SAMO_GPage_Fault() => samo_guest_page_fault_writes_xtval,
    E_Fetch_Addr_Align() => misaligned_fetch_writes_xtval,
    E_Fetch_Access_Fault() => fetch_access_fault_writes_xtval,
    E_Fetch_Page_Fault() => fetch_page_fault_writes_xtval,
    E_Fetch_GPage_Fault() => fetch_guest_page_fault_writes_xtval,
    E_Software_Check() => true,
    E_Hardware_Error() => hardware_error_exception_writes_xtval,
    E_U_EnvCall()  => false,
    E_S_EnvCall()  => false,
    E_VS_EnvCall() => false,
    E_M_EnvCall()  => false,
    E_Extension(_) => true,
    E_Double_Trap() => true,
    // the rest are all reserved exceptions
    E_Reserved_14() => reserved_exceptions_write_xtval,
    E_Reserved_17() => reserved_exceptions_write_xtval,
  } then Some(excinfo) else None()
}

// GVA is only set if a guest VA is actually written to xtval.
function xtval_is_gva(e : ExceptionContext) -> bool =
  e.excinfo_is_gva & is_some(xtval_exception_value(e.trap, e.excinfo))

// Handle a trap, after the double trap checks in trap_handler.
function trap_handler_inner(
  del_priv       : Privilege,
  c              : TrapCause,
  pc             : xlenbits,
) -> xlenbits = {
  let is_interrupt = trapCause_is_interrupt(c);
  let cause        = trapCause_bits(c);

  // TODO: Improve this
  let (excinfo_is_gva, excinfo, excinfo2, excinst, ext) : (bool, option(xlenbits), option(xlenbits), option(xlenbits), option(ext_exception)) = match c {
    Interrupt(_) => (false, Some(zeros()), None(), None(), None()),
    Exception(ctx) => (xtval_is_gva(ctx), xtval_exception_value(ctx.trap, ctx.excinfo), ctx.excinfo2, ctx.excinst, ctx.ext),
  };

  if   get_config_print_exception() | get_config_print_interrupt()
  then print_log("handling " ^ to_str(c) ^ " at priv " ^ to_str(del_priv) ^
          " | tval="  ^ bits_str(tval(excinfo))  ^
          " | tval2=" ^ bits_str(tval(excinfo2)) ^
          " | tinst=" ^ bits_str(tval(excinst)));

  if hartSupports(Ext_Zicfilp) then zicfilp_preserve_elp_on_trap(del_priv);

  generate_trap_event(c);

  let prev_priv = cur_privilege;
  // Match icount before the trap state update, the match happens in the old mode.
  match_icount_triggers(prev_priv, prevent_reentrance(TA_Breakpoint, prev_priv));
  clear_mcontrol6_matches();

  let tvec : xlenbits = match del_priv {
    Machine => {
      mcause[IsInterrupt] = bool_to_bit(is_interrupt);
      mcause[Cause]       = zero_extend(cause);

      mstatus[MPIE] = mstatus[MIE];
      mstatus[MIE]  = 0b0;
      mstatus[MPP]  = privLevel_to_bits(cur_privilege);

      mstatus[MPV] = bool_to_bit(inVirtualPrivilege());
      mstatus[GVA] = bool_to_bit(excinfo_is_gva);

      mtval         = tval(excinfo);
      mtval2        = tval(excinfo2);
      mtinst        = tval(excinst);
      mepc          = pc;

      cur_privilege = del_priv;

      handle_trap_extension(del_priv, pc, ext);

      if currentlyEnabled(Ext_Sdtrig) then tcontrol_trap_into_mmode();

      track_trap(del_priv, is_interrupt, cause);

      prepare_trap_vector(del_priv, mcause)
    },
    Supervisor => {
      assert (currentlyEnabled(Ext_S), "no supervisor mode present for delegation");

      scause[IsInterrupt] = bool_to_bit(is_interrupt);
      scause[Cause]       = zero_extend(cause);

      mstatus[SPIE] = mstatus[SIE];
      mstatus[SIE]  = 0b0;
      mstatus[SPP]  = match cur_privilege {
        User              => 0b0,
        VirtualUser       => 0b0,
        Supervisor        => 0b1,
        VirtualSupervisor => 0b1,
        Machine           => internal_error(__FILE__, __LINE__, "invalid privilege for s-mode trap"),
      };

      hstatus[SPV]  = bool_to_bit(inVirtualPrivilege());
      hstatus[SPVP] = if inVirtualPrivilege() then mstatus[SPP] else hstatus[SPVP];
      hstatus[GVA]  = bool_to_bit(excinfo_is_gva);

      stval           = tval(excinfo);
      htval           = tval(excinfo2);
      htinst          = tval(excinst);
      sepc            = pc;

      cur_privilege   = del_priv;

      handle_trap_extension(del_priv, pc, ext);

      track_trap(del_priv, is_interrupt, cause);

      prepare_trap_vector(del_priv, scause)
    },
    User              => internal_error(__FILE__, __LINE__, "Invalid privilege level"),
    VirtualUser       => internal_error(__FILE__, __LINE__, "Invalid privilege level"),
    VirtualSupervisor => {
      assert(currentlyEnabled(Ext_H), "no hypervisor-extended supervisor mode present for delegation");

      vscause[IsInterrupt] = bool_to_bit(is_interrupt);
      vscause[Cause]       = zero_extend(cause);

      vsstatus[SPIE] = vsstatus[SIE];
      vsstatus[SIE]  = 0b0;
      vsstatus[SPP]  = match cur_privilege {
        VirtualUser       => 0b0,
        VirtualSupervisor => 0b1,
        _                 => internal_error(__FILE__, __LINE__, "invalid privilege for vs-mode trap"),
      };

      vsepc          = pc;
      vstval         = tval(excinfo);

      cur_privilege  = del_priv;

      handle_trap_extension(del_priv, pc, ext);

      track_trap(del_priv, is_interrupt, cause);

      prepare_trap_vector(del_priv, vscause)
    },
  };

  // Match after the trap state update so the reentrancy check reads the
  // handler's MIE or SIE (interrupt-enabled reentrancy) or MTE (tcontrol-based reentrancy).
  match c {
    Interrupt(intr) => match_itrigger_triggers(intr, prev_priv, del_priv),
    Exception(ctx)  => match_etrigger_triggers(ctx.trap, prev_priv, del_priv),
  };
  tvec
}

// "When a trap is to be taken into M-mode, if the MDT bit is currently 0, it is
// then set to 1, and the trap is delivered as expected. However, if MDT is
// already set to 1, then this is an unexpected trap."
function machine_trap_set_mdt() -> unit = {
  if currentlyEnabled(Ext_Smdbltrp) then {
    if mstatus[MDT] == 0b0 then {
      if get_config_print_exception() | get_config_print_interrupt()
      then print_log("setting mstatus[MDT] for Double Trap");
      mstatus[MDT] = 0b1
    } else {
      // "the hart enters a critical-error state without updating any
      // architectural state, including the pc", ceasing execution and
      // signalling the platform.
      // TODO (Optional): print the frozen state and return a double trap
      // result from try_step() instead of aborting here.
      // TODO: with Smrnmi and mnstatus[NMIE] set, this traps to the RNMI
      // handler instead of entering the critical-error state.
      assert(false, "unexpected trap taken in machine mode")
    }
  }
}

// The double-trap exception delivered to M-mode for an unexpected trap c.
// "the hart writes registers, except mcause and mtval2, with the same
// information that the unexpected trap would have written if it was taken into
// M-mode. The mtval2 register is then set to what would be otherwise written
// into the mcause register by the unexpected trap."
function double_trap_cause(c : TrapCause) -> TrapCause = {
  let unexpected_cause = [Mk_Mcause(zeros()) with
    IsInterrupt = bool_to_bit(trapCause_is_interrupt(c)),
    Cause       = zero_extend(trapCause_bits(c)),
  ].bits;
  Exception(match c {
    Interrupt(_) => struct {
      trap           = E_Double_Trap(),
      excinfo_is_gva = false,
      excinfo        = zeros(),
      excinfo2       = Some(unexpected_cause),
      excinst        = None(),
      excinst_offset = zeros(),
      ext            = None(),
    },
    Exception(e) => struct {
      trap           = E_Double_Trap(),
      excinfo_is_gva = xtval_is_gva(e),
      // mtval gets what the unexpected trap would have written.
      excinfo        = tval(xtval_exception_value(e.trap, e.excinfo)),
      excinfo2       = Some(unexpected_cause),
      excinst        = e.excinst,
      excinst_offset = e.excinst_offset,
      ext            = e.ext,
    },
  })
}

// Handle exceptional ctl flow by updating nextPC and operating privilege,
// checking for a double trap first.
function trap_handler(del_priv : Privilege, c : TrapCause, pc : xlenbits) -> xlenbits = {
  // This must come before trap_handler_inner, because an unexpected trap in
  // M-mode updates no architectural state at all.
  match del_priv {
    Machine => machine_trap_set_mdt(),
    // "When a trap is to be taken into S-mode, if the SDT bit is currently 0,
    // it is then set to 1 [...] However, if SDT is already set to 1, then this
    // is an unexpected trap. In the event of an unexpected trap, a double-trap
    // exception trap is delivered into M-mode."
    Supervisor =>
      if currentlyEnabled(Ext_Ssdbltrp) then {
        if mstatus[SDT] == 0b0 then {
          if get_config_print_exception() | get_config_print_interrupt()
          then print_log("setting mstatus[SDT] for Double Trap");
          mstatus[SDT] = 0b1
        } else {
          machine_trap_set_mdt();
          return trap_handler_inner(Machine, double_trap_cause(c), pc)
        }
      },
    VirtualSupervisor =>
      if currentlyEnabled(Ext_Ssdbltrp) & read_henvcfg()[DTE] == 0b1 then {
        if vsstatus[SDT] == 0b0 then {
          if get_config_print_exception() | get_config_print_interrupt()
          then print_log("setting vsstatus[SDT] for Double Trap");
          vsstatus[SDT] = 0b1
        } else {
          machine_trap_set_mdt();
          return trap_handler_inner(Machine, double_trap_cause(c), pc)
        }
      },
    // trap_handler_inner reports these as internal errors.
    User        => (),
    VirtualUser => (),
  };

  trap_handler_inner(del_priv, c, pc)
}

function exception_handler(cur_priv : Privilege, exc_context : ExceptionContext, pc: xlenbits) -> xlenbits = {
  let del_priv = exception_delegatee(exc_context.trap, cur_priv);
  if   get_config_print_exception()
  then print_log("trapping from " ^ to_str(cur_priv) ^ " to " ^ to_str(del_priv)
                          ^ " to handle " ^ to_str(exc_context.trap));
  trap_handler(del_priv, Exception(exc_context), pc);
}

function handle_exception(c : ExceptionContext) -> unit = {
  set_next_pc(exception_handler(cur_privilege, c, PC))
}

function handle_interrupt(i : InterruptType, del_priv : Privilege) -> unit =
  set_next_pc(trap_handler(del_priv, Interrupt(i), PC))

// Reset misa to enable the maximal set of supported extensions.
function reset_misa() -> unit = {
  misa[A]   = bool_to_bit(hartSupports(Ext_A));   // atomics
  misa[C]   = bool_to_bit(hartSupports(Ext_C));   // RVC
  misa[B]   = bool_to_bit(hartSupports(Ext_B));   // Bit-manipulation
  misa[H]   = bool_to_bit(hartSupports(Ext_H));   // hypervisor
  misa[M]   = bool_to_bit(hartSupports(Ext_M));   // integer multiply/divide
  misa[U]   = bool_to_bit(hartSupports(Ext_U));   // user-mode
  misa[S]   = bool_to_bit(hartSupports(Ext_S));   // supervisor-mode
  misa[V]   = bool_to_bit(hartSupports(Ext_V));   // vector extension

  // Base integer ISA (disabled if we only support the 16-register E base).
  misa[E] = bool_to_bit(base_E_enabled);
  misa[I] = ~(misa[E]);

  if   hartSupports(Ext_F) & hartSupports(Ext_Zfinx)
  then internal_error(__FILE__, __LINE__, "F and Zfinx cannot both be enabled!");

  // We currently support both F and D
  misa[F]   = bool_to_bit(hartSupports(Ext_F));      // single-precision
  misa[D]   = if   flen >= 64
              then bool_to_bit(hartSupports(Ext_D))  // double-precision
              else 0b0;

  // Set `X` as configured.
  misa[X]   = bool_to_bit(plat_has_non_standard_extensions);
  csr_write_callback(csr_name_map("misa"), misa.bits);

  update_csrs_for_misa();
}

// Address to reset PC to on reset.
register pc_reset_address : xlenbits = zeros()
// This is called externally to set the PC reset address to the ELF entry point.
// bits(64) is used because it's easier to deal with in C.
function set_pc_reset_address(addr : bits(64)) -> unit = pc_reset_address = trunc(addr)

// This function is called on reset, so it should only perform the reset actions
// described in the "Reset" section of the privileged architecture specification.
function reset_sys() -> unit = {

  // "Upon reset, a hart's privilege mode is set to M."
  cur_privilege = Machine;

  // "The misa register is reset to enable the maximal set of supported extensions"
  reset_misa();

  // "The mstatus fields MIE and MPRV are reset to 0."
  mstatus[MIE] = 0b0;
  mstatus[MPRV] = 0b0;

  // "Upon reset, the MDT field is set to 1."
  if hartSupports(Ext_Smdbltrp) then mstatus[MDT] = 0b1;

  // Though {ms}tvec are unspecified on reset, their mode should hold
  // a supported value when read.
  reset_tvecs();

  // "If little-endian memory accesses are supported, the mstatus/mstatush field
  // MBE is reset to 0."
  // TODO: The handling of mstatush is a bit awkward currently, but the model
  // currently only supports little endian so MBE is always 0.
  // See https://github.com/riscv/sail-riscv/issues/639
  // mstatus[MBE] = 0b0;

  long_csr_write_callback(csr_name_map("mstatus"), csr_name_map("mstatush"), read_mstatus().bits);

  // An implementation may fix some mideleg bits to one.
  reset_mideleg();

  // "For implementations with the "A" standard extension, there is no valid load reservation."
  cancel_reservation();

  // "The pc is set to an implementation-defined reset vector."
  PC = pc_reset_address;
  nextPC = pc_reset_address;

  // "The mcause register is set to a value indicating the cause of the reset."
  // "The mcause values after reset have implementation-specific interpretation,
  // but the value 0 should be returned on implementations that do not
  // distinguish different reset conditions."
  mcause.bits = zeros();
  csr_write_callback(csr_name_map("mcause"), mcause.bits);

  // "Writable PMP registers’ A and L fields are set to 0, unless the platform
  // mandates a different reset value for some PMP registers’ A and L fields."
  reset_pmp();

  // "The [s,u]seed bits must have a defined reset value. The system must
  // not allow them to be in an undefined state after a reset."
  mseccfg[SSEED] = bool_to_bit(config extensions.Zkr.sseed_reset_value : bool);
  mseccfg[USEED] = bool_to_bit(config extensions.Zkr.useed_reset_value : bool);

  // If the Zicfilp extension is implemented, the mseccfg.MLPE field is reset to 0.
  if hartSupports(Ext_Zicfilp) then mseccfg[MLPE] = 0b0;

  // "On reset, all writable mstateen bits are initialized by the hardware to zeros."
  reset_stateen();

  // TODO: Probably need to remove these vector resets too but it needs
  // refactoring anyway. See https://github.com/riscv/sail-riscv/issues/566 etc.
  // If they are kept then callbacks need to be added.

  // initialize vector csrs
  vstart           = zeros();
  vl               = zeros();
  vcsr[vxrm]       = 0b00;
  vcsr[vxsat]      = 0b0;
  vtype[vill]      = 0b1;
  vtype[reserved]  = zeros();
  vtype[vma]       = 0b0;
  vtype[vta]       = 0b0;
  vtype[vsew]      = 0b000;
  vtype[vlmul]     = 0b000;
}

// memory access exceptions, defined here for use by the platform model.

type MemoryOpResult('a : Type) = result('a, (physaddr, ExceptionType))

val MemoryOpResult_add_meta : forall ('t : Type). (MemoryOpResult('t), mem_meta) -> MemoryOpResult(('t, mem_meta))
function MemoryOpResult_add_meta(r, m) = match r {
  Ok(v)  => Ok(v, m),
  Err(e) => Err(e)
}

val MemoryOpResult_drop_meta : forall ('t : Type). MemoryOpResult(('t, mem_meta)) -> MemoryOpResult('t)
function MemoryOpResult_drop_meta(r) = match r {
  Ok(v, _m)  => Ok(v),
  Err(e) => Err(e)
}

// Counters and timers are affected by Smcntrpmf (and the forthcoming Sdext extension).

function should_inc_mcycle(priv : Privilege) -> bool =
  mcountinhibit[CY] == 0b0 & counter_priv_filter_bit(mcyclecfg, priv) == 0b0

function should_inc_minstret(priv : Privilege) -> bool =
  mcountinhibit[IR] == 0b0 & counter_priv_filter_bit(minstretcfg, priv) == 0b0

function tick_cycles() -> unit = {
  if   should_inc_mcycle(cur_privilege)
  then mcycle = mcycle + 1
}
