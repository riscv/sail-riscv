// =======================================================================================
// This Sail RISC-V architecture model, comprising all files and
// directories except where otherwise noted is subject the BSD
// two-clause license in the LICENSE file.
//
// SPDX-License-Identifier: BSD-2-Clause
// =======================================================================================

// Platform-specific configuration parameters.

// Whether the `misa` CSR is implemented
let plat_implements_misa : bool = config base.misa.implemented
// Whether non-standard extensions are present.
let plat_has_non_standard_extensions : bool = config base.misa.has_non_standard_extensions

// Configuration for `mcountinhibit`.
let plat_have_mcountinhibit : bool = config base.mcountinhibit.supported
let plat_mcountinhibit_writable_bits : bits(32) = config base.mcountinhibit.writable_bits

// Trap vector mode.
let plat_mtvec_direct_mode_supported : bool = config base.mtvec.direct.supported
let plat_mtvec_vectored_mode_supported : bool = config base.mtvec.vectored.supported

let plat_stvec_direct_mode_supported : bool = config base.stvec.direct.supported
let plat_stvec_vectored_mode_supported : bool = config base.stvec.vectored.supported

let plat_vstvec_direct_mode_supported : bool = config base.vstvec.direct.supported
let plat_vstvec_vectored_mode_supported : bool = config base.vstvec.vectored.supported

// Trap vector alignment.
type tvec_alignment = range(2, 24)
let plat_mtvec_direct_base_alignment_exp   : tvec_alignment = config base.mtvec.direct.base_alignment
let plat_mtvec_vectored_base_alignment_exp : tvec_alignment = config base.mtvec.vectored.base_alignment
let plat_stvec_vectored_base_alignment_exp : tvec_alignment = config base.stvec.vectored.base_alignment
let plat_vstvec_vectored_base_alignment_exp : tvec_alignment = config base.vstvec.vectored.base_alignment

// Delegatable bits of `medeleg` and `mideleg`.
let plat_medeleg_delegatable_bits : bits(64) = config base.medeleg.delegatable_bits
let plat_mideleg_delegatable_bits : xlenbits = config base.mideleg.delegatable_bits

// Read-only-one bits of `mideleg`, i.e. interrupts that are always delegated.
let plat_mideleg_read_only_one_bits : xlenbits = config base.mideleg.read_only_one_bits

// Whether hedeleg[0] (the bit corresponding to instruction address misaligned exceptions)
// is writable.
let plat_hedeleg_zero_writable : bool = config extensions.H.hedeleg_zero_writable

// Cache block size is 2^cache_block_size_exp. Max is `max_mem_access` (4096)
// because this model performs `cbo.zero` with a single write, and the behaviour
// with cache blocks larger than a page is not clearly defined.
let plat_cache_block_size_exp : range(0, 12) = config platform.cache_block_size_exp

// Reservation set size is 2^reservation_set_size_exp.
//
// The reservation set must lie completely within a 4KiB page on systems with
// page-based virtual memory and the "A" extension.  Although reservation sets could
// theoretically be larger on non-MMU systems, the probability of a successful LR/SC
// increases if contended synchronization variables are placed in different
// reservation sets, and practical systems will hence constrain the reservation set
// size for performance reasons.  This motivates constraining the maximum to
// `max_mem_access` (4096) because larger sizes are unrealistic.
// Reservation sets are also naturally aligned. Reservation sets need to subsume
// their LR operands (4 bytes for LR.W, 8 bytes for LR.D).
let plat_reservation_set_size_exp : range(2, 12) = config platform.reservation.reservation_set_size_exp

// Whether xRET clears any outstanding LR reservation.
let plat_reservation_invalidate_on_xret : bool = config platform.reservation.invalidate_on_xret

// The following reservation options are used for reservation state
// management by the external harness; they are not used within the Sail code.
// They appear here so that their names and types are reflected in the config schema.
let plat_reservation_require_exact_addr_match : bool = config platform.reservation.require_exact_reservation_addr
let plat_reservation_invalidate_on_same_hart_store : bool = config platform.reservation.invalidate_on_same_hart_store

