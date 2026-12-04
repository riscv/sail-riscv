// =======================================================================================
// This Sail RISC-V architecture model, comprising all files and
// directories except where otherwise noted is subject the BSD
// two-clause license in the LICENSE file.
//
// SPDX-License-Identifier: BSD-2-Clause
// =======================================================================================

// ******************************************************************************
// This file implements functions used by vector instructions.
// ******************************************************************************

// Vector mask mapping
mapping maybe_vmask : string <-> bits(1) = {
  ""              <-> 0b1, // unmasked by default
  sep() ^ "v0.t"  <-> 0b0
}

let vstart_arith_zero_required : bool = config extensions.V.vstart.zero_required.arith
let vstart_scalar_move_zero_required : bool = config extensions.V.vstart.zero_required.scalar_move

// Returns true if the instruction should raise an illegal instruction
// exception due to a non-zero vstart, depending on the instruction class.
//
// VSTART_ARITH       - Standard arithmetic instructions. The model never
//                  produces a non-zero vstart for these instructions, so
//                  the spec permits trapping on a non-zero vstart. This
//                  is configurable via `extensions.V.vstart.zero_required.arith`.
//
// VSTART_LOAD_STORE  - Memory instructions (loads, stores, segment, indexed,
//                  fault-only-first, whole-register, and mask load/store).
//                  Any in-bounds vstart is allowed since vstart is required
//                  for trap resumption; only an out-of-bounds vstart (greater
//                  than the largest element index) traps. Not configurable.
//
// VSTART_SCALAR_MOVE - Scalar move instructions (vmv.x.s, vmv.s.x, vfmv.f.s,
//                  vfmv.s.f). Both trapping and not trapping on a non-zero
//                  vstart are permitted, see https://github.com/riscv/riscv-isa-manual/issues/2564
//                  Configurable via `extensions.V.vstart.zero_required.scalar_move`
//
// VSTART_MANDATORY   - Instructions where the spec explicitly requires an
//                  illegal instruction exception when vstart is non-zero:
//                  all reductions, vcompress, vcpop.m, vfirst.m,
//                  vmsbf/sif/sof.m, and viota.m. Always traps, not
//                  configurable.
//
// num_elem is what get_num_elem returned, and EMUL_pow is the EMUL used
// to compute it. A vstart past the largest element index (VLMAX - 1) is
// reserved. We need EMUL_pow to work out VLMAX when LMUL is fractional.
function illegal_vstart(cls : vstart_class, num_elem : nat, EMUL_pow : int) -> bool = {
  let vs = unsigned(vstart);
  // For fractional LMUL, get_num_elem returns a whole register of elements,
  // which is bigger than VLMAX, so divide to get VLMAX. When EMUL_pow >= 0,
  // num_elem already equals VLMAX and we use it as-is.
  let VLMAX = if EMUL_pow >= 0 then num_elem else num_elem / (2 ^ (0 - EMUL_pow));
  // An out-of-bounds vstart (>= VLMAX) is reserved. The spec recommends but
  // does not require trapping, whether it traps is configurable.
  let out_of_bounds : bool = match vstart_reserved_behavior {
    Vstart_Illegal => vs >= VLMAX,
    Vstart_Ignore  => false,
  };
  match cls {
    // Out-of-bounds vstart traps per config, in-bounds non-zero traps per config.
    VSTART_ARITH       => out_of_bounds | (vstart_arith_zero_required & vs != 0),
    VSTART_LOAD_STORE  => out_of_bounds,
    VSTART_SCALAR_MOVE => out_of_bounds | (vstart_scalar_move_zero_required & vs != 0),
    VSTART_MANDATORY   => vs != 0
  }
}

// Check for valid EEW and EMUL values in:
//
// 1. vector widening/narrowing instructions
// 2. vector load/store instructions
function valid_eew_emul(EEW : nat, EMUL_pow : int) -> bool = {
  EEW >= 8 & EEW <= elen & EMUL_pow >= -3 & EMUL_pow <= 3
}

// Check for valid vtype setting
//
// 1. If the vill bit is set, then any attempt to execute a vector instruction that depends upon vtype will raise an illegal instruction exception.
// 2. vset{i}vl{i} and whole-register loads, stores, and moves do not depend upon vtype.
function valid_vtype() -> bool = {
  vtype[vill] == 0b0
}

