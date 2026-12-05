// =======================================================================================
// This Sail RISC-V architecture model, comprising all files and
// directories except where otherwise noted is subject the BSD
// two-clause license in the LICENSE file.
//
// SPDX-License-Identifier: BSD-2-Clause
// =======================================================================================

// Same reasoning as make_landing_pad_exception. A software-check fault is not
// translation related, so GVA must stay 0 and we build the context with
// make_instr_exception_context which sets excinfo_is_gva to false.
function make_shadow_stack_exception() -> ExceptionContext = make_instr_exception_context(E_Software_Check(), zero_extend(software_check_cause(SWC_SHADOW_STACK_FAULT)))

// *****************************************************************

union clause instruction = SSPUSH : regidx

$[wavedrom "SSPUSH _ rs1 funct3 rd SYSTEM"]
mapping clause encdec = SSPUSH(rs2)
  <-> 0b1100111 @ encdec_reg(rs2) @ 0b00000 @ 0b100 @ 0b00000 @ 0b1110011
  when (rs2 == ra | rs2 == t0) & currentlyEnabled(Ext_Zicfiss) & zicfiss_xSSE(cur_privilege)

// The initial `zicfiss_xSSE` check is redundant with the decoding
// predicate, but is there to match the pseudo-code in the specification.
function clause execute SSPUSH(rs2) = {
  if not(zicfiss_xSSE(cur_privilege)) then return RETIRE_SUCCESS;

  let vaddr_bits = ssp - xlen_bytes;
  let access = Store(ShadowStack);
  let access_info = default_access_info(access);

  let vaddr = transform_effective_address(Virtaddr(vaddr_bits), access_info);
  // "If the virtual address in ssp is not XLEN aligned, then the
  // SSPUSH/C.SSPUSH/SSPOPCHK/C.SSPOPCHK instructions cause a
  // store/AMO access-fault exception."
  //
  // `vmem_write_addr` throws a SAMO_Addr_Align exception,
  // so handle alignment checking here.

  // If xlen is changed dynamically, `ssp` could be misaligned.
  // TODO: get the dynamic xlen here.
  let width = xlen_bytes;
  if not(is_aligned_addr(vaddr, width))
  then return memory_exception(E_SAMO_Access_Fault(), bits_of(vaddr), access_info);

  match vmem_write_addr(vaddr, width, X(rs2), access, access_info, false, false, false) {
    Ok(_)  => { ssp = vaddr_bits;
                csr_write_callback(csr_name_map("ssp"), ssp);
                RETIRE_SUCCESS },
    Err(e) => e,
  }
}

mapping clause assembly = SSPUSH(rs2)
  <-> "sspush" ^ spc() ^ reg_name(rs2)

// *****************************************************************

union clause instruction = C_SSPUSH : unit

$[wavedrom "C.SSPUSH _ _ n[3:1] _ _ C1"]
mapping clause encdec_compressed = C_SSPUSH()
  <-> 0b011 @ 0b0 @ 0b0 @ 0b000 @ 0b1 @ 0b00000 @ 0b01
  when currentlyEnabled(Ext_Zicfiss) & currentlyEnabled(Ext_Zcmop) & zicfiss_xSSE(cur_privilege)

function clause execute C_SSPUSH() =
  ExecuteAs(SSPUSH(ra))

mapping clause assembly = C_SSPUSH()
  <-> "c.sspush" ^ spc() ^ reg_name(encdec_reg(0b00001))

// *****************************************************************

union clause instruction = SSPOPCHK : regidx

$[wavedrom "SSPOPCHK rs1 funct3 rd SYSTEM"]
mapping clause encdec = SSPOPCHK(rs1)
  <-> 0b110011011100  @ encdec_reg(rs1) @ 0b100 @ 0b00000 @ 0b1110011
  when (rs1 == ra | rs1 == t0) & currentlyEnabled(Ext_Zicfiss) & zicfiss_xSSE(cur_privilege)