// The exceptions that a misaligned access could generate.  For
// example, a misaligned LR/SC always raises an exception.
enum misaligned_exception = { AccessFault, AlignmentException }
mapping misaligned_exception_str : misaligned_exception <-> string = {
  AccessFault        <-> "AccessFault",
  AlignmentException <-> "AlignmentException",
}
overload to_str = {misaligned_exception_str}

function optional_misaligned_exception_str(opt_e : option(misaligned_exception)) -> string =
  match opt_e {
    None()  => "NoFault",
    Some(e) => misaligned_exception_str(e),
  }
overload to_str = {optional_misaligned_exception_str}

function misaligned_exception_is_access_fault(e : option(misaligned_exception)) -> bool =
  match e {
    Some(AccessFault) => true,
    _                 => false,
  }

// Some misaligned accesses could proceed or generate exceptions.
// When used in the global (pre-address translation) configuration,
// `None` indicates that the handling is deferred to the underlying
// PMA (if any).
struct GlobalMisalignedExceptions = {
  load_store : option(misaligned_exception),
  vector     : option(misaligned_exception),
  amo        : option(misaligned_exception),
  lrsc       : option(misaligned_exception),
}

// The handling of misaligned accesses before address translation.
let plat_misaligned_access : GlobalMisalignedExceptions = config memory.misaligned.exceptions

// Legal configurations for a CSR bit
enum CSRBitConfig = {
  CSRBit_Writable,
  CSRBit_ReadOnlyZero,
  CSRBit_ReadOnlyOne,
}

// Bits for features that are not enabled are always read-only zero.
function legalize_csr_bit(c : CSRBitConfig, feature_enabled : bool, v : bits(1)) -> bits(1) =
  if not(feature_enabled) then 0b0
  else match c {
    CSRBit_ReadOnlyZero => 0b0,
    CSRBit_ReadOnlyOne  => 0b1,
    CSRBit_Writable     => v,
  }

// Stateen
let mstateen0_se0     : CSRBitConfig = config extensions.Stateen.mstateen0.SE0
let mstateen0_envcfg  : CSRBitConfig = config extensions.Stateen.mstateen0.ENVCFG
let mstateen0_csrind  : CSRBitConfig = config extensions.Stateen.mstateen0.CSRIND
let mstateen0_context : CSRBitConfig = config extensions.Stateen.mstateen0.CONTEXT
let mstateen0_p1p13   : CSRBitConfig = config extensions.Stateen.mstateen0.P1P13
let mstateen0_srmcfg  : CSRBitConfig = config extensions.Stateen.mstateen0.SRMCFG
let mstateen0_fcsr    : CSRBitConfig = config extensions.Stateen.mstateen0.FCSR
let mstateen0_c       : CSRBitConfig = config extensions.Stateen.mstateen0.C

let mstateen1_se1     : CSRBitConfig = config extensions.Stateen.mstateen1.SE1
let mstateen2_se2     : CSRBitConfig = config extensions.Stateen.mstateen2.SE2
let mstateen3_se3     : CSRBitConfig = config extensions.Stateen.mstateen3.SE3

let hstateen0_envcfg  : CSRBitConfig = config extensions.Stateen.hstateen0.ENVCFG
let hstateen0_csrind  : CSRBitConfig = config extensions.Stateen.hstateen0.CSRIND
let hstateen0_context : CSRBitConfig = config extensions.Stateen.hstateen0.CONTEXT
let hstateen0_fcsr    : CSRBitConfig = config extensions.Stateen.hstateen0.FCSR
let hstateen0_c       : CSRBitConfig = config extensions.Stateen.hstateen0.C

let sstateen0_fcsr    : CSRBitConfig = config extensions.Stateen.sstateen0.FCSR
let sstateen0_c       : CSRBitConfig = config extensions.Stateen.sstateen0.C

// Legal values for FS and VS.  This is an enumeration to avoid lists.
enum ExtContextPolicy = {
  ExtContext_Off,        // The extension is always off.
  ExtContext_TwoState,   // Legal values are Off and Dirty.
  ExtContext_FourState,  // Legal values are Off, Initial, Clean and Dirty.
}