// Check for valid destination register when vector masking is enabled:
// The destination vector register group for a masked vector instruction
// cannot overlap the source mask register (v0),
// unless the destination vector register is being written with a mask value (e.g., compares)
// or the scalar result of a reduction.
function valid_rd_mask(rd : vregidx, vm : bits(1)) -> bool = {
  vm != 0b0 | rd != zvreg
}

// Check that a vector register number for a vector register group is
// a multiple of its EMUL. Fractional EMULs are rounded up to 1.
function valid_reg_group(r : vregidx, EMUL_pow : int) -> bool =
  (unsigned(vregidx_bits(r)) % (2 ^ max(EMUL_pow, 0))) == 0

// For whole register loads/stores: "The nf field encodes how many
// vector registers to load and store using the NFIELDS encoding. The
// encoded number of registers must be a power of 2 and the vector
// register numbers must be aligned as with a vector register group,
// otherwise the instruction encoding is reserved."
function valid_whole_register(r : vregidx, nf : nfields_pow2) -> bool = {
  unsigned(vregidx_bits(r)) % nf == 0
}

// Check for valid register overlap in vector widening, narrowing and compare
// instructions, including vmadc/vmsbc:
//
// In a widening instruction, the overlap is valid only in the highest-numbered part
// of the destination register group, and the source EMUL is at least 1.
// In a narrowing instruction, the overlap is valid only in the lowest-numbered part
// of the source register group.
// This also checks that the source and destination register groups are valid.
function valid_reg_overlap(rs : vregidx, rd : vregidx, EMUL_pow_rs : int, EMUL_pow_rd : int) -> bool = {
  let rs_group = 2 ^ max(EMUL_pow_rs, 0);
  let rd_group = 2 ^ max(EMUL_pow_rd, 0);
  let rs_int = unsigned(vregidx_bits(rs));
  let rd_int = unsigned(vregidx_bits(rd));

  if rs_int % rs_group != 0 | rd_int % rd_group != 0
  then return false;

  if EMUL_pow_rs < EMUL_pow_rd then {
    (rs_int + rs_group <= rd_int) | (rs_int >= rd_int + rd_group) |
    ((rs_int + rs_group == rd_int + rd_group) & (EMUL_pow_rs >= 0))
  } else if EMUL_pow_rs > EMUL_pow_rd then {
    (rd_int <= rs_int) | (rd_int >= rs_int + rs_group)
  } else true;
}

function valid_disjoint_reg_groups(rs : vregidx, rd : vregidx, EMUL_pow_rs : int, EMUL_pow_rd : int) -> bool = {
  let rs_group = 2 ^ max(EMUL_pow_rs, 0);
  let rd_group = 2 ^ max(EMUL_pow_rd, 0);
  let rs_int = unsigned(vregidx_bits(rs));
  let rd_int = unsigned(vregidx_bits(rd));

  if rs_int % rs_group != 0 | rd_int % rd_group != 0
  then return false;

  rs_int + rs_group <= rd_int | rd_int + rd_group <= rs_int
}

// Check for valid overlaps in segmented instructions that have an additional number of data fields
function valid_disjoint_reg_groups_segmented(rs : vregidx, rd : vregidx, EMUL_pow_rs : int, EMUL_pow_rd : int, data_fields: nfields) -> bool = {
  let rs_group = 2 ^ max(EMUL_pow_rs, 0);
  let rd_group = 2 ^ max(EMUL_pow_rd, 0);
  let rs_int = unsigned(vregidx_bits(rs));
  let rd_int = unsigned(vregidx_bits(rd));

  if rs_int % rs_group != 0 | rd_int % rd_group != 0
  then return false;

  rs_int + rs_group <= rd_int | rd_int + rd_group * data_fields <= rs_int
}

// Check for valid overlaps between source register groups: overlaps
// are not allowed if the EEWs are different for the two groups; a
// mask register is considered to have EEW of 1. This also checks if
// the register groups are valid.
function valid_src_overlap(rs1 : vregidx, EEW_rs1 : nat, EMUL_pow_rs1 : int,
                           rs2 : vregidx, EEW_rs2 : nat, EMUL_pow_rs2 : int) -> bool = {
  let rs1_group = 2 ^ max(EMUL_pow_rs1, 0);
  let rs2_group = 2 ^ max(EMUL_pow_rs2, 0);
  let rs1_int = unsigned(vregidx_bits(rs1));
  let rs2_int = unsigned(vregidx_bits(rs2));

  if rs1_int % rs1_group != 0 | rs2_int % rs2_group != 0
  then return false;

  if EEW_rs1 == EEW_rs2 then return true;

  rs1_int + rs1_group <= rs2_int | rs2_int + rs2_group <= rs1_int
}

