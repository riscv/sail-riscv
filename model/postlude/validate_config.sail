// =======================================================================================
// This Sail RISC-V architecture model, comprising all files and
// directories except where otherwise noted is subject the BSD
// two-clause license in the LICENSE file.
//
// SPDX-License-Identifier: BSD-2-Clause
// =======================================================================================

private function check_privs() -> bool = {
  if (config extensions.S.supported : bool) & not(config extensions.U.supported : bool)
  then {
    print_endline("User mode (U) should be enabled if supervisor mode (S) is enabled.");
    return false;
  };
  true
}

private function check_tvecs() -> bool = {
  var valid : bool = true;

  if not(config base.mtvec.direct.supported : bool) & not(config base.mtvec.vectored.supported : bool) then {
    valid = false;
    print_endline("`mtvec` specifies neither `direct` or `vectored` is supported; one of the modes must be supported.");
  };

  if (config extensions.S.supported : bool) & not(config base.stvec.direct.supported : bool) & not(config base.stvec.vectored.supported : bool) then {
    valid = false;
    print_endline("`stvec` specifies neither `direct` or `vectored` is supported; one of the modes must be supported.");
  };

  if (config extensions.H.supported : bool) & not(config base.vstvec.direct.supported : bool) & not(config base.vstvec.vectored.supported : bool) then {
    valid = false;
    print_endline("`vstvec` specifies neither `direct` or `vectored` is supported; one of the modes must be supported.");
  };

  valid
}

private function require_Sv32(ext_name : string) -> bool = {
  if not(config extensions.Sv32.supported : bool) then {
    print_endline("The " ^ ext_name ^ " extension is enabled but Sv32 is disabled: " ^ ext_name ^ " depends on Sv32 on RV32.");
    return false;
  };
  true
}


private function check_mutable_misa_for_extension(ext : string, mutable_ext_misa : bool) -> bool = {
  if mutable_ext_misa then {
    print_endline("`base.misa.implemented` is set to false, but `extensions." ^ ext ^ ".mutable_misa` is set to true; `mutable_misa` for an extension cannot be set if `misa` is not implemented.");
    return false;
  };
  true
}

private function check_mutable_misa() -> bool = {
  var valid : bool = true;

  if not(config base.misa.implemented : bool) then {
    valid = valid & check_mutable_misa_for_extension("A", (config extensions.A.mutable_misa : bool));
    valid = valid & check_mutable_misa_for_extension("B", (config extensions.B.mutable_misa : bool));
    valid = valid & check_mutable_misa_for_extension("C", (config extensions.C.mutable_misa : bool));
    valid = valid & check_mutable_misa_for_extension("D", (config extensions.D.mutable_misa : bool));
    valid = valid & check_mutable_misa_for_extension("F", (config extensions.F.mutable_misa : bool));
    valid = valid & check_mutable_misa_for_extension("H", (config extensions.H.mutable_misa : bool));
    valid = valid & check_mutable_misa_for_extension("M", (config extensions.M.mutable_misa : bool));
    valid = valid & check_mutable_misa_for_extension("S", (config extensions.S.mutable_misa : bool));
    valid = valid & check_mutable_misa_for_extension("U", (config extensions.U.mutable_misa : bool));
    valid = valid & check_mutable_misa_for_extension("V", (config extensions.V.mutable_misa : bool));

    return valid
  };

  if (config extensions.F.mutable_misa : bool) &
     ((hartSupports(Ext_D) & not(config extensions.D.mutable_misa : bool)) |
      (hartSupports(Ext_V) & not(config extensions.V.mutable_misa : bool)))
  then {
    valid = false;
    print_endline("`extensions.F.mutable_misa` is true but `extensions.D.mutable_misa` and/or `extensions.V.mutable_misa` is false: mutable F requires mutable D and V when they are supported.");
  };
  if (config extensions.D.mutable_misa : bool) & hartSupports(Ext_V) & not(config extensions.V.mutable_misa : bool)
  then {
    valid = false;
    print_endline("`extensions.D.mutable_misa` is true but `extensions.V.mutable_misa` is false: mutable D requires mutable V if V is supported.");
  };
  if (config extensions.U.mutable_misa : bool) &
     (((config extensions.S.supported : bool) & not(config extensions.S.mutable_misa : bool)) |
      ((config extensions.H.supported : bool) & not(config extensions.H.mutable_misa : bool)))
  then {
    valid = false;
    print_endline("`extensions.U.mutable_misa` is true but `extensions.S.mutable_misa` and/or `extensions.H.mutable_misa` is false: mutable U requires mutable S and H when they are supported.");
  };
  if (config extensions.S.mutable_misa : bool) & (config extensions.H.supported : bool) & not(config extensions.H.mutable_misa : bool)
  then {
    valid = false;
    print_endline("`extensions.S.mutable_misa` is true but `extensions.H.mutable_misa` is false: mutable S requires mutable H if H is supported.");
  };

  valid
}

private function require_Sv39(ext_name : string) -> bool = {
  if not(config extensions.Sv39.supported : bool) then {
    print_endline("The " ^ ext_name ^ " extension is enabled but Sv39 is disabled: " ^ ext_name ^ " depends on Sv39 on RV64.");
    return false;
  };
  true
}

private function check_sha_dependency(name : string, supported : bool) -> bool = {
  if not(supported) then {
    print_endline("The Sha extension is enabled but " ^ name ^ " is disabled: supporting Sha requires " ^ name ^ ".");
    return false;
  };
  true
}

private function check_shgatpa_mode(sv_name : string, satp_supported : bool, hgatp_supported : bool) -> bool = {
  if satp_supported & not(hgatp_supported) then {
    print_endline("The Shgatpa extension is enabled and " ^ sv_name ^ " is supported in `satp`, but the matching " ^ sv_name ^ "x4 mode is disabled (under `extensions.H.hgatp_modes`).");
    return false;
  };
  true
}

private function check_shvsatpa_mode(sv_name : string, satp_supported : bool, vsatp_supported : bool) -> bool = {
  if satp_supported & not(vsatp_supported) then {
    print_endline("The Shvsatpa extension is enabled and " ^ sv_name ^ " is supported in `satp`, but " ^ sv_name ^ " is disabled in `vsatp` (under `extensions.H.vsatp_modes`).");
    return false;
  };
  true
}

private function require_virtual_memory(ext_name : string) -> bool = {
  if xlen == 32 then return require_Sv32(ext_name);

  assert(xlen == 64);
  require_Sv39(ext_name)
}

// This logic will need to change once MXL/SXL/UXL can differ.
private function check_mmu_config() -> bool = {
  var valid : bool = true;
  if xlen == 64 then {
    if not(config extensions.S.supported : bool) & ((config extensions.Sv57.supported : bool) | (config extensions.Sv48.supported : bool) | (config extensions.Sv39.supported : bool))
    then {
      valid = false;
      print_endline("Supervisor mode (S) disabled but one of (Sv57, Sv48, Sv39) is enabled: cannot support address translation without supervisor mode.");
    };
    // satp.MODE is WARL, so at least one mode has to be supported or no write
    // to satp can ever take effect.
    if (config extensions.S.supported : bool) &
      not((config extensions.Svbare.supported : bool) | (config extensions.Sv39.supported : bool) | (config extensions.Sv48.supported : bool) | (config extensions.Sv57.supported : bool))
    then {
      valid = false;
      print_endline("Supervisor mode (S) is enabled but no `satp` mode is supported for RV64: enable Svbare or one of (Sv39, Sv48, Sv57).");
    };
    if (config extensions.Sv57.supported : bool) & not(config extensions.Sv48.supported : bool)
    then {
      valid = false;
      print_endline("Sv57 is enabled but Sv48 is disabled: supporting Sv57 requires supporting Sv48.");
    };
    if (config extensions.Sv48.supported : bool) & not(config extensions.Sv39.supported : bool)
    then {
      valid = false;
      print_endline("Sv48 is enabled but Sv39 is disabled: supporting Sv48 requires supporting Sv39.");
    };
    if (config extensions.Sv32.supported : bool)
    then {
      valid = false;
      print_endline("Sv32 is enabled: Sv32 is not supported on RV64.");
    };
    // The spec states this ordering for the modes an implementation supports,
    // but does not say explicitly whether it also applies to `vsatp`. Mirror
    // the `satp` rule, so a guest cannot be left without the smaller modes.
    if (config extensions.H.supported : bool) then {
      if sys_vsatp_sv57_supported & not(sys_vsatp_sv48_supported)
      then {
        valid = false;
        print_endline("Sv57 is enabled for `vsatp` but Sv48 is disabled: supporting Sv57 requires supporting Sv48.");
      };
      if sys_vsatp_sv48_supported & not(sys_vsatp_sv39_supported)
      then {
        valid = false;
        print_endline("Sv48 is enabled for `vsatp` but Sv39 is disabled: supporting Sv48 requires supporting Sv39.");
      };
      // NOTE: Sv32 for `vsatp` needs VSXLEN=32, which needs a writable
      // `hstatus.VSXL`. Revisit this if RV32 guests on RV64 are supported.
      if sys_vsatp_sv32_supported
      then {
        valid = false;
        print_endline("Sv32 is enabled for `vsatp`: Sv32 is not currently supported on RV64.");
      };
    };
  } else {
    assert(xlen == 32);
    if not(config extensions.S.supported : bool) & (config extensions.Sv32.supported : bool)
    then {
      valid = false;
      print_endline("Supervisor mode (S) is disabled but Sv32 is enabled: cannot support address translation without supervisor mode.");
    };
    if (config extensions.S.supported : bool) & not((config extensions.Svbare.supported : bool) | (config extensions.Sv32.supported : bool))
    then {
      valid = false;
      print_endline("Supervisor mode (S) is enabled but no `satp` mode is supported for RV32: enable Svbare or Sv32.");
    };
    if (config extensions.Sv39.supported : bool) | (config extensions.Sv48.supported : bool) |  (config extensions.Sv57.supported : bool)
    then {
      valid = false;
      print_endline("One or more of Sv39/Sv48/Sv57 is enabled: these are not supported on RV32.");
    };
    if (config extensions.H.supported : bool) &
       (sys_vsatp_sv39_supported | sys_vsatp_sv48_supported | sys_vsatp_sv57_supported)
    then {
      valid = false;
      print_endline("One or more of Sv39/Sv48/Sv57 is enabled for `vsatp`: these are not supported on RV32.");
    };
  };

  if (config extensions.Svrsw60t59b.supported : bool) then {
    if xlen == 32 then {
      valid = false;
      print_endline("The Svrsw60t59b extension is enabled: Svrsw60t59b is not supported on RV32");
    } else {
      valid = valid & require_Sv39("Svrsw60t59b");
    }
  };

  if (config extensions.Ssccptr.supported : bool)
  then valid = valid & require_virtual_memory("Ssccptr");

  if (config extensions.Svade.supported : bool)
  then valid = valid & require_virtual_memory("Svade");

  if (config extensions.Svadu.supported : bool)
  then valid = valid & require_virtual_memory("Svadu");

  if (config extensions.Svpbmt.supported : bool) then {
    if xlen == 32 then {
      valid = false;
      print_endline("The Svpbmt extension is enabled: Svpbmt is not supported on RV32");
    } else {
      valid = valid & require_Sv39("Svpbmt");
    }
  };

  if (config extensions.Svnapot.supported : bool) then {
    if xlen == 32 then {
      valid = false;
      print_endline("The Svnapot extension is enabled: Svnapot is not supported on RV32");
    } else {
      valid = valid & require_Sv39("Svnapot");
    }
  };

  if (config extensions.Svukte.supported : bool) then {
    if xlen == 32 then {
      valid = false;
      print_endline("The Svukte extension is enabled: Svukte is not supported on RV32");
    } else {
      valid = valid & require_Sv39("Svukte");
    }
  };

  if (config extensions.Svvptc.supported : bool)
  then valid = valid & require_virtual_memory("Svvptc");

  let asidlen_nat : nat = asidlen;
  if (config extensions.S.supported : bool) & asidlen_nat > asidmax then {
    valid = false;
    print_endline("`memory.asidlen` is " ^ dec_str(asidlen) ^ " but cannot be greater than " ^ dec_str(asidmax) ^ " on " ^ (if xlen == 32 then "RV32." else "RV64."));
  };

  let vmidlen_nat : nat = vmidlen;
  if (config extensions.H.supported : bool) & vmidlen_nat > vmidmax then {
    valid = false;
    print_endline("`memory.vmidlen` is " ^ dec_str(vmidlen) ^ " but cannot be greater than " ^ dec_str(vmidmax) ^ " on " ^  (if xlen == 32 then "RV32." else "RV64."));
  };

  valid
}