let plat_mstatus_legal_fs : ExtContextPolicy = config base.mstatus.fs_legal_states
let plat_mstatus_legal_vs : ExtContextPolicy = config base.mstatus.vs_legal_states

// Width of performance counters
type plat_hpmcounter_width_bits : Int = config base.hpmcounter_width_bits
constraint 1 <= plat_hpmcounter_width_bits <= 64
let plat_hpmcounter_width_bits = sizeof(plat_hpmcounter_width_bits)

// Width of `mhpmevent` CSRs.
type plat_hpmevent_width_bits : Int = config base.hpmevent_width_bits
constraint 1 <= plat_hpmevent_width_bits <= 64
let plat_hpmevent_width_bits = sizeof(plat_hpmevent_width_bits)

// Whether a `mhpmcounter` increments if the event it is counting was
// generated during a write to its corresponding `mhpmevent` CSR.
let plat_hpmcounter_increments_in_self_hpmevent_write : bool = config base.hpmcounter_increments_in_self_hpmevent_write

// Legal values for the WARL `CBIE` field of `menvcfg`, `senvcfg` and
// `henvcfg`.  This is an enumeration to avoid lists: 0b00 is always legal,
// and each case states which of the other encodings are also supported.
enum AllowedCBIE = {
  CBIE_None,               // Only 0b00, i.e. `CBO.INVAL` raises an illegal-instruction exception.
  CBIE_AllowFlush,         // 0b00 and 0b01, i.e. `CBO.INVAL` can perform exec.flush.
  CBIE_AllowInval,         // 0b00 and 0b11, i.e. `CBO.INVAL` can perform exec.inval.
  CBIE_AllowFlushAndInval, // 0b00, 0b01 and 0b11, i.e. `CBO.INVAL` can perform either.
}

let menvcfg_legal_cbie : AllowedCBIE = config base.envcfg.menvcfg_legal_cbie
let senvcfg_legal_cbie : AllowedCBIE = config base.envcfg.senvcfg_legal_cbie
let henvcfg_legal_cbie : AllowedCBIE = config base.envcfg.henvcfg_legal_cbie

// Location of clock-interface, which should match with the spec in the DTB
let plat_have_clint : bool = config platform.clint.supported
let plat_clint_base : physaddrbits = to_bits_checked(config platform.clint.base : int)
let plat_clint_size : physaddrbits = to_bits_checked(config platform.clint.size : int)

// Simple Interrupt Generator. See docs/SimpleInterruptGenerator.md for details.
let plat_have_sig : bool = config platform.simple_interrupt_generator.supported
let plat_sig_base : physaddrbits = to_bits_checked(config platform.simple_interrupt_generator.base : int)
let plat_sig_size : physaddrbits = zero_extend(0x20)

// The configuration for reporting invalid physical addresses in xtval.
let plat_invalid_physical_address : option(xlenbits) = config memory.invalid_physical_address

let plat_insns_per_tick : nat1 = config platform.instructions_per_tick

// Whether WFI is available to User mode.
let plat_wfi_available_to_usermode : bool = config platform.wfi_available_to_user_mode

// Whether WFI traps when TW is set.
let plat_wfi_always_illegal_when_tw_set : bool = config platform.wfi_always_illegal_when_tw_set

// Whether WFI traps when VTW is set in VS-mode.
let plat_wfi_always_virtual_when_vtw_set : bool = config platform.wfi_always_virtual_when_vtw_set

// Maximum increment in the time CSR to wait for wait instructions.  This is not
// used within the model but instead configures the external C++ harness.
let max_wait_time : nat = config platform.max_time_to_wait

// Supported interrupts
let plat_has_msi : bool = config platform.interrupts.machine.software.supported
let plat_has_mti : bool = config platform.interrupts.machine.timer.supported
let plat_has_mei : bool = config platform.interrupts.machine.external.supported
let plat_has_ssi : bool = config extensions.S.interrupts.software.supported
let plat_has_sti : bool = config extensions.S.interrupts.timer.supported
let plat_has_sei : bool = config extensions.S.interrupts.external.supported