// Check for Source-EEW overlap against every field of a `data_fields` segment.
// Same-EEW overlap is allowed; any other overlap is reserved.
function valid_src_overlap_segmented(rs1 : vregidx, EEW_rs1 : nat, EMUL_pow_rs1 : int,
                                     rs2 : vregidx, EEW_rs2 : nat, EMUL_pow_rs2 : int,
                                     data_fields : nfields) -> bool =
  if EEW_rs1 == EEW_rs2
  then valid_reg_group(rs1, EMUL_pow_rs1) & valid_reg_group(rs2, EMUL_pow_rs2)
  else valid_disjoint_reg_groups_segmented(rs1, rs2, EMUL_pow_rs1, EMUL_pow_rs2, data_fields)

// Check for valid overlaps between a source register group and the v0
// mask register; this is a specialization of `valid_src_overlap` for
// the mask register.
// TODO: `EEW_rs` is always != 1, but this is unfortunately not
// guaranteed by the `nat` type.  Once the type of `EEW_rs` is made
// `sew_bitsize` or similar, the assert could be removed.
function valid_vm_src_overlap(vm : bits(1), rs : vregidx, EEW_rs : nat) -> bool = {
  assert(EEW_rs != 1);
  vm != 0b0 | rs != zvreg
}

// Check for valid register grouping in vector segment load/store instructions:
// The EMUL of load vd or store vs3 times the number of fields per segment
// must not be larger than 8. (EMUL * NFIELDS <= 8)
function valid_segment_group_size(nf : nfields, EMUL_pow : int) -> bool = {
  if EMUL_pow < 0 then nf / (2 ^ (0 - EMUL_pow)) <= 8
  else nf * 2 ^ EMUL_pow <= 8
}

// A segment load/store uses NFIELDS register groups of ceil(EMUL) registers
// each, starting at reg. If those would run past v31 the encoding is
// reserved, so check the last register stays in range.
function valid_segment_group_without_overflow(reg : vregidx, nf : nfields, EMUL_pow : int) -> bool = {
  let EMUL_reg = 2 ^ max(EMUL_pow, 0);
  unsigned(vregidx_bits(reg)) + nf * EMUL_reg <= 32
}

/// "VSMUL.VX and VSMUL.VV are not included in EEW=64 in Zve64*."
function valid_wide_vvtype(vvtype : vvfunct6) -> bool =
  match vvtype {
    VV_VSMUL => hartSupports(Ext_V) & (misa[V] == 0b1) & currentlyEnabled(Ext_Zvl128b),
    _        => true,
  }
function valid_wide_vxtype(vxtype : vxfunct6) -> bool =
  match vxtype {
    VX_VSMUL => hartSupports(Ext_V) & (misa[V] == 0b1) & currentlyEnabled(Ext_Zvl128b),
    _        => true,
  }

/// The vmulh integer multiply variants that return the high word of the product (vmulh.vv, vmulh.vx, vmulhu.vv, vmulhu.vx,
/// vmulhsu.vv, vmulhsu.vx) are not included for EEW=64 in Zve64*.
function valid_wide_mvvtype(mvvtype : mvvfunct6) -> bool =
  match mvvtype {
    MVV_VMULH   => hartSupports(Ext_V) & (misa[V] == 0b1) & currentlyEnabled(Ext_Zvl128b),
    MVV_VMULHU  => hartSupports(Ext_V) & (misa[V] == 0b1) & currentlyEnabled(Ext_Zvl128b),
    MVV_VMULHSU => hartSupports(Ext_V) & (misa[V] == 0b1) & currentlyEnabled(Ext_Zvl128b),
    _           => true,
  }
function valid_wide_mvxtype(mvxtype : mvxfunct6) -> bool =
  match mvxtype {
    MVX_VMULH   => hartSupports(Ext_V) & (misa[V] == 0b1) & currentlyEnabled(Ext_Zvl128b),
    MVX_VMULHU  => hartSupports(Ext_V) & (misa[V] == 0b1) & currentlyEnabled(Ext_Zvl128b),
    MVX_VMULHSU => hartSupports(Ext_V) & (misa[V] == 0b1) & currentlyEnabled(Ext_Zvl128b),
    _           => true,
  }