private function check_vlen_elen() -> bool = {
  // Should this be conditioned on a vector extension being enabled?

  // Due to the `constraint elen_exp <= vlen_exp` the Sail compiler will
  // dead-code eliminate this check without the `: nat` type annotations.
  // Technically it could still eliminate the check even with `: nat`, and
  // by running any code that violates the `constraint` we're invoking UB.
  // However this does work in practice for now so it's probably better
  // than nothing. The proper fix is: https://github.com/rems-project/sail/issues/1387
  if (vlen_exp : nat) < (elen_exp : nat)
  then {
    print_endline("VLEN (set to 2^" ^ dec_str(vlen_exp) ^ ") cannot be less than ELEN (set to 2^" ^ dec_str(elen_exp) ^ ").");
    return false;
  };
  // The above comment about dead code elimination applies here too.
  if (vlen_exp : nat) < 3 | (vlen_exp : nat) > 16
  then {
    print_endline("VLEN set to 2^" ^ dec_str(vlen_exp) ^ " but must be within [2^3, 2^16].");
    return false;
  };
  if (elen_exp : nat) < 3 | (elen_exp : nat) > 16
  then {
    print_endline("ELEN set to 2^" ^ dec_str(elen_exp) ^ " but must be within [2^3, 2^16].");
    return false;
  };
  true
}

private function check_vext_config() -> bool = {
  var valid : bool = true;
  // Standard Vector Extensions
  if vector_support_level >= Integer & (elen_exp : nat) < 5 then {
    valid = false;
    print_endline("Zve*x is enabled but ELEN is 2^" ^ dec_str(elen_exp) ^ ": ELEN must be >= 2^5");
  };
  // Ideally, this parameter should be
  //   let max_index_eew_exp = config extensions.V.max_index_eew_exp : range(3, elen_exp)
  // except that it runs into https://github.com/rems-project/sail/issues/1392
  let max_index_eew = config extensions.V.max_index_eew_exp : nat;
  if max_index_eew > elen_exp then {
    valid = false;
    print_endline("The maximum index EEW is 2^" ^ dec_str(max_index_eew) ^ " but ELEN is 2^" ^ dec_str(elen_exp) ^ ": the index EEW must not exceed ELEN.");
  } else if max_index_eew < 3 then {
    valid = false;
    print_endline("The maximum index EEW is 2^" ^ dec_str(max_index_eew) ^ " but it should be at least 2^3.");
  };
  if vector_support_level >= Float_single & not(config extensions.F.supported : bool) then {
    valid = false;
    print_endline("Zve*f is enabled but F is disabled: supporting Zve*f requires F.");
  };
  if vector_support_level >= Float_double then {
    if (elen_exp : nat) < 6 then {
      valid = false;
      print_endline("Zve*d is enabled but ELEN is 2^" ^ dec_str(elen_exp) ^ ": ELEN must be >= 2^6");
    };
    if not(hartSupports(Ext_D)) then {
      valid = false;
      print_endline("Zve*d is enabled but D is disabled: supporting Zve*d requires D.");
    };
  };
  if hartSupports(Ext_Zve32x) & not(config extensions.Zicsr.supported : bool) then {
    valid = false;
    print_endline("Zve32x is enabled but Zicsr is disabled: supporting Zve32x requires Zicsr.");
  };
  if hartSupports(Ext_Zve32x) & not(hartSupports(Ext_Zvl32b)) then {
    valid = false;
    print_endline("VLEN (set to 2^" ^ dec_str(vlen_exp) ^ ") is below the minimum required for Zve32x (need Zvl32b).");
  };
  if hartSupports(Ext_Zve64x) & not(hartSupports(Ext_Zvl64b)) then {
    valid = false;
    print_endline("VLEN (set to 2^" ^ dec_str(vlen_exp) ^ ") is below the minimum required for Zve64x (need Zvl64b).");
  };
  if vector_support_level >= Full & not(hartSupports(Ext_Zvl128b)) then {
    valid = false;
    print_endline("VLEN (set to 2^" ^ dec_str(vlen_exp) ^ ") is below the minimum required for V (need Zvl128b).");
  };
  if (config extensions.Zvfhmin.supported : bool) & not(hartSupports(Ext_Zve32f)) then {
    valid = false;
    print_endline("Zvfhmin is enabled but Zve32f is disabled: Zvfhmin requires Zve32f.");
  };
  if (config extensions.Zvfh.supported : bool) & (not(hartSupports(Ext_Zve32f)) | not(config extensions.Zfhmin.supported : bool)) then {
    valid = false;
    print_endline("Zvfh is enabled but Zve32f and/or Zfhmin are disabled: Zvfh requires Zve32f and Zfhmin.");
  };
  // Cryptography Extensions: Vector Instructions
  if (config extensions.Zvbb.supported : bool) & not(hartSupports(Ext_Zve32x)) then {
    valid = false;
    print_endline("Zvbb is enabled but Zve32x is disabled: Zvbb requires Zve32x.");
  };
  if (config extensions.Zvbc.supported : bool) & not(hartSupports(Ext_Zve64x) | hartSupports(Ext_V)) then {
    valid = false;
    print_endline("Zvbc is enabled but Zve64x and V are disabled: Zvbc requires Zve64x or V.");
  };
  if (config extensions.Zvkb.supported : bool) & not(hartSupports(Ext_Zve32x)) then {
    valid = false;
    print_endline("Zvkb is enabled but Zve32x is disabled: Zvkb requires Zve32x.");
  };
  if (config extensions.Zvkg.supported : bool) & not(hartSupports(Ext_Zve32x)) then {
    valid = false;
    print_endline("Zvkg is enabled but Zve32x is disabled: Zvkg requires Zve32x.");
  };
  if (config extensions.Zvkned.supported : bool) & not(hartSupports(Ext_Zve32x)) then {
    valid = false;
    print_endline("Zvkned is enabled but Zve32x is disabled: Zvkned requires Zve32x.");
  };
  if (config extensions.Zvknha.supported : bool) & not(hartSupports(Ext_Zve32x)) then {
    valid = false;
    print_endline("Zvknha is enabled but Zve32x is disabled: Zvknha requires Zve32x.");
  };
  if (config extensions.Zvknhb.supported : bool) & not(hartSupports(Ext_Zve64x) | hartSupports(Ext_V)) then {
    valid = false;
    print_endline("Zvknhb is enabled but Zve64x and V are disabled: Zvknhb requires Zve64x or V.");
  };
  if (config extensions.Zvksed.supported : bool) & not(hartSupports(Ext_Zve32x)) then {
    valid = false;
    print_endline("Zvksed is enabled but Zve32x is disabled: Zvksed requires Zve32x.");
  };
  if (config extensions.Zvksh.supported : bool) & not(hartSupports(Ext_Zve32x)) then {
    valid = false;
    print_endline("Zvksh is enabled but Zve32x is disabled: Zvksh requires Zve32x.");
  };
  if (config extensions.Zvkt.supported : bool) & not(hartSupports(Ext_Zve32x)) then {
    valid = false;
    print_endline("Zvkt is enabled but Zve32x is disabled: Zvkt requires Zve32x.");
  };
  if (config extensions.Zvabd.supported : bool) & not(hartSupports(Ext_Zve32x)) then {
    valid = false;
    print_endline("Zvabd is enabled but Zve32x is disabled: Zvabd requires Zve32x.");
  };
  valid;
}

private function check_pma_region(region : PMA_Region) -> bool = {
  // We currently require PMAs to be aligned to page boundaries.  This
  // simplifies memory protection and alignment checks: PMA properties
  // will not change within intra-page accesses.  Although this constraint
  // is not imposed by the specification, most implementations are
  // expected to conform with it.
  if region.base[pagesize_bits - 1 .. 0] != zeros() then {
    print_endline("Memory region starting at " ^ bits_str(region.base) ^ " does not start on a 4K (page) boundary.");
    return false;
  };
  if region.size[pagesize_bits - 1 .. 0] != zeros() then {
    print_endline("Memory region starting at " ^ bits_str(region.base) ^ " with size " ^ bits_str(region.size) ^ " does not end on a 4K (page) boundary.");
    return false;
  };

  let pma = region.attributes;
  // TODO: this could be extended, e.g. to check that read_idempotent => readable, etc.
  match pma.mem_type {
    MainMemory =>
      if not(pma.readable & pma.writable & pma.read_idempotent & pma.write_idempotent) then {
        print_endline("Memory region starting at " ^ bits_str(region.base) ^ " is marked as " ^ to_str(pma.mem_type) ^ " but is not readable, read-idempotent, writable, and write-idempotent.");
        return false;
      },
    IOMemory =>
      (),
  };
  true
}

private struct pma_check_opts = {
  zama16b  : bool,
  ziccamoa : bool,
  ziccamoc : bool,
  ziccif   : bool,
  zicclsm  : bool,
  ziccrse  : bool,
  ssccptr  : bool,
  svadu    : bool,
}