// The initial `zicfiss_xSSE` check is redundant with the decoding
// predicate, but is there to match the pseudo-code in the specification.
function clause execute SSPOPCHK(rs1) = {
  if not(zicfiss_xSSE(cur_privilege)) then return RETIRE_SUCCESS;

  let access = Load(ShadowStack);
  let access_info = default_access_info(access);

  let ssp_addr = transform_effective_address(Virtaddr(ssp), access_info);

  // See above on checking alignment.
  // TODO: get the dynamic xlen here.
  let width = xlen_bytes;
  if not(is_aligned_addr(ssp_addr, width))
  then return memory_exception(E_SAMO_Access_Fault(), bits_of(ssp_addr), access_info);

  match vmem_read_addr(ssp_addr, width, access, access_info, false, false, false) {
    Ok(data) => {
      if X(rs1) != data then {
        // The read above may have matched a load-data trigger.
        // We drop the match, since SSPOPCHK traps here and never retires.
        clear_recent_mcontrol6_load_data_matches(cur_privilege);
        trap(make_shadow_stack_exception())
      } else {
        ssp = ssp + width;
        csr_write_callback(csr_name_map("ssp"), ssp);
        RETIRE_SUCCESS
      }
    },
    Err(e) => e,
  };
}

mapping clause assembly = SSPOPCHK(rs1)
  <-> "sspopchk" ^ spc() ^ reg_name(rs1)

// *****************************************************************

union clause instruction = C_SSPOPCHK : unit

$[wavedrom "C.SSPOPCHK _ _ n[3:1] _ _ C1"]
mapping clause encdec_compressed = C_SSPOPCHK()
  <-> 0b011 @ 0b0 @ 0b0 @ 0b010 @ 0b1 @ 0b00000 @ 0b01
  when currentlyEnabled(Ext_Zicfiss) & currentlyEnabled(Ext_Zcmop) & zicfiss_xSSE(cur_privilege)

function clause execute C_SSPOPCHK() =
  ExecuteAs(SSPOPCHK(t0))

mapping clause assembly = C_SSPOPCHK()
  <-> "c.sspopchk" ^ spc() ^ reg_name(encdec_reg(0b00101))

// *****************************************************************
union clause instruction = SSRDP : regidx

$[wavedrom "SSRDP _ funct3 dst SYSTEM"]
mapping clause encdec = SSRDP(rd)
  <-> 0b110011011100 @ 0b00000 @ 0b100 @ encdec_reg(rd) @ 0b1110011
  when currentlyEnabled(Ext_Zicfiss) & zicfiss_xSSE(cur_privilege)

function clause execute SSRDP(rd) = {
  if zicfiss_xSSE(cur_privilege)
  then X(rd) = ssp
  else X(rd) = zeros();

  RETIRE_SUCCESS
}

mapping clause assembly = SSRDP(rd)
  <-> "ssrdp" ^ spc() ^ reg_name(rd)

// *****************************************************************

union clause instruction = SSAMOSWAP : (bool, bool, regidx, regidx, word_width, regidx)

// This instruction decoding is not in the Zimop encoding space
// and is not predicated by xSSE.
$[wavedrom "SSAMOSWAP _ _ src addr funct3 dest AMO"]
mapping clause encdec = SSAMOSWAP(aq, rl, rs2, rs1, width, rd)
  <-> 0b01001 @ bool_bit(aq) @ bool_bit(rl) @ encdec_reg(rs2) @ encdec_reg(rs1) @ 0b0 @ width_enc(width) @ encdec_reg(rd) @ 0b0101111
  when (width == 4 | (xlen == 64 & width == 8)) & currentlyEnabled(Ext_Zicfiss)