// Check vector floating-point conversions.
function valid_single_width_fp_conversion(_cvt : vfunary0) -> bool =
  if get_altfmt() then false
  else (currentlyEnabled(Ext_Zvfh)   & get_sew() == 16)
    |  (currentlyEnabled(Ext_Zve32f) & get_sew() == 32)
    |  (currentlyEnabled(Ext_Zve64d) & get_sew() == 64)

function valid_widening_fp_conversion(cvt : vfwunary0) -> bool =
  if get_altfmt() then {
    match get_sew() {
      8  => cvt == FWV_CVT_F_XU | cvt == FWV_CVT_F_X,
      16 => cvt == FWV_CVT_F_F,
      _  => false
    }
  } else {
    match cvt {
      FWV_CVT_F_F  => (currentlyEnabled(Ext_Zvfhmin) & get_sew() == 16)
                    | (currentlyEnabled(Ext_Zve64d)  & get_sew() == 32),
      FWV_CVT_F_XU => (currentlyEnabled(Ext_Zvfh)    & get_sew() == 8)
                    | (currentlyEnabled(Ext_Zve32f)  & get_sew() == 16)
                    | (currentlyEnabled(Ext_Zve64d)  & get_sew() == 32),
      FWV_CVT_F_X  => (currentlyEnabled(Ext_Zvfh)    & get_sew() == 8)
                    | (currentlyEnabled(Ext_Zve32f)  & get_sew() == 16)
                    | (currentlyEnabled(Ext_Zve64d)  & get_sew() == 32),
      _            => (currentlyEnabled(Ext_Zvfh)    & get_sew() == 16)
                    | (currentlyEnabled(Ext_Zve64f)  & get_sew() == 32)
    }
  }

function valid_narrowing_fp_conversion(cvt : vfnunary0) -> bool =
  if get_altfmt() then {
    match get_sew() {
      8  => cvt == FNV_CVT_XU_F | cvt == FNV_CVT_X_F | cvt == FNV_CVT_RTZ_XU_F | cvt == FNV_CVT_RTZ_X_F,
      16 => cvt == FNV_CVT_F_F | cvt == FNV_CVT_ROD_F_F,
      _  => false
    }
  } else {
    match cvt {
      FNV_CVT_F_F     => (currentlyEnabled(Ext_Zvfhmin) & get_sew() == 16)
                       | (currentlyEnabled(Ext_Zve64d)  & get_sew() == 32),
      FNV_CVT_ROD_F_F => (currentlyEnabled(Ext_Zvfh)    & get_sew() == 16)
                       | (currentlyEnabled(Ext_Zve64d)  & get_sew() == 32),
      FNV_CVT_F_XU    => (currentlyEnabled(Ext_Zvfh)    & get_sew() == 16)
                       | (currentlyEnabled(Ext_Zve64f)  & get_sew() == 32),
      FNV_CVT_F_X     => (currentlyEnabled(Ext_Zvfh)    & get_sew() == 16)
                       | (currentlyEnabled(Ext_Zve64f)  & get_sew() == 32),
      _               => (currentlyEnabled(Ext_Zvfh)    & get_sew() == 8)
                       | (currentlyEnabled(Ext_Zve32f)  & get_sew() == 16)
                       | (currentlyEnabled(Ext_Zve64d)  & get_sew() == 32)

    }
  }

// ******************************************************************************
// The following functions summarize patterns of illegal instruction check.
// ******************************************************************************

// a. Normal check including vtype.vill field and vd/v0 overlap if vm = 0
function illegal_normal(vd : vregidx, vm : bits(1)) -> bool = {
  not(valid_vtype()) | not(valid_rd_mask(vd, vm))
}

// b. Masked check for instructions encoded with vm = 0
function illegal_vd_masked(vd : vregidx) -> bool = {
  not(valid_vtype()) | vd == zvreg
}

// c. Unmasked check for:
//   1. instructions encoded with vm = 1
//   2. instructions with scalar rd: vcpop.m, vfirst.m
//   3. vd as mask register (eew = 1):
//      vmadc.vvm/vxm/vim, vmsbc.vvm/vxm, mask logical, integer compare, vlm.v, vsm.v
function illegal_vd_unmasked() -> bool = {
  not(valid_vtype())
}