// Return true if a list of PMA regions are sorted and don't overlap, and the specified extension checks are satisfied.
private function check_pma_regions(regions : list(PMA_Region), prev_base : bits(64), prev_size : bits(64), check_opts : pma_check_opts, found_valid_svadu_pma : bool) -> bool =
  match regions {
    [||] => if check_opts.svadu & not(found_valid_svadu_pma) then {
        print_endline("The Svadu extension is enabled but no memory region supports hardware page-table writes: Svadu requires at least one region provide this support.");
        false
      } else true,
    region :: rest => {
      if region.base <_u prev_base + prev_size then {
        print_endline("Memory region starting at " ^ bits_str(region.base) ^
                      " is not above the end of the previous region starting at " ^
                      bits_str(prev_base) ^ " and ending at " ^ bits_str(prev_base + prev_size) ^ ".");
        return false;
      } else if unsigned(region.base) + unsigned(region.size) > 2 ^ physaddr_bits then {
        print_endline("Memory region starting at " ^ bits_str(region.base) ^
                      " ends at " ^ bits_str(region.base + region.size) ^
                      " which is above the representable limit of the physical address bit size (i.e. " ^
                      dec_str(physaddr_bits) ^ " from `memory.physaddr_bits`).");
        return false;
      };

      if not(check_pma_region(region)) then return false;

      let attributes = region.attributes;
      if attributes.mem_type == MainMemory & attributes.cacheable & attributes.coherent then {
        let mag = attributes.misaligned_atomicity_granule_size_exp;
        if check_opts.zama16b & mag < 4 then {
          print_endline("Main memory region starting at " ^ bits_str(region.base) ^ " is coherent and cacheable with " ^
                        (if mag == 0 then "no specified misaligned atomicity granule PMA"
                         else "a misaligned atomicity granule size of 2^" ^ dec_str(mag)) ^
                        ", but Zama16b is enabled which requires granule size of at least 2^4 bytes.");
          return false;
        };
        if check_opts.ziccamoa & attributes.atomic_support < AMOArithmetic then {
          print_endline("Main memory region starting at " ^ bits_str(region.base) ^ " is coherent and cacheable with " ^ atomic_support_str(attributes.atomic_support) ^ " atomicity support, but Ziccamoa is enabled which requires AMOArithmetic support.");
          return false;
        };
        if check_opts.ziccamoc & attributes.atomic_support != AMOCASQ then {
          print_endline("Main memory region starting at " ^ bits_str(region.base) ^ " is coherent and cacheable with " ^ atomic_support_str(attributes.atomic_support) ^ " atomicity support, but Ziccamoc is enabled which requires AMOCASQ support.");
          return false;
        };
        if check_opts.ziccif & not(attributes.executable) then {
          print_endline("Memory region starting at " ^ bits_str(region.base) ^ " is coherent and cacheable with no instruction fetch support, but Ziccif is enabled which requires this support.");
          return false;
        };
        if check_opts.zicclsm then {
          if misaligned_exception_is_access_fault(attributes.misaligned_exceptions.load_store) then {
            print_endline("Main memory region starting at " ^ bits_str(region.base) ^ " is coherent and cacheable with access faults for misaligned scalar loads/stores, but Zicclsm is enabled which requires no exceptions or only misaligned exceptions for such accesses.");
            return false;
          };
          if misaligned_exception_is_access_fault(attributes.misaligned_exceptions.vector) then {
            print_endline("Main memory region starting at " ^ bits_str(region.base) ^ " is coherent and cacheable with access faults for misaligned vector loads/stores, but Zicclsm is enabled which requires no exceptions or only misaligned exceptions for such accesses.");
            return false;
          };
        };
        if check_opts.ziccrse & attributes.reservability != RsrvEventual then {
          print_endline("Main memory region starting at " ^ bits_str(region.base) ^ " is coherent and cacheable with " ^ reservability_str(attributes.reservability) ^ " reservability support, but Ziccrse is enabled which requires RsrvEventual support.");
          return false;
        };
        if check_opts.ssccptr & not(attributes.supports_pte_read) then {
          print_endline("Main memory region starting at " ^ bits_str(region.base) ^ " is coherent and cacheable without hardware page-table read support, but Ssccptr is enabled which requires this support.");
          return false;
        };
      };

      let found_valid_svadu_pma = found_valid_svadu_pma | (attributes.supports_pte_write & attributes.reservability == RsrvEventual);

      check_pma_regions(rest, region.base, region.size, check_opts, found_valid_svadu_pma)
    },
  }

// Return true iff [addr, addr+size) is fully contained in a single configured PMA memory region of the specified type.
function within_configured_pma_memory(component : string, mem_type_opt : option(MemoryRegionType), addr : bits(64), size : bits(64)) -> bool = {
  var valid : bool = true;
  match (matching_pma_region_bits_range(pma_regions, addr, size), mem_type_opt) {
    (None(), _) => {
      valid = false;
      print_endline("The " ^ component ^ " for the platform is not in a defined memory region.");
    },
    (Some(region), Some(mem_type)) => {
      if region.attributes.mem_type != mem_type then {
        valid = false;
        print_endline("The " ^ component ^ " for the platform is in a memory region starting at " ^ bits_str(region.base) ^ " which is not a " ^ to_str(mem_type) ^ " region.");
      }
    },
    (Some(_), _) => (),
  };
  valid
}

private function dtb_within_configured_pma_memory(addr : bits(64), size : bits(64)) -> bool =
  // Allow DTBs to be in main memory or IO memory (e.g. ROM).
  within_configured_pma_memory("DTB", None(), addr, size)

// Check that all memory regions are sorted and don't overlap, and that PMAs are compatible with enabled extensions.
private function check_mem_layout() -> bool =
  if pma_regions == [||] then {
    print_endline("No memory regions specified.");
    false
  } else {
    let check_opts : pma_check_opts = struct {
      zama16b  = config extensions.Zama16b.supported,
      ziccamoa = config extensions.Ziccamoa.supported,
      ziccamoc = config extensions.Ziccamoc.supported,
      ziccif   = config extensions.Ziccif.supported,
      zicclsm  = config extensions.Zicclsm.supported,
      ziccrse  = config extensions.Ziccrse.supported,
      ssccptr  = config extensions.Ssccptr.supported,
      svadu    = config extensions.Svadu.supported,
    };
    let pmas_ok  = check_pma_regions(pma_regions, zeros(), zeros(), check_opts, false);
    let clint_supported : bool = config platform.clint.supported;
    let clint_ok = not(clint_supported) |
                   within_configured_pma_memory("CLINT (platform.clint)", Some(IOMemory),
                                                to_bits_checked(config platform.clint.base : int),
                                                to_bits_checked(config platform.clint.size : int));
    let sig_supported : bool = config platform.simple_interrupt_generator.supported;
    let sig_ok   = not(sig_supported) |
                   within_configured_pma_memory("simple interrupt generator (platform.simple_interrupt_generator)", Some(IOMemory),
                                                to_bits_checked(config platform.simple_interrupt_generator.base : int),
                                                zero_extend(plat_sig_size));
    if not(pmas_ok & clint_ok & sig_ok)
    then return false;

    var valid : bool = true;
    let physaddr_bits_nat : nat = physaddr_bits;
    if physaddr_bits_nat < xlen then {
      match (config memory.invalid_physical_address : option(xlenbits)) {
        None()      => (),
        Some(paddr) => {
          if is_valid_physaddr(pma_regions, Physaddr(zero_extend(paddr))) then {
            valid = false;
            print_endline("The configured `memory.invalid_physical_address` (" ^ bits_str(paddr) ^ ") lies within a configured PMA region, and hence is valid.");
          };
        },
      }
    };
    valid
  }

private function check_pmp() -> bool = {
  var valid : bool = true;
  if (config memory.pmp.na4_supported : bool) & sys_pmp_grain != 0
  then {
    valid = false;
    print_endline("NA4 is not supported if the PMP grain G is non-zero.");
  };
  if sys_pmp_usable_count > sys_pmp_count
  then {
    valid = false;
    print_endline("The number of usable PMP entries cannot exceed the total number of PMP entries.");
  };
  valid
}

private function check_required_xtval_option(ext_name : string, name : string, value : bool) -> bool = {
  if not(value) then {
    print_endline("The " ^ ext_name ^ " extension is enabled but " ^ name ^ " have not been configured (under `base.xtval_nonzero`) to write xtval.");
    false
  } else {
    true
  }
}

private function reserved_exception_mask() -> bits(64) =
  if config extensions.H.supported : bool
  // Hypervisor codes 10,20-23 are valid, not reserved
  then zero_extend(0x0_FFFF_0002_4000)
  else zero_extend(0x0_FFFF_00F2_4400)

private function check_textra_config(idx : nat, opt_cfg : option(textra_config)) -> bool = {
  var valid : bool = true;

  match opt_cfg {
    None() => (),

    Some(cfg) => {
      if (cfg.mhselect.mcontext_match : bool) & not(config extensions.Sdtrig.mcontext.supported : bool) then {
        valid = false;
        print_endline("`extensions.Sdtrig.triggers[" ^ dec_str(idx) ^ "].textra_cfg.mhselect.mcontext_match` is enabled but the `mcontext` CSR is not supported: mcontext matching requires `mcontext`.");
      };
      if (cfg.mhselect.vmid_match : bool) & not(config extensions.H.supported : bool) then {
        valid = false;
        print_endline("`extensions.Sdtrig.triggers[" ^ dec_str(idx) ^ "].textra_cfg.mhselect.vmid_match` is enabled but the H extension is not supported: VMID matching requires H.");
      };
      if (cfg.sselect.scontext_match : bool)
        & (not(config extensions.S.supported : bool) | not(config extensions.Sdtrig.scontext.supported : bool)) then {
        valid = false;
        print_endline("`extensions.Sdtrig.triggers[" ^ dec_str(idx) ^ "].textra_cfg.sselect.scontext_match` is enabled but S or the `scontext` CSR is not supported: scontext matching requires both.");
      };
      if (cfg.sselect.asid_match : bool) & not(config extensions.S.supported : bool) then {
        valid = false;
        print_endline("`extensions.Sdtrig.triggers[" ^ dec_str(idx) ^ "].textra_cfg.sselect.asid_match` is enabled but the S extension is not supported: ASID matching requires S.");
      };
    },
  };

  valid
}

private function check_trigger_config(idx : nat, cfg : trigger_config, reserved_interrupt_mask : xlenbits) -> bool = {
  var valid : bool = true;

  match cfg {
    mcontrol6(c) => {
      let maskmax = c.maskmax6;
      if maskmax <= 0 | maskmax >= xlen then {
        valid = false;
        print_endline("`extensions.Sdtrig.triggers[" ^ dec_str(idx) ^ "].maskmax6` is set to " ^ dec_str(maskmax) ^ ", but needs to be between 1 and `xlen` - 1 (" ^ dec_str(xlen - 1) ^ "), inclusive.");
      };
      if xlen == 32 then {
        if c.supported_data_access_sizes.bits48 then {
          valid = false;
          print_endline("`extensions.Sdtrig.triggers[" ^ dec_str(idx) ^ "].supported_data_access_sizes.bits48` is enabled on RV32, but data triggers cannot match accesses wider than XLEN (= 32).");
        };
        if c.supported_data_access_sizes.bits64 then {
          valid = false;
          print_endline("`extensions.Sdtrig.triggers[" ^ dec_str(idx) ^ "].supported_data_access_sizes.bits64` is enabled on RV32, but data triggers cannot match accesses wider than XLEN (= 32).");
        };
      };

      valid = check_textra_config(idx, c.textra_cfg) & valid;
    },

    icount(c) => {
      valid = check_textra_config(idx, c.textra_cfg) & valid;
    },

    itrigger(c) => {
      if (c.supported_interrupts & reserved_interrupt_mask) != zeros() then {
        valid = false;
        print_endline("Bits for reserved interrupts are set in `extensions.Sdtrig.triggers[" ^ dec_str(idx) ^ "].supported_interrupts`.");
      };
      valid = check_textra_config(idx, c.textra_cfg) & valid;
    },

    etrigger(c) => {
      if (c.supported_exceptions & reserved_exception_mask()[xlen - 1 .. 0]) != zeros() then {
        valid = false;
        print_endline("Bits for reserved exceptions are set in `extensions.Sdtrig.triggers[" ^ dec_str(idx) ^ "].supported_exceptions`.");
      };
      valid = check_textra_config(idx, c.textra_cfg) & valid;
    },
  };

  valid
}