// which exceptions write information into `xtval`
let illegal_instruction_writes_xtval : bool = config base.xtval_nonzero.illegal_instruction
let virtual_instruction_writes_xtval : bool = config base.xtval_nonzero.virtual_instruction
let software_breakpoint_writes_xtval : bool = config base.xtval_nonzero.software_breakpoint
let hardware_breakpoint_writes_xtval : bool = config base.xtval_nonzero.hardware_breakpoint
let misaligned_load_writes_xtval : bool = config base.xtval_nonzero.load_address_misaligned
let load_access_fault_writes_xtval : bool = config base.xtval_nonzero.load_access_fault
let load_page_fault_writes_xtval : bool = config base.xtval_nonzero.load_page_fault
let load_guest_page_fault_writes_xtval : bool = config base.xtval_nonzero.load_guest_page_fault
let misaligned_samo_writes_xtval : bool = config base.xtval_nonzero.samo_address_misaligned
let samo_access_fault_writes_xtval : bool = config base.xtval_nonzero.samo_access_fault
let samo_page_fault_writes_xtval : bool = config base.xtval_nonzero.samo_page_fault
let samo_guest_page_fault_writes_xtval : bool = config base.xtval_nonzero.samo_guest_page_fault
let misaligned_fetch_writes_xtval : bool = config base.xtval_nonzero.fetch_address_misaligned
let fetch_access_fault_writes_xtval : bool = config base.xtval_nonzero.fetch_access_fault
let fetch_page_fault_writes_xtval : bool = config base.xtval_nonzero.fetch_page_fault
let fetch_guest_page_fault_writes_xtval : bool = config base.xtval_nonzero.fetch_guest_page_fault
let software_check_exception_writes_xtval : bool = config base.xtval_nonzero.software_check
let hardware_error_exception_writes_xtval : bool = config base.xtval_nonzero.hardware_error
let reserved_exceptions_write_xtval : bool = config base.xtval_nonzero.reserved_exceptions

// "If the hardware platform specifies that no exceptions set mtval to a nonzero value, then mtval is read-only zero."
function mtval_is_readonly_zero() -> bool =
  not(illegal_instruction_writes_xtval | virtual_instruction_writes_xtval | software_breakpoint_writes_xtval | hardware_breakpoint_writes_xtval |
      misaligned_load_writes_xtval | load_access_fault_writes_xtval | load_page_fault_writes_xtval | load_guest_page_fault_writes_xtval |
      misaligned_samo_writes_xtval | samo_access_fault_writes_xtval | samo_page_fault_writes_xtval | samo_guest_page_fault_writes_xtval |
      misaligned_fetch_writes_xtval | fetch_access_fault_writes_xtval | fetch_page_fault_writes_xtval | fetch_guest_page_fault_writes_xtval |
      software_check_exception_writes_xtval | hardware_error_exception_writes_xtval | reserved_exceptions_write_xtval)

// Sdtrig configuration

let sdtrig_max_chain_limit : nat = config extensions.Sdtrig.mcontrol6.max_chain_length

// Sdtrig context CSRs
let sdtrig_has_mcontext : bool = config extensions.Sdtrig.mcontext.supported
let sdtrig_has_hcontext : bool = config extensions.Sdtrig.hcontext.supported
let sdtrig_has_scontext : bool = config extensions.Sdtrig.scontext.supported
let sdtrig_has_textra   : bool = config extensions.Sdtrig.textra.supported

// The maximum number of triggers that can be configured.  This is
// primarily used to restrict the representation of indices in the
// configuration to small integers, as opposed to using natural
// numbers.  If you are changing this value, please also update
// the comment in `config.json.in` specifying the maximum value
// for `extensions.Sdtrig.num_triggers`.
type max_num_triggers : Int = 128
let max_num_triggers = sizeof(max_num_triggers)
type config_trigger_index = range(0, max_num_triggers - 1)