// d. Variable width check for:
//   1. integer/fixed-point widening/narrowing instructions
//   2. vector integer extension: vzext, vsext
//   3. vector crypto extension: zvbb
function illegal_variable_width(vd : vregidx, vm : bits(1), SEW_new : nat, LMUL_pow_new : int) -> bool = {
  not(valid_vtype()) | not(valid_rd_mask(vd, vm)) | not(valid_eew_emul(SEW_new, LMUL_pow_new))
}

// e. Normal check for reduction instructions:
//  The destination vector register can overlap the source operands, including the mask register.
function illegal_reduction() -> bool = {
  not(valid_vtype())
}

// f. Variable width check for widening reduction instructions
function illegal_widening_reduction(EEW : nat) -> bool = {
  illegal_reduction() | not(EEW >= 8 & EEW <= elen)
}

// g. Non-indexed load instruction check
function illegal_load(vd : vregidx, vm : bits(1), nf : nfields, EEW : nat, EMUL_pow : int) -> bool = {
  not(valid_vtype()) | not(valid_rd_mask(vd, vm)) |
  not(valid_eew_emul(EEW, EMUL_pow)) | not(valid_segment_group_size(nf, EMUL_pow)) |
  not(valid_segment_group_without_overflow(vd, nf, EMUL_pow))
}

// h. Non-indexed store instruction check (with vs3 rather than vd)
function illegal_store(vs3 : vregidx, nf : nfields, EEW : nat, EMUL_pow : int) -> bool = {
  not(valid_vtype()) | not(valid_eew_emul(EEW, EMUL_pow)) | not(valid_segment_group_size(nf, EMUL_pow)) |
  not(valid_segment_group_without_overflow(vs3, nf, EMUL_pow))
}

// i. Indexed load instruction check
function illegal_indexed_load(vd : vregidx, vm : bits(1), nf : nfields, EEW_index : nat, EMUL_pow_index : int, EMUL_pow_data : int) -> bool = {
  not(valid_vtype()) | not(valid_rd_mask(vd, vm)) |
  not(valid_eew_emul(EEW_index, EMUL_pow_index)) | not(valid_segment_group_size(nf, EMUL_pow_data)) |
  not(valid_segment_group_without_overflow(vd, nf, EMUL_pow_data))
}

// j. Indexed store instruction check (with vs3 rather than vd)
function illegal_indexed_store(vs3 : vregidx, nf : nfields, EEW_index : nat, EMUL_pow_index : int, EMUL_pow_data : int) -> bool = {
  not(valid_vtype()) | not(valid_eew_emul(EEW_index, EMUL_pow_index)) |
  not(valid_segment_group_size(nf, EMUL_pow_data)) |
  not(valid_segment_group_without_overflow(vs3, nf, EMUL_pow_data))
}