private function check_trigger_configs(idx : nat, cfgs : list(trigger_config), reserved_interrupt_mask : xlenbits) -> bool =
  match cfgs {
    [||] => true,
    cfg :: rest => check_trigger_config(idx, cfg, reserved_interrupt_mask) & check_trigger_configs(idx + 1, rest, reserved_interrupt_mask),
  }

private function triggers_have_mcontrol6(cfgs : list(trigger_config)) -> bool =
  match cfgs {
    [||] => false,
    mcontrol6(_) :: _ => true,
    _ :: rest => triggers_have_mcontrol6(rest)
  }

private function triggers_use_textra(cfgs : list(trigger_config)) -> bool =
  match cfgs {
    [||] => false,
    cfg :: rest => trigger_config_uses_textra(cfg) | triggers_use_textra(rest)
  }


// Construct a bitmask representing the `tselect` indices; if the indices are invalid, none is constructed.
private function tselects_mask(trig_idx : nat, idxs : list(config_trigger_index), mask : bits(max_num_triggers)) -> option(bits(max_num_triggers)) =
  match idxs {
    [||]      => Some(mask),
    i :: rest =>
      if i >= num_triggers then {
        // Layout constraint (a) below.
        print_endline("Trigger object `extensions.Sdtrig.triggers[" ^ dec_str(trig_idx) ^ "]` has an out-of-range index " ^ dec_str(i) ^ " (>= `num_triggers` = " ^ dec_str(num_triggers) ^ ").");
        None()
      } else if mask[i] == bitone then {
        // Layout constraint (b) below.
        print_endline("Trigger object `extensions.Sdtrig.triggers[" ^ dec_str(trig_idx) ^ "]` has a duplicate index " ^ dec_str(i) ^ " in its `tselects`.");
        None()
      } else tselects_mask(trig_idx, rest, [mask with i = bitone]),
  }

// This function returns true if a `trigger_config` in `cfgs` of the same `Trig_Type` has a `tselect` index in `orig_tselects`.
private function overlaps_same_type(orig_idx : nat, tt : Trig_Type, orig_tselects : bits(max_num_triggers), chk_idx : nat, cfgs : list(trigger_config)) -> bool =
  match cfgs {
    [||]      => false,
    c :: rest => {
      var overlap : bool = false;
      if trigger_type_of_config(c) == tt then {
        let cur_tselects : bits(max_num_triggers) = indices_to_bits(tselects_of_config(c));
        match least_significant_one(cur_tselects & orig_tselects) {
          None()   => (),
          Some(ts) => {
            overlap = true;
            print_endline("Trigger objects #" ^ dec_str(orig_idx) ^ " and #" ^ dec_str(chk_idx) ^ " in `extensions.Sdtrig.triggers` specify " ^ trig_type_name(tt) ^ " triggers that overlap at `tselect` index " ^ dec_str(ts) ^ ": every `tselect` index can have only one trigger object of a given trigger type.");
          },
        };
      };
      overlap | overlaps_same_type(orig_idx, tt, orig_tselects, chk_idx + 1, rest);
    },
  }

// A valid trigger layout has to satisfy the following properties:
// . `tselects` should not have out-of-range indices (a) or duplicate indices (b).
// . there cannot be multiple trigger objects of the same type at an index (c).
// . every index from 0 to `num_triggers - 1` needs to be covered by at least one trigger (d).
private function check_triggers_layout(cfgs : list(trigger_config), trig_idx : nat, covered : bits(max_num_triggers)) -> bool =
  match cfgs {
    [||] =>
      // Layout constraint (d).
      match least_significant_one(covered ^ zero_extend(ones(num_triggers))) {
        Some(ts) => {
          // The `tselects` included in `covered` should always be within range.
          assert(ts < num_triggers);
          print_endline("`extensions.Sdtrig.triggers` does not specify a trigger at `tselect` index " ^ dec_str(ts) ^ ".");
          false
        },
        None() => true,
      },
    cfg :: rest =>
      // Check layout constraints (a) and (b).
      match tselects_mask(trig_idx, tselects_of_config(cfg), zeros()) {
        None()         => false,
        Some(tselects) => {
          // Check layout constraint (c).
          if   overlaps_same_type(trig_idx, trigger_type_of_config(cfg), tselects, trig_idx + 1, rest)
          then false
          else check_triggers_layout(rest, trig_idx + 1, covered | tselects)
        },
      },
  }