type num_triggers : Int = config extensions.Sdtrig.num_triggers
// The number of bits to index the triggers needs to fit into `tselect`,
// but for practical reasons is constrained to be much smaller.
constraint 0 <= num_triggers <= max_num_triggers
let num_triggers = sizeof(num_triggers)

enum Sdtrig_breakpoint_reentrancy = {
  Use_tcontrol,
  Use_interrupt_enables,
  No_reentrancy_support,
}
let sdtrig_breakpoint_reentrancy : Sdtrig_breakpoint_reentrancy = config extensions.Sdtrig.breakpoint_reentrancy

// tcontrol only exists for tcontrol-based reentrancy
let sdtrig_has_tcontrol : bool = config extensions.Sdtrig.tcontrol.supported

// Define the policy for handling reserved behaviors.

enum AmocasOddRegisterReservedBehavior = {
  AMOCAS_Fatal,
  AMOCAS_Illegal,
}

enum FcsrRmReservedBehavior = {
  Fcsr_RM_Fatal,
  Fcsr_RM_Illegal,
}

enum PmpWriteOnlyReservedBehavior = {
  PMP_Fatal,
  PMP_ClearPermissions,
  PMP_Ignore,
}

enum XenvcfgCbieReservedBehavior = {
  Xenvcfg_Fatal,
  Xenvcfg_ClearPermissions,
  Xenvcfg_Ignore,
}

enum XtvecModeReservedBehavior = {
  Xtvec_Fatal,
  Xtvec_Ignore,
}

// WARL policy for an unsupported privilege encoding (i.e. a reserved encoding or an encoding for a privilege that the hart does not implement) written to `mstatus.MPP`.
enum IllegalPrivilegeReservedBehavior = {
  IllegalPriv_Lowest,  // Map to the least-privileged implemented mode.
  IllegalPriv_Ignore,  // Keep the previous field value if it is still legal.
}

enum RV32ZdinxOddRegisterReservedBehavior = {
  Zdinx_Fatal,
  Zdinx_Illegal,
}

enum IllegalVtypeReservedBehavior = {
  IllegalVtype_SetVill,
  IllegalVtype_Illegal,
  IllegalVtype_Fatal,
}

enum OOBVstartReservedBehavior = {
  Vstart_Illegal,
  Vstart_Ignore,
}

let amocas_odd_register_reserved_behavior : AmocasOddRegisterReservedBehavior = config base.reserved_behavior.amocas_odd_register
let fcsr_rm_reserved_behavior : FcsrRmReservedBehavior = config base.reserved_behavior.fcsr_rm
let pmp_write_only_reserved_behavior : PmpWriteOnlyReservedBehavior = config base.reserved_behavior.pmpcfg_write_only
let xenvcfg_cbie_reserved_behavior : XenvcfgCbieReservedBehavior = config base.reserved_behavior.xenvcfg_cbie
let xtvec_mode_reserved_behavior : XtvecModeReservedBehavior = config base.reserved_behavior.xtvec_mode
let illegal_privilege_reserved_behavior : IllegalPrivilegeReservedBehavior = config base.reserved_behavior.illegal_privilege
let rv32zdinx_odd_register_reserved_behavior : RV32ZdinxOddRegisterReservedBehavior = config base.reserved_behavior.rv32zdinx_odd_register
let illegal_vtype_reserved_behavior : IllegalVtypeReservedBehavior = config extensions.V.reserved_behavior.illegal_vtype
let vstart_reserved_behavior : OOBVstartReservedBehavior = config extensions.V.reserved_behavior.vstart_out_of_bounds

enum FflagsDirtyPolicy = {
  // Only set dirty bits when required (fflags value changes).
  Fflags_Dirty_Precise,
  // Set dirty bits when an instruction would set a new fflag (even if it was already set).
  Fflags_Dirty_Flag,
  // Set dirty bits when an instruction is executed that *could* set an fflag.
  Fflags_Dirty_Instruction,
}

let fflags_dirty_policy : FflagsDirtyPolicy = config extensions.F.fflags_dirty_policy