// Scalar register shaping
val get_scalar : forall 'm, 'm >= 8. (regidx, int('m)) -> bits('m)
function get_scalar(rs1, SEW) = {
  if SEW <= xlen then {
    // Least significant SEW bits
    X(rs1)[SEW - 1 .. 0]
  } else {
    // Sign extend to SEW
    sign_extend(SEW, X(rs1))
  }
}

// Extracts 4 consecutive vector elements starting from index 4*i and returns a bitvector
val get_velem_quad : forall 'n 'm 'p, 'n > 0 & 'm > 0 & 'p >= 0 & 4 * 'p + 3 < 'n. (vector('n, bits('m)), int('p)) -> bits(4 * 'm)
function get_velem_quad(v, i) = v[4 * i + 3] @ v[4 * i + 2] @ v[4 * i + 1] @ v[4 * i]

// Divide the input bitvector into 4 equal slices and store them in vd starting at position 4*i
val write_velem_quad : forall 'n, 'n > 0 . (vregidx, sew_bitsize, bits('n), nat) -> unit
function write_velem_quad(vd, SEW, input, i) = {
  foreach(j from 0 to 3) {
    // TODO: Change the type signature to enforce this assertion.
    assert((j + 1) * SEW <= 'n);
    write_single_element(SEW, 4 * i + j, vd, input[(j + 1) * SEW - 1 .. j * SEW]);
  }
}

// Extracts 8 consecutive vector elements starting from index 8*i and returns a
// vector. The parameter n is implicit to help proof the proof assistant
// backends infer its value.
val get_velem_oct_vec : forall 'n 'm 'p, 'n > 0 & 8 <= 'm <= 64 & 'p >= 0 & 8 * 'p + 7 < 'n. (implicit('n), vector('n, bits('m)), int('p)) -> vector(8, bits('m))
function get_velem_oct_vec(_n, v, i) = [ v[8 * i + 7], v[8 * i + 6], v[8 * i + 5], v[8 * i + 4], v[8 * i + 3], v[8 * i + 2], v[8 * i + 1], v[8 * i] ]

// Writes each of the 8 elements from the input vector to the vector register vd, starting at position 8 * i
val write_velem_oct_vec : forall 'n, is_sew_bitsize('n) . (vregidx, int('n), vector(8, bits('n)), nat) -> unit
function write_velem_oct_vec(vd, SEW, input, i) = {
  foreach(j from 0 to 7)
    write_single_element(SEW, 8 * i + j, vd, input[j]);
}

// Extracts 4 consecutive vector elements starting from index 4*i and returns a vector
val get_velem_quad_vec : forall 'n 'm 'p, 'n > 0 & 8 <= 'm <= 64  & 'p >= 0 & 4 * 'p + 3 < 'n. (vector('n, bits('m)), int('p)) -> vector(4, bits('m))
function get_velem_quad_vec(v, i) = [ v[4 * i + 3], v[4 * i + 2], v[4 * i + 1], v[4 * i] ]

// Writes each of the 4 elements from the input vector to the vector register vd, starting at position 4 * i
val write_velem_quad_vec : forall 'p 'n, is_sew_bitsize('n) & 'p >= 0. (vregidx, int('n), vector(4, bits('n)), int('p)) -> unit
function write_velem_quad_vec(vd, SEW, input, i) = {
  foreach(j from 0 to 3)
    write_single_element(SEW, 4 * i + j, vd, input[j]);
}

// Get the starting element index from the vstart csr. The validity of
// vstart is checked by illegal_vstart at the start of each instruction,
// so this just returns the value.
function get_start_element() -> velemidx = unsigned(vstart)

// Get the ending element index from csr vl
function get_end_element() -> int = unsigned(vl) - 1

// Mask handling; creates a pre-masked result vector for vstart, vl, vta/vma, and vm
// vm should be baked into vm_val from doing read_vmask
// tail masking when lmul < 1 is handled in write_vreg
// Returns two vectors:
//   vector1 is the result vector with values applied to masked elements
//   vector2 is a "mask" vector that is true for an element if the corresponding element
//     in the result vector should be updated by the calling instruction
val init_masked_result : forall 'n 'm 'p, 'n >= 0 . (int('n), int('m), int('p), vector('n, bits('m)), bits('n)) -> (vector('n, bits('m)), bits('n))
function init_masked_result(num_elem, _EEW, LMUL_pow, vd_val, vm_val) = {
  let start_element = get_start_element();
  let end_element   = get_end_element();
  let tail_ag : agtype = get_vtype_vta();
  let mask_ag : agtype = get_vtype_vma();
  var mask : bits('n) = undefined;
  var result : vector('n, bits('m)) = undefined;

  // Determine the actual number of elements when lmul < 1
  let real_num_elem = if LMUL_pow >= 0 then num_elem else num_elem / (2 ^ (0 - LMUL_pow));
  assert(num_elem >= real_num_elem);

  foreach (i from 0 to (num_elem - 1)) {
    if i < start_element then {
      // Prestart elements defined by vstart
      result[i] = vd_val[i];
      mask[i] = 0b0
    } else if i > end_element then {
      // Tail elements defined by vl
      result[i] = match tail_ag {
        UNDISTURBED => vd_val[i],
        AGNOSTIC    => vd_val[i] // TODO: configuration support
      };
      mask[i] = 0b0
    } else if i >= real_num_elem then {
      // Tail elements defined by lmul < 1
      result[i] = match tail_ag {
        UNDISTURBED => vd_val[i],
        AGNOSTIC    => vd_val[i] // TODO: configuration support
      };
      mask[i] = 0b0
    } else if vm_val[i] == 0b0 then {
      // Inactive body elements defined by vm
      result[i] = match mask_ag {
        UNDISTURBED => vd_val[i],
        AGNOSTIC    => vd_val[i] // TODO: configuration support
      };
      mask[i] = 0b0
    } else {
      // Active body elements
      mask[i] = 0b1;
    }
  };

  (result, mask)
}

// For instructions like vector reduction and vector store,
// masks on prestart, inactive and tail elements only affect the validation of source register elements
// (vs3 for store and vs2 for reduction). There's no destination register to be masked.
// In these cases, this function can be called to simply get the mask vector for vs (without the prepared vd result vector).
val init_masked_source : forall 'n 'p, 'n > 0. (int('n), int('p), bits('n)) -> bits('n)
function init_masked_source(num_elem, LMUL_pow, vm_val) = {
  let start_element = get_start_element();
  let end_element   = get_end_element();
  var mask : bits('n) = undefined;

  // Determine the actual number of elements when lmul < 1
  let real_num_elem = if LMUL_pow >= 0 then num_elem else num_elem / (2 ^ (0 - LMUL_pow));
  assert(num_elem >= real_num_elem);

  foreach (i from 0 to (num_elem - 1)) {
    if i < start_element then {
      // Prestart elements defined by vstart
      mask[i] = 0b0
    } else if i > end_element then {
      // Tail elements defined by vl
      mask[i] = 0b0
    } else if i >= real_num_elem then {
      // Tail elements defined by lmul < 1
      mask[i] = 0b0
    } else if vm_val[i] == 0b0 then {
      // Inactive body elements defined by vm
      mask[i] = 0b0
    } else {
      // Active body elements
      mask[i] = 0b1;
    }
  };

  mask
}

// Mask handling for carry functions that use masks as input/output
// Only prestart and tail elements are masked in a mask value
val init_masked_result_carry : forall 'n, 'n >= 0 . (int('n), sew_bitsize, int, bits('n)) -> (bits('n), bits('n))
function init_masked_result_carry(num_elem, _EEW, LMUL_pow, vd_val) = {
  let start_element = get_start_element();
  let end_element   = get_end_element();
  var mask : bits('n) = undefined;
  var result : bits('n) = undefined;

  // Determine the actual number of elements when lmul < 1
  let real_num_elem = if LMUL_pow >= 0 then num_elem else num_elem / (2 ^ (0 - LMUL_pow));
  assert(num_elem >= real_num_elem);

  foreach (i from 0 to (num_elem - 1)) {
    if i < start_element then {
      // Prestart elements defined by vstart
      result[i] = vd_val[i];
      mask[i] = 0b0
    } else if i > end_element then {
      // Tail elements defined by vl
      // Mask tail is always agnostic
      result[i] = vd_val[i]; // TODO: configuration support
      mask[i] = 0b0
    } else if i >= real_num_elem then {
      // Tail elements defined by lmul < 1
      // Mask tail is always agnostic
      result[i] = vd_val[i]; // TODO: configuration support
      mask[i] = 0b0
    } else {
      // Active body elements
      mask[i] = 0b1
    }
  };

  (result, mask)
}

// Mask handling for cmp functions that use masks as output
val init_masked_result_cmp : forall 'n, 'n >= 0 . (int('n), sew_bitsize, int, bits('n), bits('n)) -> (bits('n), bits('n))
function init_masked_result_cmp(num_elem, _EEW, LMUL_pow, vd_val, vm_val) = {
  let start_element = get_start_element();
  let end_element   = get_end_element();
  let mask_ag : agtype = get_vtype_vma();
  var mask : bits('n) = undefined;
  var result : bits('n) = undefined;

  // Determine the actual number of elements when lmul < 1
  let real_num_elem = if LMUL_pow >= 0 then num_elem else num_elem / (2 ^ (0 - LMUL_pow));
  assert(num_elem >= real_num_elem);

  foreach (i from 0 to (num_elem - 1)) {
    if i < start_element then {
      // Prestart elements defined by vstart
      result[i] = vd_val[i];
      mask[i] = 0b0
    } else if i > end_element then {
      // Tail elements defined by vl
      // Mask tail is always agnostic
      result[i] = vd_val[i]; // TODO: configuration support
      mask[i] = 0b0
    } else if i >= real_num_elem then {
      // Tail elements defined by lmul < 1
      // Mask tail is always agnostic
      result[i] = vd_val[i]; // TODO: configuration support
      mask[i] = 0b0
    } else if vm_val[i] == 0b0 then {
      // Inactive body elements defined by vm
      result[i] = match mask_ag {
        UNDISTURBED => vd_val[i],
        AGNOSTIC    => vd_val[i] // TODO: configuration support
      };
      mask[i] = 0b0
    } else {
      // Active body elements
      mask[i] = 0b1
    }
  };

  (result, mask)
}

// For vector load/store segment instructions:
// Read multiple register groups and concatenate them in parallel
// The whole segments with the same element index are combined together
val read_vreg_seg : forall 'n 'm 'p 'q, 'n >= 0 & is_sew_bitsize('m) & nfields_range('q). (int('n), int('m), int('p), int('q), vregidx) -> vector('n, bits('q * 'm))
function read_vreg_seg(num_elem, SEW, LMUL_pow, nf, vrid) = {
  let LMUL_reg : int = if LMUL_pow <= 0 then 1 else 2 ^ LMUL_pow;
  var vreg_list : vector('q, vector('n, bits('m))) = vector_init(vector_init(zeros()));
  var result : vector('n, bits('q * 'm)) = vector_init(zeros());
  foreach (j from 0 to (nf - 1)) {
    vreg_list[j] = read_vreg(num_elem, SEW, LMUL_pow, vregidx_offset(vrid, to_bits_unsafe(5, j * LMUL_reg)));
  };
  foreach (i from 0 to (num_elem - 1)) {
    result[i] = zeros('q * 'm);
    foreach (j from 0 to (nf - 1)) {
      result[i] = result[i] | (zero_extend(vreg_list[j][i]) << (j * 'm))
    }
  };
  result
}

// Shift amounts
val get_shift_amount : forall 'n, 0 <= 'n . (bits('n), sew_bitsize) -> nat
function get_shift_amount(bit_val, SEW) = {
  let lowlog2bits : range(3, 6) = match SEW {
    8  => 3,
    16 => 4,
    32 => 5,
    64 => 6,
  };
  assert(0 < lowlog2bits & lowlog2bits < 'n);
  unsigned(bit_val[lowlog2bits - 1 .. 0]);
}

// Fixed point rounding increment
val get_fixed_rounding_incr : forall ('m 'n : Int), ('m > 0 & 'n >= 0). (bits('m), int('n)) -> bits(1)
function get_fixed_rounding_incr(vec_elem, shift_amount) = {
  if shift_amount == 0 then 0b0
  else {
    let rounding_mode = vcsr[vxrm];
    // TODO: Change the type signature to enforce this assertion.
    assert(shift_amount < 'm);
    match rounding_mode {
      0b00 => vec_elem[shift_amount - 1],
      0b01 => {
        bool_to_bit(
          vec_elem[shift_amount - 1] == 0b1 &
          ((if shift_amount == 1 then false else vec_elem[shift_amount - 2 .. 0] != zeros()) | vec_elem[shift_amount] == 0b1))
      },
      0b10 => 0b0,
      0b11 => bool_to_bit(
        vec_elem[shift_amount] != 0b1 & vec_elem[shift_amount - 1 .. 0] != zeros())
    }
  }
}

// Fixed point unsigned saturation
val unsigned_saturation : forall ('m 'n: Int), ('n >= 'm > 1). (int('m), bits('n)) -> bits('m)
function unsigned_saturation(len, elem) = {
  if unsigned(elem) > unsigned(ones('m)) then {
    write_vxsat(0b1);
    ones('m)
  } else {
    write_vxsat(vcsr[vxsat]);
    elem['m - 1 .. 0]
  }
}

// Fixed point signed saturation
val signed_saturation : forall ('m 'n: Int), ('n >= 'm > 1). (int('m), bits('n)) -> bits('m)
function signed_saturation(len, elem) = {
  if signed(elem) > signed(0b0 @ ones('m - 1)) then {
    write_vxsat(0b1);
    0b0 @ ones('m - 1)
  } else if signed(elem) < signed(0b1 @ zeros('m - 1)) then {
    write_vxsat(0b1);
    0b1 @ zeros('m - 1)
  } else {
    write_vxsat(vcsr[vxsat]);
    elem['m - 1 .. 0]
  };
}

// The parameter m is implicit to help proof the proof assistant backends infer its value.
val vrev8 : forall 'n 'm, 'n >= 0 & 'm >= 0. (implicit('m), vector('n, bits('m * 8))) -> vector('n, bits('m * 8))
function vrev8(_m, input) = {
  var output : vector('n, bits('m * 8)) = input;
  foreach (i from 0 to ('n - 1)) {
    output[i] = rev8(input[i]);
  };
  output
}