private function check_misc_extension_dependencies() -> bool = {
  var valid : bool = true;
  if (config extensions.Zcf.supported : bool) & xlen == 64 then {
    valid = false;
    print_endline("The Zcf extension is enabled: Zcf is not supported on RV64.");
  };
  // `config extensions.D.supported` is a type.
  if constraint(ext_d_supported) & not(config extensions.F.supported : bool) then {
    valid = false;
    print_endline("The D extension is enabled but F is disabled: supporting D requires F.");
  };
  if (config extensions.F.supported : bool) & (config extensions.Zfinx.supported : bool) then {
    valid = false;
    print_endline("The F and Zfinx extensions are mutually exclusive and cannot be supported simultaneously.");
  };
  if not(config extensions.F.supported : bool) then {
    if (config extensions.Zfa.supported : bool) then {
      valid = false;
      print_endline("The Zfa extension is enabled but F is disabled: supporting Zfa requires F.");
    };
    if (config extensions.Zfh.supported : bool) then {
      valid = false;
      print_endline("The Zfh extension is enabled but F is disabled: supporting Zfh requires F.");
    };
    if (config extensions.Zfhmin.supported : bool) then {
      valid = false;
      print_endline("The Zfhmin extension is enabled but F is disabled: supporting Zfhmin requires F.");
    };
    if (config extensions.Zfbfmin.supported : bool) then {
      valid = false;
      print_endline("The Zfbfmin extension is enabled but F is disabled: supporting Zfbfmin requires F.");
    };
    if (config extensions.Zcf.supported : bool) then {
      valid = false;
      print_endline("The Zcf extension is enabled but F is disabled: supporting Zcf requires F.");
    };
  };
  if (config extensions.Zcd.supported : bool) & not(constraint(ext_d_supported)) then {
    valid = false;
    print_endline("The Zcd extension is enabled but D is disabled: supporting Zcd requires D.");
  };
  if not(config extensions.Zca.supported : bool) then {
    if (config extensions.Zcb.supported : bool) then {
      valid = false;
      print_endline("The Zcb extension is enabled but Zca is disabled: supporting Zcb requires Zca.");
    };
    if (config extensions.Zcd.supported : bool) then {
      valid = false;
      print_endline("The Zcd extension is enabled but Zca is disabled: supporting Zcd requires Zca.");
    };
    if (config extensions.Zcf.supported : bool) then {
      valid = false;
      print_endline("The Zcf extension is enabled but Zca is disabled: supporting Zcf requires Zca.");
    };
    if (config extensions.Zcmop.supported : bool) then {
      valid = false;
      print_endline("The Zcmop extension is enabled but Zca is disabled: supporting Zcmop requires Zca.");
    };
  };

  // See https://github.com/riscv/sail-riscv/issues/1508 for the next two checks.
  if (config extensions.Zabha.supported : bool) & not((config extensions.Zaamo.supported : bool) | (config extensions.A.supported : bool)) then {
    valid = false;
    print_endline("The Zabha extension is enabled but Zaamo and A are disabled: supporting Zabha requires Zaamo or A.");
  };
  if (config extensions.Zacas.supported : bool) & not((config extensions.Zaamo.supported : bool) | (config extensions.A.supported : bool)) then {
    valid = false;
    print_endline("The Zacas extension is enabled but Zaamo and A are disabled: supporting Zacas requires Zaamo or A.");
  };
  if (config extensions.Ziccamoa.supported : bool) & not((config extensions.Zaamo.supported : bool) | (config extensions.A.supported : bool)) then {
    valid = false;
    print_endline("The Ziccamoa extension is enabled but Zaamo and A are disabled: supporting Ziccamoa requires Zaamo or A.");
  };
  if (config extensions.Ziccamoc.supported : bool) & not(config extensions.Zacas.supported : bool) then {
    valid = false;
    print_endline("The Ziccamoc extension is enabled but Zacas is disabled: supporting Ziccamoc requires Zacas.");
  };
  if (config extensions.F.supported : bool) & not(config extensions.Zicsr.supported : bool) then {
    valid = false;
    print_endline("The F extension is enabled but Zicsr is disabled: supporting F requires Zicsr.");
  };
  if (config extensions.Zicntr.supported : bool) & not(config extensions.Zicsr.supported : bool) then {
    valid = false;
    print_endline("The Zicntr extension is enabled but Zicsr is disabled: supporting Zicntr requires Zicsr.");
  };
  if (config extensions.Zihpm.supported : bool) & not(config extensions.Zicsr.supported : bool) then {
    valid = false;
    print_endline("The Zihpm extension is enabled but Zicsr is disabled: supporting Zihpm requires Zicsr.");
  };
  if (config extensions.Zfinx.supported : bool) & not(config extensions.Zicsr.supported : bool) then {
    valid = false;
    print_endline("The Zfinx extensions is enabled but Zicsr is disabled: supporting Zfinx requires Zicsr.");
  };
  if (config extensions.Zdinx.supported : bool) & not(config extensions.Zfinx.supported : bool) then {
    valid = false;
    print_endline("The Zdinx extensions is enabled but Zfinx is disabled: supporting Zdinx requires Zfinx.");
  };
  if (config extensions.Zhinx.supported : bool) & not(config extensions.Zfinx.supported : bool) then {
    valid = false;
    print_endline("The Zhinx extensions is enabled but Zfinx is disabled: supporting Zhinx requires Zfinx.");
  };
  if (config extensions.Zhinxmin.supported : bool) & not(config extensions.Zfinx.supported : bool) then {
    valid = false;
    print_endline("The Zhinxmin extensions is enabled but Zfinx is disabled: supporting Zhinxmin requires Zfinx.");
  };
  if (config extensions.Zicfilp.supported : bool) & not(config extensions.Zicsr.supported : bool) then {
    valid = false;
    print_endline("The Zicfilp extension is enabled but Zicsr is disabled: supporting Zicfilp requires Zicsr.");
  };
  // See https://github.com/riscv/sail-riscv/issues/1508
  if (config extensions.Zicfiss.supported : bool) & not((config extensions.Zicsr.supported : bool) & (config extensions.Zimop.supported : bool) & ((config extensions.Zaamo.supported : bool) | (config extensions.A.supported : bool))) then {
    valid = false;
    print_endline("The Zicfiss extension is enabled but one or more of Zicsr, Zimop and (Zaamo or A) are disabled: supporting Zicfiss requires Zicsr, Zimop and (Zaamo or A).");
  };
  if (config extensions.Zvfbfmin.supported : bool) & not(hartSupports(Ext_Zve32f)) then {
    valid = false;
    print_endline("The Zvfbfmin extension is enabled but Zve32f is disabled: supporting Zvfbfmin requires Zve32f.")
  };
  if (config extensions.Zvfbfwma.supported : bool) & (not(config extensions.Zfbfmin.supported : bool) | not(config extensions.Zvfbfmin.supported : bool)) then {
    valid = false;
    print_endline("The Zvfbfwma extension is enabled but either Zfbfmin or Zvfbfmin is disabled: supporting Zvfbfwma requires Zfbfmin and Zvfbfmin.")
  };
  if (config extensions.S.supported : bool) & not(config extensions.Zicsr.supported : bool) then {
    valid = false;
    print_endline("S is enabled but Zicsr is disabled: supporting S requires Zicsr.");
  };
  if not(config extensions.S.supported : bool) then {
    if (config extensions.Sstc.supported : bool) then {
      valid = false;
      print_endline("The Sstc extension is enabled but supervisor mode (S) is disabled: supporting Sstc requires S.");
    };
    if (config extensions.Svinval.supported : bool) then {
      valid = false;
      print_endline("The Svinval extension is enabled but supervisor mode (S) is disabled: supporting Svinval requires S.");
    };
    if (config extensions.Ssstrict.supported : bool) then {
      valid = false;
      print_endline("The Ssstrict extension is enabled but supervisor mode (S) is disabled: supporting Ssstrict requires S.");
    };
    if (config extensions.Ssdbltrp.supported : bool) then {
      valid = false;
      print_endline("The Ssdbltrp extension is enabled but supervisor mode (S) is disabled: supporting Ssdbltrp requires S.");
    };
  };
  if (config extensions.Sstvala.supported : bool) then {
    if not(config extensions.S.supported : bool) then {
      valid = false;
      print_endline("The Sstvala extension writes `stval` which requires supervisor mode (S) but supervisor mode is not enabled.");
    };
    // `stval` must be written with the faulting virtual address for load, store, and instruction page-fault,
    // access-fault, and misaligned exceptions, and for breakpoint exceptions other than those caused by execution of
    // the EBREAK or C.EBREAK instructions. For virtual-instruction and illegal-instruction exceptions, `stval` must be
    // written with the faulting instruction.
    valid = valid & check_required_xtval_option("Sstvala", "load page-faults", load_page_fault_writes_xtval);
    valid = valid & check_required_xtval_option("Sstvala", "load access-faults", load_access_fault_writes_xtval);
    valid = valid & check_required_xtval_option("Sstvala", "misaligned load exceptions", misaligned_load_writes_xtval);
    valid = valid & check_required_xtval_option("Sstvala", "store/AMO page-faults", samo_page_fault_writes_xtval);
    valid = valid & check_required_xtval_option("Sstvala", "store/AMO access-faults", samo_access_fault_writes_xtval);
    valid = valid & check_required_xtval_option("Sstvala", "misaligned store/AMO exceptions", misaligned_samo_writes_xtval);
    valid = valid & check_required_xtval_option("Sstvala", "fetch page-faults", fetch_page_fault_writes_xtval);
    valid = valid & check_required_xtval_option("Sstvala", "fetch access-faults", fetch_access_fault_writes_xtval);
    valid = valid & check_required_xtval_option("Sstvala", "misaligned fetch exceptions", misaligned_fetch_writes_xtval);
    valid = valid & check_required_xtval_option("Sstvala", "hardware breakpoint exceptions", hardware_breakpoint_writes_xtval);
    valid = valid & check_required_xtval_option("Sstvala", "illegal instruction exceptions", illegal_instruction_writes_xtval);
    // Guest-page faults and virtual-instruction exceptions can only be raised when H is supported.
    if (config extensions.H.supported : bool) then {
      valid = valid & check_required_xtval_option("Sstvala", "load guest page-faults", load_guest_page_fault_writes_xtval);
      valid = valid & check_required_xtval_option("Sstvala", "store/AMO guest page-faults", samo_guest_page_fault_writes_xtval);
      valid = valid & check_required_xtval_option("Sstvala", "fetch guest page-faults", fetch_guest_page_fault_writes_xtval);
      valid = valid & check_required_xtval_option("Sstvala", "virtual instruction exceptions", virtual_instruction_writes_xtval);
    };
  };
  // "`vstval` must be written in all cases described in Sstvala for `stval`."
  // Guest-page faults and virtual-instruction exceptions cannot be delegated to
  // VS-mode, their `hedeleg` bits are read-only zero, so they do not apply here.
  // NOTE: The model has one global set of `base.xtval_nonzero` options covering
  // `mtval`, `stval` and `vstval`, so these checks read the same options as
  // Sstvala above. If those options are ever split per register, update these
  // to read the `vstval` ones.
  if (config extensions.Shvstvala.supported : bool) then {
    if not(config extensions.H.supported : bool) then {
      valid = false;
      print_endline("The Shvstvala extension writes `vstval` which requires the H extension but H is not enabled.");
    };
    valid = valid & check_required_xtval_option("Shvstvala", "load page-faults", load_page_fault_writes_xtval);
    valid = valid & check_required_xtval_option("Shvstvala", "load access-faults", load_access_fault_writes_xtval);
    valid = valid & check_required_xtval_option("Shvstvala", "misaligned load exceptions", misaligned_load_writes_xtval);
    valid = valid & check_required_xtval_option("Shvstvala", "store/AMO page-faults", samo_page_fault_writes_xtval);
    valid = valid & check_required_xtval_option("Shvstvala", "store/AMO access-faults", samo_access_fault_writes_xtval);
    valid = valid & check_required_xtval_option("Shvstvala", "misaligned store/AMO exceptions", misaligned_samo_writes_xtval);
    valid = valid & check_required_xtval_option("Shvstvala", "fetch page-faults", fetch_page_fault_writes_xtval);
    valid = valid & check_required_xtval_option("Shvstvala", "fetch access-faults", fetch_access_fault_writes_xtval);
    valid = valid & check_required_xtval_option("Shvstvala", "misaligned fetch exceptions", misaligned_fetch_writes_xtval);
    valid = valid & check_required_xtval_option("Shvstvala", "hardware breakpoint exceptions", hardware_breakpoint_writes_xtval);
    valid = valid & check_required_xtval_option("Shvstvala", "illegal instruction exceptions", illegal_instruction_writes_xtval);
  };
  if (config extensions.Sstvecd.supported : bool) then {
    if not(config extensions.S.supported : bool) then {
      valid = false;
      print_endline("The Sstvecd extension is enabled but supervisor mode (S) is disabled: supporting Sstvecd requires S.");
    };
    if not(config base.stvec.direct.supported : bool) then {
      valid = false;
      print_endline("The Sstvecd extension is enabled but `stvec` does not support the `direct` mode (see `base.stvec.direct.supported`).");
    };
  };
  if (config extensions.Ssqosid.supported : bool) & not(config extensions.Zicsr.supported : bool) then {
    valid = false;
    print_endline("The Ssqosid extension is enabled but Zicsr is disabled: supporting Ssqosid requires Zicsr.");
  };
  if (config extensions.Sscounterenw.supported : bool) then {
    if not(config extensions.S.supported : bool) then {
      valid = false;
      print_endline("The Sscounterenw extension is enabled but supervisor mode (S) is disabled: supporting Sscounterenw requires S.");
    };
    if (sys_writable_hpm_counters[31 .. 3] & sys_scounteren_writable_bits[31 .. 3]) != sys_writable_hpm_counters[31 .. 3] then {
      valid = false;
      print_endline("The Sscounterenw extension is enabled but `scounteren` is not writable (via `base.scounteren_writable_bits`) for some supported HPM counters (specified in `base.writable_hpm_counters`).");
    };
  };
  if (config extensions.Shcounterenw.supported : bool) then {
    if not(config extensions.H.supported : bool) then {
      valid = false;
      print_endline("The Shcounterenw extension is enabled but the H extension is disabled: supporting Shcounterenw requires H.");
    };
    if (sys_writable_hpm_counters[31 .. 3] & sys_hcounteren_writable_bits[31 .. 3]) != sys_writable_hpm_counters[31 .. 3] then {
      valid = false;
      print_endline("The Shcounterenw extension is enabled but `hcounteren` is not writable (via `base.hcounteren_writable_bits`) for some supported HPM counters (specified in `base.writable_hpm_counters`).");
    };
  };
  if (config base.mcountinhibit.supported : bool) then {
    let inhibitable_counters : bits(32) = config base.mcountinhibit.writable_bits;
    if inhibitable_counters[1] == 0b1 then {
      valid = false;
      print_endline("Bit 1 of `base.mcountinhibit.writable_bits` is set; `mcountinhibit[1]` is read-only zero.");
    }
  };
  if (config extensions.Ssnpm.supported : bool) | (config extensions.Smmpm.supported : bool) | (config extensions.Smnpm.supported : bool) then {
    if xlen == 32 then {
      valid = false;
      print_endline("The Ssnpm, Smmpm and Smnpm extensions are not supported on RV32.");
    } else if (config extensions.Ssnpm.supported : bool) & not(config extensions.S.supported : bool) then {
      valid = false;
      print_endline("The Ssnpm extensions is enabled but supervisor mode (S) is disabled: supporting Ssnpm requires S.");
    } else if (config extensions.Smnpm.supported : bool) & not(config extensions.U.supported : bool) then {
      valid = false;
      print_endline("The Smnpm extension is enabled but user mode (U) is disabled: supporting Smnpm requires U.");
    } else match (config memory.invalid_physical_address : option(xlenbits)) {
        None() => (),
        Some(inv_addr) => {
          // If `memory.invalid_physical_address` is specified for use
          // when reporting invalid physical addresses in `xtval`, that
          // address should be a valid under pointer masking for each
          // supported `PMLEN`.
          let check_pmlen_7 : bool =
                               ((config extensions.Svbare.supported : bool) & (config extensions.Ssnpm.supported : bool) & (config extensions.Ssnpm.supported_pmlen_7 : bool))
                             | ((config extensions.Smnpm.supported : bool) & (config extensions.Smnpm.supported_pmlen_7 : bool))
                             | ((config extensions.Smmpm.supported : bool) & (config extensions.Smmpm.supported_pmlen_7 : bool));

          if check_pmlen_7 then {
            let Virtaddr(transformed_inv_addr) = pm_transform_PA(Virtaddr(inv_addr), 7);
            if transformed_inv_addr != inv_addr then {
              valid = false;
              print_endline("Pointer masking with PMLEN=7 is supported, but the specified `memory.invalid_physical_address` (" ^ bits_str(inv_addr) ^ ") is not invariant under this pointer masking (pointer masked value is " ^ bits_str(transformed_inv_addr) ^ ").");
            };
          };

          let check_pmlen_16 = ((config extensions.Svbare.supported : bool) & (config extensions.Ssnpm.supported : bool) & (config extensions.Ssnpm.supported_pmlen_16 : bool))
                             | ((config extensions.Smnpm.supported : bool) & (config extensions.Smnpm.supported_pmlen_16 : bool))
                             | ((config extensions.Smmpm.supported : bool) & (config extensions.Smmpm.supported_pmlen_16 : bool));
          if check_pmlen_16 then {
            let Virtaddr(transformed_inv_addr) = pm_transform_PA(Virtaddr(inv_addr), 16);
            if transformed_inv_addr != inv_addr then {
              valid = false;
              print_endline("Pointer masking with PMLEN=16 is supported, but the specified `memory.invalid_physical_address` (" ^ bits_str(inv_addr) ^ ") is not invariant under this pointer masking (pointer masked value is " ^ bits_str(transformed_inv_addr) ^ ").");
            };
          };
        },
    };
  };
  if (config extensions.Stateen.Smstateen.supported : bool) & not(config extensions.Zicsr.supported : bool) then {
    valid = false;
    print_endline("The Smstateen extension is enabled but Zicsr is disabled: supporting Smstateen requires Zicsr.");
  };
  if (config extensions.Stateen.Ssstateen.supported : bool) & not(config extensions.S.supported : bool) then {
    valid = false;
    print_endline("The Ssstateen extension is enabled but supervisor mode (S) is disabled: supporting Ssstateen requires S.");
  };
  if (config extensions.H.supported : bool) then {
    if base_E_enabled then {
      valid = false;
      print_endline("The H extension is enabled but the base integer ISA is E: supporting H requires I.");
    };
    if not(config extensions.S.supported : bool) then {
      valid = false;
      print_endline("The H extension is enabled but supervisor mode (S) is disabled: supporting H requires S.");
    };
    valid = valid & require_virtual_memory("H");
  };
  if (config extensions.Sscofpmf.supported : bool) & plat_hpmevent_width_bits > 56 then {
      valid = false;
      print_endline("The Sscofpmf extension is enabled and the event selector fields in `mhpmevent` CSRs have " ^ dec_str(plat_hpmevent_width_bits) ^ " implemented bits: this field cannot exceed 56 bits in width.");
  } else if not(config extensions.Sscofpmf.supported : bool) & xlen == 32 & plat_hpmevent_width_bits > 32 then {
      valid = false;
      print_endline("The `mhpmevent` CSRs have " ^ dec_str(plat_hpmevent_width_bits) ^ " implemented bits on RV32, but Sscofpmf is not enabled: this cannot exceed 32 without Sscofpmf being supported.");
  };
  if xlen == 32 then {
    if sys_hgatp_sv39x4_supported | sys_hgatp_sv48x4_supported | sys_hgatp_sv57x4_supported then {
      valid = false;
      print_endline("One or more of Sv39x4/Sv48x4/Sv57x4 is enabled: these are not supported on RV32.");
    };
  } else {
    if sys_hgatp_sv32x4_supported then {
      valid = false;
      print_endline("Sv32x4 is enabled: Sv32x4 is not supported on RV64.");
    };
  };
  // "For each supported virtual memory scheme SvNN supported in `satp`, the
  //  corresponding hgatp SvNNx4 mode must be supported."
  if (config extensions.Shgatpa.supported : bool) then {
    if not(config extensions.H.supported : bool) then {
      valid = false;
      print_endline("The Shgatpa extension is enabled but the H extension is disabled: supporting Shgatpa requires H.");
    };
    valid = valid & check_shgatpa_mode("Sv32", (config extensions.Sv32.supported : bool), sys_hgatp_sv32x4_supported);
    valid = valid & check_shgatpa_mode("Sv39", (config extensions.Sv39.supported : bool), sys_hgatp_sv39x4_supported);
    valid = valid & check_shgatpa_mode("Sv48", (config extensions.Sv48.supported : bool), sys_hgatp_sv48x4_supported);
    valid = valid & check_shgatpa_mode("Sv57", (config extensions.Sv57.supported : bool), sys_hgatp_sv57x4_supported);
  };
  if (config extensions.Shlcofideleg.supported : bool) then {
    if not(config extensions.H.supported : bool) then {
      valid = false;
      print_endline("The Shlcofideleg extension is enabled but the H extension is disabled: supporting Shlcofideleg requires H.");
    };
    if not(config extensions.Sscofpmf.supported : bool) then {
      valid = false;
      print_endline("The Shlcofideleg extension is enabled but the Sscofpmf extension is disabled: supporting Shlcofideleg requires Sscofpmf.");
    };
  };
  // "`htval` must be written with the faulting guest physical address in all
  //  circumstances permitted by the ISA."
  if (config extensions.Shtvala.supported : bool) then {
    if not(config extensions.H.supported : bool) then {
      valid = false;
      print_endline("The Shtvala extension is enabled but the H extension is disabled: supporting Shtvala requires H.");
    };
    if not(sys_guest_page_fault_writes_htval) then {
      valid = false;
      print_endline("The Shtvala extension is enabled but `extensions.H.guest_page_fault_writes_htval` is disabled: supporting Shtvala requires this option to be enabled.");
    };
  };
  if (config extensions.Shvstvecd.supported : bool) then {
    if not(config extensions.H.supported : bool) then {
      valid = false;
      print_endline("The Shvstvecd extension is enabled but the H extension is disabled: supporting Shvstvecd requires H.");
    };
    if not(config base.vstvec.direct.supported : bool) then {
      valid = false;
      print_endline("The Shvstvecd extension is enabled but `vstvec` does not support the `direct` mode (see `base.vstvec.direct.supported`).");
    };
  };
  // "If the Shvsatpa extension is implemented, all translation modes supported
  //  in `satp` must be supported in `vsatp`."
  if (config extensions.Shvsatpa.supported : bool) then {
    if not(config extensions.H.supported : bool) then {
      valid = false;
      print_endline("The Shvsatpa extension is enabled but the H extension is disabled: supporting Shvsatpa requires H.");
    };
    valid = valid & check_shvsatpa_mode("Sv32", (config extensions.Sv32.supported : bool), sys_vsatp_sv32_supported);
    valid = valid & check_shvsatpa_mode("Sv39", (config extensions.Sv39.supported : bool), sys_vsatp_sv39_supported);
    valid = valid & check_shvsatpa_mode("Sv48", (config extensions.Sv48.supported : bool), sys_vsatp_sv48_supported);
    valid = valid & check_shvsatpa_mode("Sv57", (config extensions.Sv57.supported : bool), sys_vsatp_sv57_supported);
  };
  // "The Augmented Hypervisor Extension, Sha, adds several minor features to
  //  the hypervisor extension. It depends on the following extensions: H,
  //  Ssstateen, Shcounterenw, Shvstvala, Shtvala, Shvstvecd, Shvsatpa, Shgatpa."
  if (config extensions.Sha.supported : bool) then {
    valid = valid & check_sha_dependency("H", (config extensions.H.supported : bool));
    valid = valid & check_sha_dependency("Ssstateen", (config extensions.Stateen.Ssstateen.supported : bool));
    valid = valid & check_sha_dependency("Shcounterenw", (config extensions.Shcounterenw.supported : bool));
    valid = valid & check_sha_dependency("Shgatpa", (config extensions.Shgatpa.supported : bool));
    valid = valid & check_sha_dependency("Shtvala", (config extensions.Shtvala.supported : bool));
    valid = valid & check_sha_dependency("Shvsatpa", (config extensions.Shvsatpa.supported : bool));
    valid = valid & check_sha_dependency("Shvstvala", (config extensions.Shvstvala.supported : bool));
    valid = valid & check_sha_dependency("Shvstvecd", (config extensions.Shvstvecd.supported : bool));
  };
  if (config extensions.Sscsrind.supported : bool) then {
    if not(config extensions.Zicsr.supported : bool) then {
      valid = false;
      print_endline("The Sscsrind extension is enabled but Zicsr is disabled: supporting Sscsrind requires Zicsr.");
    };
    if not(config extensions.S.supported : bool) then {
      valid = false;
      print_endline("The Sscsrind extension is enabled but S is disabled: supporting Sscsrind requires S.");
    }
  };
  if (config extensions.Smcsrind.supported : bool) then {
    if not(config extensions.Zicsr.supported : bool) then {
      valid = false;
      print_endline("The Smcsrind extension is enabled but Zicsr is disabled: supporting Smcsrind requires Zicsr.");
    };
    let miselectlen_nat : nat = miselectlen;
    if miselectlen_nat > xlen then {
      valid = false;
      print_endline("`extensions.Smcsrind.miselectlen` is " ^ dec_str(miselectlen) ^ " but cannot be greater than " ^ dec_str(xlen) ^ ".");
    }
  };
  if (config extensions.Sscsrind.supported : bool) | (config extensions.Smcsrind.supported : bool) then {
    let siselectlen_nat : nat = siselectlen;
    if siselectlen_nat < 12 | siselectlen_nat > xlen then {
      valid = false;
      print_endline("`extensions.Sscsrind.siselectlen` is " ^ dec_str(siselectlen) ^ " but cannot be greater than " ^ dec_str(xlen) ^ " nor less than 12.");
    }
  };
  if (config extensions.Smcdeleg.supported : bool) & not(config extensions.Ssccfg.supported : bool) then {
    valid = false;
    print_endline("The Smcdeleg extension is enabled but Ssccfg is disabled: Smcdeleg and Ssccfg must be supported together.");
  };
  if (config extensions.Ssccfg.supported : bool) & not(config extensions.Smcdeleg.supported : bool) then {
    valid = false;
    print_endline("The Ssccfg extension is enabled but Smcdeleg is disabled: Smcdeleg and Ssccfg must be supported together.");
  };
  if (config extensions.Ssccfg.supported : bool) & not(config extensions.S.supported : bool) then {
    valid = false;
    print_endline("The Ssccfg extension is enabled but S is disabled: supporting Ssccfg requires S.");
  };
  if (config extensions.Smcdeleg.supported : bool) & not(config extensions.Sscsrind.supported : bool) then {
    valid = false;
    print_endline("The Smcdeleg extension is enabled but Sscsrind is disabled: supporting Smcdeleg requires Sscsrind.");
  };
  if (config extensions.Smcdeleg.supported : bool) & not(config base.mcountinhibit.supported : bool) then {
    valid = false;
    print_endline("The Smcdeleg extension is enabled but `mcountinhibit` is disabled: supporting Smcdeleg requires `base.mcountinhibit.supported`.");
  };
  if (config extensions.Smcntrpmf.supported : bool) & not(config extensions.Zicntr.supported : bool) then {
    valid = false;
    print_endline("The Smcntrpmf extension is enabled but Zicntr is disabled: supporting Smcntrpmf requires Zicntr.");
  };
  if (config extensions.Sdtrig.supported : bool) then {
    if not(config extensions.Zicsr.supported : bool) then {
      valid = false;
      print_endline("The Sdtrig extension is enabled but Zicsr is disabled: supporting Sdtrig requires Zicsr.");
    };
    if num_triggers == 0 then {
      valid = false;
      print_endline("The Sdtrig extension is supported but `num_triggers` is 0: supporting Sdtrig requires at least 1 trigger.");
    } else if num_triggers > max_num_triggers then {
      valid = false;
      print_endline("This model does not support more than " ^ dec_str(max_num_triggers) ^ " for Sdtrig.");
    } else {
      valid = valid & check_triggers_layout(configured_triggers, 0, zeros());
    };

    if (config extensions.Sdtrig.hcontext.supported : bool) & not(config extensions.H.supported : bool) then {
      valid = false;
      print_endline("The `hcontext` CSR is supported but the H extension is not: `hcontext` requires H to be supported.");
    };
    if (config extensions.Sdtrig.hcontext.supported : bool) & not(config extensions.Sdtrig.mcontext.supported : bool) then {
      valid = false;
      print_endline("The `hcontext` CSR is supported but the `mcontext` CSR is not: `hcontext` requires `mcontext` to be supported.");
    };

    if (config extensions.Sdtrig.breakpoint_reentrancy : Sdtrig_breakpoint_reentrancy == Use_tcontrol) then {
      let medelegation = Mk_Medeleg(config base.medeleg.delegatable_bits);
      if medelegation[Breakpoint] != 0b0 then {
        valid = false;
        print_endline("Bit 3 (Breakpoint) in `base.medeleg.delegatable_bits` is set, but `extensions.Sdtrig.breakpoint_reentrancy` is set to `Use_tcontrol`: `tcontrol`-based reentrancy control hardwires this bit to 0.");
      };
      if not(config extensions.Sdtrig.tcontrol.supported : bool) then {
        valid = false;
        print_endline("`extensions.Sdtrig.breakpoint_reentrancy` is set to `Use_tcontrol` but `extensions.Sdtrig.tcontrol.supported` is false: tcontrol-based reentrancy control requires the `tcontrol` CSR.");
      };
    };

    if not(config extensions.Sdtrig.textra.supported : bool) then {
      if triggers_use_textra(configured_triggers) then {
        valid = false;
        print_endline("`extensions.Sdtrig.textra` is disabled but at least one of the triggers in `extensions.Sdtrig.triggers` uses `textra`.");
      }
    } else {
      let mhvalue_max : nat = if xlen == 32 then 6 else 13;
      if sdtrig_mhvalue_len > mhvalue_max then {
        valid = false;
        print_endline("`extensions.Sdtrig.textra.mhvalue_len` is " ^ dec_str(sdtrig_mhvalue_len) ^ " but cannot be greater than " ^ dec_str(mhvalue_max) ^ " on " ^ (if xlen == 32 then "RV32." else "RV64."));
      };
      let svalue_max : nat = if xlen == 32 then 16 else 32;
      if sdtrig_svalue_len > svalue_max then {
        valid = false;
        print_endline("`extensions.Sdtrig.textra.svalue_len` is " ^ dec_str(sdtrig_svalue_len) ^ " but cannot be greater than " ^ dec_str(svalue_max) ^ " on " ^ (if xlen == 32 then "RV32." else "RV64."));
      };
    };

    let reserved_interrupt_mask : xlenbits = zero_extend(0xc111);
    valid = valid & check_trigger_configs(0, configured_triggers, reserved_interrupt_mask);

    if triggers_have_mcontrol6(configured_triggers) then {
      let max_chain_length = config extensions.Sdtrig.mcontrol6.max_chain_length : nat;
      if max_chain_length > num_triggers then {
        valid = false;
        print_endline("`extensions.Sdtrig.mcontrol6.max_chain_length` is set to " ^ dec_str(max_chain_length) ^ " which exceeds the number of triggers (" ^ dec_str(num_triggers) ^ ".");
      };
    };
  };

  valid
}