// This instruction is not predicated by `xSSE`.
function clause execute SSAMOSWAP(aq, rl, rs2, rs1, width, rd) = {
  match cur_privilege {
    Machine           => if not(currentlyEnabled(Ext_S))
                         then return Illegal_Instruction(),
    Supervisor        => if menvcfg[SSE] == 0b0
                         then return Illegal_Instruction(),
    User              => if not(currentlyEnabled(Ext_S)) | read_senvcfg()[SSE] == 0b0
                         then return Illegal_Instruction(),
    VirtualSupervisor => if menvcfg[SSE] == 0b0
                         then return Illegal_Instruction()
                         else if read_henvcfg()[SSE] == 0b0
                         then return Virtual_Instruction(),
    VirtualUser       => if menvcfg[SSE] == 0b0
                         then return Illegal_Instruction()
                         else if read_senvcfg()[SSE] == 0b0
                         then return Virtual_Instruction(),
  };

  let access = Atomic(AMOSWAP, aq, rl, ShadowStack, ShadowStack);
  let access_info = default_access_info(access);
  let eff_priv = access_info.eff_privilege;

  let vaddr : virtaddr = match get_transformed_data_addr(rs1, zeros(), access, access_info, width) {
    Ext_DataAddr_Error(e)  => return Ext_DataAddr_Check_Failure(e),
    Ext_DataAddr_OK(vaddr) => vaddr,
  };

  // See `zaamo_insts.sail` for an explanation of the current implementation of
  // trigger handling for AMOs.
  match match_memory_trigger_before(cur_privilege, TriggerAddress(TriggerAddress_AMO, bits_of(vaddr), width), access_is_gva(access_info)) {
    Some(pti) => return PendingTrigger(pti),
    None()    => (),
  };

  // "The same exception options [as AMOs in the A extension] apply if
  // the address is not naturally aligned."
  if not(is_aligned_addr(vaddr, width)) then {
    // Check if the model is configured to raise an exception based on
    // the misaligned virtual address.
    match plat_misaligned_exception(access, false, false) {
      Some(AccessFault)        => return memory_exception(E_SAMO_Access_Fault(), bits_of(vaddr), access_info),
      Some(AlignmentException) => return memory_exception(E_SAMO_Addr_Align(), bits_of(vaddr), access_info),
      // No exception yet, but we may still get one based on the
      // physical address after address translation and checking PMAs.
      None()                   => (),
    };
  };

  let (paddr, pbmt) : (physaddr, page_based_mem_type) = match translateAddr(vaddr, access, eff_priv) {
    Ok(addr, pbmt, _) => (addr, pbmt),
    Err(e, _)   => return trap(e),
  };

  // The `aq` and `rl` flags follow the AMO model in Zaamo: "Just as
  // for AMOs in the A extension, SSAMOSWAP.W/D optionally provides
  // release consistency semantics, using the aq and rl bits, to help
  // implement multiprocessor synchronization."

  let 'width = width;
  let mem_val : bits(8 * 'width) = match mem_write_ea(paddr, width, eff_priv, access, pbmt, aq & rl, rl, true) {
    Err(exc_addr, e) => {
      // AMOs should not get split.
      assert(exc_addr == paddr);
      let exc_vaddr = exception_vaddr(access_info, vaddr, paddr, exc_addr);
      return memory_exception(e, exc_vaddr, access_info)
    },
    Ok(_) => match mem_read(access, pbmt, eff_priv, paddr, width, aq, aq & rl, true) {
      Err(exc_addr, e) => {
        // AMOs should not get split.
        assert(exc_addr == paddr);
        let exc_vaddr = exception_vaddr(access_info, vaddr, paddr, exc_addr);
        return memory_exception(e, exc_vaddr, access_info)
      },
      Ok(v)  => v,
    },
  };

  // This constraint is ensured by the instruction decode clause.
  assert('width == 4 | (xlen == 64 & width == 8));

  // Sequence the read of `rs2` after the call to `mem_write_ea` with the effective address.
  // See https://github.com/riscv/sail-riscv/issues/1761.
  let write_val : bits(8 * 'width) = X(rs2)['width * 8 - 1 .. 0];
  match mem_write_value(paddr, width, write_val, eff_priv, access, pbmt, aq & rl, rl, true) {
    Ok(true)  => X(rd) = sign_extend(mem_val),
    Ok(false) => internal_error(__FILE__, __LINE__, "AMOSWAP_SS got false from mem_write_value"),
    Err(exc_addr, e) => {
      // AMOs should not get split.
      assert(exc_addr == paddr);
      let exc_vaddr = exception_vaddr(access_info, vaddr, paddr, exc_addr);
      return memory_exception(e, exc_vaddr, access_info)
    },
  };

  // See `zaamo_insts.sail` for an explanation of the current implementation of
  // trigger handling for AMOs.
  match_memory_trigger_after(cur_privilege, TriggerAMOData(bits_of(vaddr), mem_val, write_val, width), access_is_gva(access_info));

  RETIRE_SUCCESS
}

mapping clause assembly = SSAMOSWAP(aq, rl, rs2, rs1, width, rd)
  <-> "ssamoswap." ^ width_mnemonic(width) ^ maybe_aqrl(aq, rl) ^ spc() ^ reg_name(rd) ^ sep() ^ reg_name(rs2) ^ sep() ^ "(" ^ opt_spc() ^ reg_name(rs1) ^ opt_spc() ^ ")"
  when width == 4 | width == 8