private function check_extension_param_constraints() -> bool = {
  var valid : bool = true;
  if (config extensions.Zic64b.supported : bool) & (plat_cache_block_size_exp != 6) then {
    valid = false;
    print_endline("The Zic64b extension is enabled but the cache block size is not 64 bytes.");
  };
  let min_rss_exp = log2_xlen - 3;
  if ((config extensions.A.supported : bool) | (config extensions.Zalrsc.supported : bool)) & (plat_reservation_set_size_exp < min_rss_exp) then {
    valid = false;
    print_endline("The A or Zalrsc extensions are enabled, but the reservation set size of 2^" ^ dec_str(plat_reservation_set_size_exp) ^
                  " is too small; it should be at least 2^" ^ dec_str(min_rss_exp) ^
                  " for the LR/SC operands on this platform.");
  };
  if (config extensions.Zicclsm.supported : bool) then {
    if misaligned_exception_is_access_fault((config memory.misaligned.exceptions : GlobalMisalignedExceptions).load_store) then {
      valid = false;
      print_endline("The Zicclsm extension is enabled, but misaligned scalar loads/stores raise access faults before address translation (as per `memory.misaligned.exceptions.load_store`); Zicclsm requires no exceptions or only misaligned exceptions for such accesses.");
    };
    if misaligned_exception_is_access_fault((config memory.misaligned.exceptions : GlobalMisalignedExceptions).vector) then {
      valid = false;
      print_endline("The Zicclsm extension is enabled, but misaligned vector loads/stores raise access faults before address translation (as per `memory.misaligned.exceptions.vector`); Zicclsm requires no exceptions or only misaligned exceptions for such accesses.");
    };
  };
  if (config extensions.S.supported : bool) then {
    let medelegation = Mk_Medeleg(config base.medeleg.delegatable_bits);
    if medelegation[Double_Trap] != 0b0 then {
      valid = false;
      print_endline("Bit 16 (Double Trap) in `base.medeleg.delegatable_bits` is set; Double Trap cannot be delegated.");
    };
    if medelegation[MEnvCall] != 0b0 then {
      valid = false;
      print_endline("Bit 11 (Environment call from M-mode) in `base.medeleg.delegatable_bits` is set; this environment call cannot be delegated.");
    };
    if medelegation[Software_Check] != 0b0 & priv_isa_version < Privileged_ISA_1_13 & not(config extensions.Zicfiss.supported : bool) & not(config extensions.Zicfilp.supported : bool) then {
      valid = false;
      print_endline("Bit 18 (Software Check) in `base.medeleg.delegatable_bits` is set, but the software-check exception requires privileged ISA version 1.13 or later, or Zicfilp or Zicfiss support.");
    };
    if medelegation[Hardware_Error] != 0b0 & priv_isa_version < Privileged_ISA_1_13 then {
      valid = false;
      print_endline("Bit 19 (Hardware Error) in `base.medeleg.delegatable_bits` is set, but the hardware-error exception requires privileged ISA version 1.13 or later.");
    };
    if (medelegation.bits & reserved_exception_mask()) != zeros() then {
      valid = false;
      print_endline("Bits for reserved exceptions are set in `base.medeleg.delegatable_bits`.");
    };

    let midelegation = Mk_Minterrupts(config base.mideleg.delegatable_bits);
    // Ignore bits set for interrupts designated for platform use.
    let reserved_interrupt_mask : xlenbits = zero_extend(0xC555);
    if (midelegation.bits & reserved_interrupt_mask) != zeros() then {
      valid = false;
      print_endline("Bits for reserved interrupts are set in `base.mideleg.delegatable_bits`.");
    };

    let mideleg_ro_one = Mk_Minterrupts(config base.mideleg.read_only_one_bits);
    // "an implementation shall not fix as read-only one any bits of mideleg
    // corresponding to machine-level interrupts (but may do so for
    // lower-level interrupts)."
    if mideleg_ro_one[MEI] != 0b0 | mideleg_ro_one[MTI] != 0b0 | mideleg_ro_one[MSI] != 0b0 then {
      valid = false;
      print_endline("Bits for machine-level interrupts are set in `base.mideleg.read_only_one_bits`; these bits cannot be read-only one.");
    };
    // The reserved interrupt mask also covers the VS-level interrupt
    // bits, whose read-only-one behaviour is governed by the H extension.
    if (mideleg_ro_one.bits & reserved_interrupt_mask) != zeros() then {
      valid = false;
      print_endline("Bits for reserved or VS-level interrupts are set in `base.mideleg.read_only_one_bits`.");
    };
    if mideleg_ro_one[LCOFI] != 0b0 & not(config extensions.Sscofpmf.supported : bool) then {
      valid = false;
      print_endline("Bit 13 (LCOFI) in `base.mideleg.read_only_one_bits` is set, but the Sscofpmf extension is not supported.");
    };

    // Sstc implies supervisor timer interrupts should be supported.
    if (config extensions.Sstc.supported : bool) then {
      if not(config extensions.S.interrupts.timer.supported : bool) then {
        valid = false;
        print_endline("Supervisor timer interrupts are disabled in `extensions.S.interrupts.timer` but the Sstc extension is enabled: Sstc requires supervisor-mode timer interrupts to be supported.");
      }
    }
  };
  if (config extensions.H.supported : bool) then {
    let geilen_nat : nat = geilen;
    if geilen_nat > xlen - 1 then {
      valid = false;
      print_endline("`extensions.H.geilen` is " ^ dec_str(geilen) ^ " but cannot be greater than " ^ dec_str(xlen - 1) ^ " for RV" ^ dec_str(xlen) ^ ".");
    };
    if mtval_is_readonly_zero() then {
      valid = false;
      print_endline("The hypervisor extension (H) is enabled but `mtval` is read-only zero (`base.xtval_non_zero.*` are all false)): H requires that `mtval` cannot be read-only zero.");
    };
  };
  if not(sys_enable_writable_fiom) then {
    if xlen == 64 & (config extensions.Sv39.supported : bool) then {
      valid = false;
      print_endline("`base.writable_fiom` is false but Sv39 is supported: FIOM may only be read-only zero when satp.MODE is always Bare.");
    }
    else if xlen == 32 & (config extensions.Sv32.supported : bool) then {
      valid = false;
      print_endline("`base.writable_fiom` is false but Sv32 is supported: FIOM may only be read-only zero when satp.MODE is always Bare.");
    }
  };
  if not(config extensions.H.hedeleg_zero_writable : bool) & (config extensions.H.supported : bool) & not(config extensions.Zca.supported : bool) then {
    valid = false;
    print_endline("extensions.H.hedeleg_zero_writable is false but IALIGN=32 (Zca is disabled): hedeleg[0] must be writable when IALIGN=32.")
  };

  valid
}

// A bit for a feature the hart does not support must be read-only zero.
private function check_stateen_bit_feature(name : string, c : CSRBitConfig, feature_supported : bool) -> bool = {
  if c != CSRBit_ReadOnlyZero & not(feature_supported) then {
    print_endline("Stateen " ^ name ^ " is not read-only zero but the feature it controls is not supported: bits for unsupported features must be read-only zero.");
    return false;
  };
  true
}

private function check_stateen_config() -> bool = {
  if not(config extensions.Stateen.Smstateen.supported : bool) & not(config extensions.Stateen.Ssstateen.supported : bool) then return true;
  var valid : bool = true;
  if (mstateen0_se0 == CSRBit_ReadOnlyZero | mstateen1_se1 == CSRBit_ReadOnlyZero |
      mstateen2_se2 == CSRBit_ReadOnlyZero | mstateen3_se3 == CSRBit_ReadOnlyZero) & hartSupports(Ext_H) then {
    valid = false;
    print_endline("Stateen bit 63 of mstateen0, mstateen1, mstateen2 or mstateen3 is read-only zero but H extension is supported: bit 63 must not be read-only zero when H is implemented.");
  };
  // TODO: Update when Zcmt is implemented
  if mstateen0_se0 == CSRBit_ReadOnlyZero &
     ((config extensions.Zfinx.supported : bool & sstateen0_fcsr != CSRBit_ReadOnlyZero & mstateen0_fcsr != CSRBit_ReadOnlyZero) |
      (sstateen0_c != CSRBit_ReadOnlyZero & mstateen0_c != CSRBit_ReadOnlyZero)) then {
    valid = false;
    print_endline("Stateen mstateen0.SE0 is read-only zero but sstateen0 is not all read-only zero: SE0 must not be read-only zero.");
  };
  // A bit can only be read-only one in hstateen0 if it is read-only one in mstateen0.
  if hartSupports(Ext_Smstateen) &
     ((hstateen0_envcfg == CSRBit_ReadOnlyOne & mstateen0_envcfg != CSRBit_ReadOnlyOne) | (hstateen0_context == CSRBit_ReadOnlyOne & mstateen0_context != CSRBit_ReadOnlyOne) |
      (hstateen0_fcsr == CSRBit_ReadOnlyOne & mstateen0_fcsr != CSRBit_ReadOnlyOne) | (hstateen0_c == CSRBit_ReadOnlyOne & mstateen0_c != CSRBit_ReadOnlyOne) |
      (hstateen0_csrind == CSRBit_ReadOnlyOne & mstateen0_csrind != CSRBit_ReadOnlyOne)) then {
    valid = false;
    print_endline("Stateen hstateen0 has a read-only one bit that is not read-only one in mstateen0.");
  };
  // A bit can only be read-only one in sstateen0 if it is read-only one in mstateen0 and hstateen0.
  if (sstateen0_fcsr == CSRBit_ReadOnlyOne & ((hartSupports(Ext_Smstateen) & mstateen0_fcsr != CSRBit_ReadOnlyOne) | (hartSupports(Ext_H) & hstateen0_fcsr != CSRBit_ReadOnlyOne))) |
     (sstateen0_c == CSRBit_ReadOnlyOne & ((hartSupports(Ext_Smstateen) & mstateen0_c != CSRBit_ReadOnlyOne) | (hartSupports(Ext_H) & hstateen0_c != CSRBit_ReadOnlyOne))) then {
    valid = false;
    print_endline("Stateen sstateen0 has a read-only one bit that is not read-only one in mstateen0 and hstateen0.");
  };
  if hartSupports(Ext_Smstateen) then {
    valid = check_stateen_bit_feature("mstateen0.ENVCFG",  mstateen0_envcfg,  hartSupports(Ext_S)) & valid;
    valid = check_stateen_bit_feature("mstateen0.CSRIND",  mstateen0_csrind,  (hartSupports(Ext_Sscsrind) | hartSupports(Ext_Smcsrind)) & hartSupports(Ext_S)) & valid;
    valid = check_stateen_bit_feature("mstateen0.CONTEXT", mstateen0_context, hartSupports(Ext_Sdtrig) & (sdtrig_has_scontext | sdtrig_has_hcontext)) & valid;
    valid = check_stateen_bit_feature("mstateen0.P1P13",   mstateen0_p1p13,   delegh_csrs_are_defined & hartSupports(Ext_H) & xlen == 32) & valid;
    valid = check_stateen_bit_feature("mstateen0.SRMCFG",  mstateen0_srmcfg,  hartSupports(Ext_Ssqosid)) & valid;
    valid = check_stateen_bit_feature("mstateen0.FCSR",    mstateen0_fcsr,    hartSupports(Ext_Zfinx)) & valid;
  };
  if hartSupports(Ext_H) then {
    valid = check_stateen_bit_feature("hstateen0.CSRIND",  hstateen0_csrind,  (hartSupports(Ext_Sscsrind) | hartSupports(Ext_Smcsrind)) & hartSupports(Ext_S)) & valid;
    valid = check_stateen_bit_feature("hstateen0.CONTEXT", hstateen0_context, hartSupports(Ext_Sdtrig) & sdtrig_has_scontext) & valid;
    valid = check_stateen_bit_feature("hstateen0.FCSR",    hstateen0_fcsr,    hartSupports(Ext_Zfinx)) & valid;
  };
  if hartSupports(Ext_S) then
    valid = check_stateen_bit_feature("sstateen0.FCSR",    sstateen0_fcsr,    hartSupports(Ext_Zfinx)) & valid;
  valid
}

private function check_mmio_devices() -> bool = {
  var valid : bool = true;
  if (config platform.simple_interrupt_generator.supported : bool) & plat_sig_base[1 .. 0] != zeros() then {
    valid = false;
    print_endline("platform.simple_interrupt_generator.base is not 4-byte aligned.");
  };
  if (config extensions.Zicntr.supported : bool) then {
    // Require a source of time for the RDTIME instruction; currently, this is the CLINT.
    if not(config platform.clint.supported : bool) then {
      valid = false;
      print_endline("Zicntr is enabled but there is no source of time: a source of time (currently only `platform.clint.supported`) must be enabled.");
    };
  };
  if (config platform.clint.supported : bool) then {
    let hartid : int = config platform.hartid;
    if hartid >= 4095 then {
      // This is a borderline case: the hart will not receive interrupts, but otherwise the configuration is valid,
      // so print a warning.
      print_endline("Warning: platform.hartid is " ^ dec_str(hartid) ^ ", which is out-of-range for the CLINT, which serves harts 0 through 4094; the hart will not receive interrupts from the CLINT.");
    };
  };
  valid
}

private function check_mstatus_fields() -> bool = {
  var valid : bool = true;

  let legal_fs : ExtContextPolicy = config base.mstatus.fs_legal_states;
  if (config extensions.Zfinx.supported : bool) then {
    if legal_fs != ExtContext_Off then {
      valid = false;
      print_endline("The Zfinx extension is enabled but `base.mstatus.fs_legal_states` is not set to `ExtContext_Off`: `mstatus.FS` needs to be read-only zero (i.e. `base.mstatus.fs_legal_states` should be set to `ExtContext_Off`).")
    }
  } else if (config extensions.F.supported : bool) then {
    if legal_fs == ExtContext_Off then {
      valid = false;
      print_endline("The F extension is enabled but `base.mstatus.fs_legal_states` is set to `ExtContext_Off`, which makes `mstatus.FS` read-only zero: it cannot be read-only zero.")
    }
  } else if not(config extensions.S.supported : bool) then {
    if legal_fs != ExtContext_Off then {
      valid = false;
      print_endline("Both supervisor mode (S) and the F extension are not enabled, but `base.mstatus.fs_legal_states` is not set to `ExtContext_Off`; i.e. `mstatus.FS` is not read-only zero: it should be read-only zero.");
    }
  };

  let legal_vs : ExtContextPolicy = config base.mstatus.vs_legal_states;
  if vector_support_level >= Integer then {
    if legal_vs == ExtContext_Off then {
      valid = false;
      print_endline("The vector registers are enabled but `base.mstatus.vs_legal_states` is set to `ExtContext_Off`, which makes `mstatus.VS` read-only zero: it cannot be read-only zero.");
    }
  } else if not(config extensions.S.supported : bool) then {
    if legal_vs != ExtContext_Off then {
      valid = false;
      print_endline("Both supervisor mode (S) and the vector registers are not enabled, but `base.mstatus.vs_legal_states` is not set to `ExtContext_Off`; i.e. `mstatus.VS` is not read-only zero: it should be read-only zero.");
    }
  };

  valid
}

private function check_physaddr_bits() -> bool = {
  let physaddr_bits_nat : nat = physaddr_bits;
  if physaddr_bits_nat > 64 then {
    print_endline("`memory.physaddr_bits` is " ^ dec_str(physaddr_bits) ^ " but cannot be greater than 64.");
    false
  } else if physaddr_bits_nat > 34 & xlen == 32 then {
    print_endline("`memory.physaddr_bits` is " ^ dec_str(physaddr_bits) ^ " but cannot be greater than 34 for RV32.");
    false
  } else if physaddr_bits_nat > 32 & xlen == 32 & not(config extensions.Sv32.supported : bool) then {
    print_endline("`memory.physaddr_bits` is " ^ dec_str(physaddr_bits) ^ " but Sv32 is disabled: values greater than 32 requires Sv32 to be enabled.");
    false
  } else if physaddr_bits_nat < 13 then {
    print_endline("`memory.physaddr_bits` is " ^ dec_str(physaddr_bits) ^ " but values smaller than 13 are not supported.");
    false
  } else { true }
}

private function check_version_constraints() -> bool = {
  var valid : bool = true;

  // The internal variables are used here rather than the `config` constructs due to their non-trivial types.
  if (sys_pmp_count > 16 & priv_isa_version < Privileged_ISA_1_12) then {
    valid = false;
    print_endline("More than 16 PMP registers are specified, but the privileged ISA version is set to " ^
                  privileged_isa_version_name(priv_isa_version) ^ " which only allows 16 PMP registers.");
  };

  valid
}

// Checks for selector-value validity are done in C++ for efficiency
// since Sail does not have a `set` type.
val validate_event_selectors = pure {cpp:"validate_event_selectors"} : unit -> bool
// Ignore on other targets
function validate_event_selectors() = true

private function check_platform_constraints() -> bool =
  validate_event_selectors()

function config_is_valid() -> bool = {
    check_privs()
  & check_tvecs()
  & check_mutable_misa()
  & check_mstatus_fields()
  & check_physaddr_bits()
  & check_mmu_config()
  & check_mem_layout()
  & check_mmio_devices()
  & check_vlen_elen()
  & check_vext_config()
  & check_pmp()
  & check_misc_extension_dependencies()
  & check_extension_param_constraints()
  & check_version_constraints()
  & check_platform_constraints()
  & check_stateen_config()
}
