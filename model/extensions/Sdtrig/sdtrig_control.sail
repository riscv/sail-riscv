// =======================================================================================
// This Sail RISC-V architecture model, comprising all files and
// directories except where otherwise noted is subject the BSD
// two-clause license in the LICENSE file.
//
// SPDX-License-Identifier: BSD-2-Clause
// =======================================================================================

// Trigger matching and processing

// This function returns true when triggers are prevented from
// matching or firing due to reentrancy protection.
function prevent_reentrance(act: Trig_Action, priv : Privilege) -> bool = {
  // Reentrancy controls only apply for Breakpoint actions.
  if act != TA_Breakpoint then return false;

  match sdtrig_breakpoint_reentrancy {
    Use_tcontrol          => priv == Machine & tcontrol[mte] == 0b0,
    Use_interrupt_enables => match priv {
      Machine             => mstatus[MIE] == 0b0,
      Supervisor          => medeleg[Breakpoint] == 0b1 & mstatus[SIE] == 0b0,
      VirtualSupervisor   => medeleg[Breakpoint] == 0b1 & hedeleg[Breakpoint] == 0b1 & vsstatus[SIE] == 0b0,
      VirtualUser         => false,
      User                => false,
    },
    No_reentrancy_support => false,
  }
}

function sselect_match(t : TExtra, priv : Privilege) -> bool = {
  let ctx = scontext[data];
  match t.sselect {
    0b00 => true,                                                                                  // 0
    // Bytes with their sbytemask bit set are ignored, RV32 only has 2 bytes
    0b01 => (t.sbytemask[0] == bitone | ctx[7 .. 0] == t.svalue[7 .. 0])                           // 1
          & (t.sbytemask[1] == bitone | ctx[15 .. 8] == t.svalue[15 .. 8])
          & (xlen == 32 | t.sbytemask[2] == bitone | ctx[23 .. 16] == t.svalue[23 .. 16])
          & (xlen == 32 | t.sbytemask[3] == bitone | ctx[31 .. 24] == t.svalue[31 .. 24]),
    // VS/VU compare vsatp, all other modes compare satp
    0b10 => get_asid(if privLevel_is_virtual(priv) then VS_Stage else S_Stage) == trunc(t.svalue), // 2
    // 3 (reserved value) is always legalized to 0
    _    => true,
  }
}

function mhselect_match(t : TExtra) -> bool = {
  let ctx = mcontext[hcontext];
  let v   = t.mhvalue @ t.mhselect[2 .. 2];
  match t.mhselect {
    0b000 => true,                                                                               // 0
    0b001 => if xlen == 32 then ctx[6 .. 0] == v[6 .. 0] else ctx == v,                          // 1
    0b010 => get_vmid(VS_Stage) == trunc(v),                                                     // 2
    0b100 => if xlen == 32 then ctx[5 .. 0] == t.mhvalue[5 .. 0] else ctx[12 .. 0] == t.mhvalue, // 4
    0b101 => if xlen == 32 then ctx[6 .. 0] == v[6 .. 0] else ctx == v,                          // 5
    0b110 => get_vmid(VS_Stage) == trunc(v),                                                     // 6
    // 3 and 7 (reserved values) are always legalized to 0
    _     => true,
  };
}

// For itrigger and etrigger, priv is the mode the trap was taken from
// See https://github.com/riscv/riscv-debug-spec/issues/1208
function textra_match(t : TExtra, priv : Privilege) -> bool = mhselect_match(t) & sselect_match(t, priv)

// icount triggers

function icount_match(t : ICount, priv : Privilege, reentrance : bool) -> bool = {
  not(t.action == TA_Breakpoint & reentrance) & textra_match(t.textra, priv) & (match priv {
    Machine           => t.modes.m,
    Supervisor        => t.modes.s,
    User              => t.modes.u,
    VirtualSupervisor => t.modes.vs,
    VirtualUser       => t.modes.vu,
  })
}

function match_icount_triggers(priv : Privilege, reentrance : bool) -> unit = {
  if not(currentlyEnabled(Ext_Sdtrig)) then return ();

  foreach (i from 0 to num_triggers - 1) {
    match triggers[i] {
      T_icount(t) =>
        if t.active & icount_match(t, priv, reentrance) then {
          // If the trigger matched on a write to the icount trigger
          // with count = 1, pending might (configured with
          // `write_sets_pending` as true) or might not
          // (`write_sets_pending` as false) be set.  If that write
          // updated `pending`, that value may be overridden.
          let set_pending : bool = match written_trigger_index {
            Some(idx, TDATA1) => idx != i | t.cfg.self_write_sets_pending,
            Some(_, _)        => true,
            None()            => true,
          };

          // As implemented, this trigger cannot match for multiple
          // events during a single instruction.
          let new_t : ICount = match unsigned(t.count) {
            // When count is 0, it stays at 0 until explicitly written.
            0 => t,
            1 => {t with
                   count = if t.cfg.count_is_hardwired_one then t.count else zeros(),
                   pending = set_pending},
            _ => {t with count = t.count - 1},
          };
          triggers[i] = T_icount(new_t);

          if get_config_print_trigger()
          then print_log("Matched icount trigger at index #" ^ dec_str(i) ^ " with action " ^ trigger_action_name(t.action));
          trigger_match_callback(i);
        },
      _ => (),
    }
  }
}

// itrigger

// TODO: handle NMI interrupts.

function itrigger_match(t : ITrigger, intr : InterruptType, from_priv : Privilege, to_priv : Privilege) -> bool = {
  let priv_match : bool = not(prevent_reentrance(t.action, to_priv)) & textra_match(t.textra, from_priv) & (match from_priv {
    Machine           => t.modes.m,
    Supervisor        => t.modes.s,
    User              => t.modes.u,
    VirtualSupervisor => t.modes.vs,
    VirtualUser       => t.modes.vu,
  });

  priv_match & ((t.tdata2 & make_itrigger_flag(intr)) != zeros())
}

function match_itrigger_triggers(intr : InterruptType, from_priv : Privilege, to_priv : Privilege) -> unit = {
  if not(currentlyEnabled(Ext_Sdtrig)) then return ();

  foreach (i from 0 to num_triggers - 1) {
    match triggers[i] {
      T_itrigger(t) =>
        if itrigger_match(t, intr, from_priv, to_priv) then {
          triggers[i] = T_itrigger({t with pending = true, hit = true});

          if get_config_print_trigger()
          then print_log("Interrupt " ^ interruptType_to_str(intr) ^ " matched itrigger at index #" ^ dec_str(i) ^ " with action " ^ trigger_action_name(t.action));
          trigger_match_callback(i);
        },
      _ => (),
    }
  }
}

// etrigger

private function etrigger_match(t : ETrigger, e : ExceptionType, from_priv : Privilege, to_priv : Privilege) -> bool = {
  let priv_match : bool = not(prevent_reentrance(t.action, to_priv)) & textra_match(t.textra, from_priv) & (match from_priv {
    Machine           => t.modes.m,
    Supervisor        => t.modes.s,
    User              => t.modes.u,
    VirtualSupervisor => t.modes.vs,
    VirtualUser       => t.modes.vu,
  });

  priv_match & ((t.tdata2 & make_etrigger_flag(e)) != zeros())
}

function match_etrigger_triggers(exc : ExceptionType, from_priv : Privilege, to_priv : Privilege) -> unit = {
  if not(currentlyEnabled(Ext_Sdtrig)) then return ();

  foreach (i from 0 to num_triggers - 1) {
    match triggers[i] {
      T_etrigger(t) =>
        if etrigger_match(t, exc, from_priv, to_priv) then {
          triggers[i] = T_etrigger({t with pending = true, hit = true});

          if get_config_print_trigger()
          then print_log("Exception " ^ exceptionType_to_str(exc) ^ " matched etrigger at index #" ^ dec_str(i) ^ " with action " ^ trigger_action_name(t.action));
          trigger_match_callback(i);
        },
      _ => (),
    }
  }
}

// memory triggers

private function compare_access_size forall 'n, 0 < 'n <= max_mem_access. (
  t_size    : Trig_Match_Size, // in bits
  width     : int('n),         // in bytes
) -> bool =
  (t_size == 0) | (t_size == 8 * width)

private function compare_value_napot(maskmax : maskmax, value : xlenbits, tdata2 : xlenbits) -> bool = {
  let lsz : range(0, xlen - 1) = match least_significant_zero(tdata2) {
    None()  => internal_error(__FILE__, __LINE__, "Invalid tdata2 for NAPOT match: " ^ bits_str(tdata2)),
    Some(i) => i,
  };
  // `tdata2` should have been validated in `trigger_write_tdata2()`.
  assert(lsz < maskmax);
  let M = xlen - 1 - lsz;
  assert(M > 0);
  value[xlen - 1 .. xlen - M] == tdata2[xlen - 1 .. xlen - M]
}

private enum mask_type = {MASK_LO, MASK_HI}

private function compare_value_mask(value : xlenbits, tdata2 : xlenbits, mask_type : mask_type) -> bool = {
  let test_val  = if mask_type == MASK_LO
                  then value[xlen / 2 - 1 .. 0]
                  else value[xlen - 1 .. xlen / 2];
  let mask      = tdata2[xlen - 1 .. xlen / 2];
  let check_val = tdata2[xlen / 2 - 1 .. 0];

  (test_val & mask) == check_val
}

private function compare_value_xlen(t_match : Trig_Match, maskmax : maskmax, value : xlenbits, tdata2 : xlenbits) -> bool = {
  match t_match {
    TM_EQ          => value == tdata2,
    TM_NAPOT       => compare_value_napot(maskmax, value, tdata2),
    TM_GE          => value >=_u tdata2,
    TM_LT          => value <_u tdata2,
    TM_MASK_LO     => compare_value_mask(value, tdata2, MASK_LO),
    TM_MASK_HI     => compare_value_mask(value, tdata2, MASK_HI),

    TM_NEQ         => value != tdata2,
    TM_NOT_NAPOT   => not(compare_value_napot(maskmax, value, tdata2)),
    TM_NOT_MASK_LO => not(compare_value_mask(value, tdata2, MASK_LO)),
    TM_NOT_MASK_HI => not(compare_value_mask(value, tdata2, MASK_HI)),
  }
}

// The compiler does not allow this to be a mapping since the types
// are the same on both sides.
private function negate_match(t_match : Trig_Match) -> Trig_Match =
  match t_match {
   TM_EQ          => TM_NEQ,
   TM_NAPOT       => TM_NOT_NAPOT,
   TM_GE          => TM_LT,
   TM_LT          => TM_GE,
   TM_MASK_LO     => TM_NOT_MASK_LO,
   TM_MASK_HI     => TM_NOT_MASK_HI,
   TM_NEQ         => TM_EQ,
   TM_NOT_NAPOT   => TM_NAPOT,
   TM_NOT_MASK_LO => TM_MASK_LO,
   TM_NOT_MASK_HI => TM_MASK_HI,
 }

private function is_negative_match(t_match : Trig_Match) -> bool =
  match t_match {
    TM_NEQ         => true,
    TM_NOT_NAPOT   => true,
    TM_NOT_MASK_LO => true,
    TM_NOT_MASK_HI => true,

    _              => false,
  }

private function compare_address forall 'width, 0 < 'width <= max_mem_access. (
  t_match   : Trig_Match,
  maskmax   : maskmax,
  match_all : bool,
  addr      : xlenbits,
  width     : int('width),
  tdata2    : xlenbits,
) -> option(xlenbits) = {
  let span = if match_all then width - 1 else 0;

  let is_negative = is_negative_match(t_match);
  let t_match = if is_negative then negate_match(t_match) else t_match;
  var match_val : option(xlenbits) = None();

  foreach (i from 0 to span) {
    let match_addr = addr + i;
    if compare_value_xlen(t_match, maskmax, match_addr, tdata2) then {
      // For direct matches, return the first match in the span.
      if not(is_negative) then return Some(match_addr)
      else match_val = Some(match_addr);
    }
  };
  if not(is_negative) then return None();

  // For negative matches, if no address in the span matched the negated match
  // then the base address matches.
  if is_none(match_val) then Some(addr) else None()
}

private function compare_value forall 'width, is_mem_width_wide('width) . (
  t_match : Trig_Match,
  t_size  : Trig_Match_Size,
  maskmax : maskmax,
  value   : bits(8 * 'width),
  width   : int('width),
  tdata2  : xlenbits,
) -> bool = {
  // `tdata2` is of size XLEN, and accesses of larger size are not supported.
  if   width <= xlen_bytes & compare_access_size(t_size, width)
  then compare_value_xlen(t_match, maskmax, zero_extend(value), tdata2)
  else false
}

private function is_mcontrol6_enabled(t : MControl6, priv : Privilege) -> bool =
  not(prevent_reentrance(t.action, priv)) & textra_match(t.textra, priv) & (match priv {
    Machine           => t.modes.m,
    Supervisor        => t.modes.s,
    User              => t.modes.u,
    VirtualSupervisor => t.modes.vs,
    VirtualUser       => t.modes.vu,
  })

// Returns the value to be used for `tval` if there is a match, and
// the `mcontrol` variant of the trigger used for the match.
private function match_mcontrol6(
  idx     : trigger_index,
  t       : MControl6,
  priv    : Privilege,
  payload : MemoryTriggerPayload
) -> option((xlenbits, MControl_Variant)) = {

  if not(is_mcontrol6_enabled(t, priv)) then return None();

  let chain_info : string = if t.chain then "in-chain" else "chain-terminating";

  let match_all = t.cfg.address_select_matches_all_addresses;
  // This is validated in `validate_config()`.
  let maskmax = t.cfg.maskmax6;
  assert(0 < maskmax & maskmax < xlen);

  match payload {
    // This is matched on the PC before an instruction is actually
    // fetched, so the width of the access is unknown.  Match this
    // only if the `size` is `any` (i.e. 0).
    TriggerFetchAddr(addr) =>
      if t.execute & t.select == Compare_Address & t.size == 0 & compare_value_xlen(t.t_match, maskmax, addr, t.tdata2)
      then {
        if get_config_print_trigger()
        then print_log("Matched " ^ chain_info ^ " memory execute address trigger at index #" ^ dec_str(idx) ^ " with action " ^ trigger_action_name(t.action));
        trigger_match_callback(idx);
        Some(addr, MControl_Fetch_Address)
      } else None(),

    // Since at this point both the PC and the instruction and its
    // width are known, match execute address compares against the
    // known width as well as execute data compares. Address compares
    // with `size` of `any` should have already matched above.
    TriggerFetchInstr(addr, inst, width) =>
      if t.execute & t.select == Compare_Address & compare_access_size(t.size, width) & compare_value_xlen(t.t_match, maskmax, addr, t.tdata2)
      then {
        if get_config_print_trigger()
        then print_log("Matched " ^ chain_info ^ " memory execute address trigger at index #" ^ dec_str(idx) ^ " with action " ^ trigger_action_name(t.action));

        trigger_match_callback(idx);
        Some(addr, MControl_Fetch_Address)
      } else if t.execute & t.select == Compare_Data & compare_value(t.t_match, t.size, maskmax, inst, width, t.tdata2) then {
        if get_config_print_trigger()
        then print_log("Matched " ^ chain_info ^ " memory execute data trigger at index #" ^ dec_str(idx) ^ " with action " ^ trigger_action_name(t.action));
        trigger_match_callback(idx);
        Some(addr, MControl_Fetch_Data)
      } else None(),
    TriggerAddress(addr_type, addr, width) => {
      let addr_type_match : bool = match addr_type {
        TriggerAddress_Load     => t.load,
        TriggerAddress_Store    => t.store,
        TriggerAddress_AMO      => t.store | t.load,
      };
      let size_match : bool = compare_access_size(t.size, width);
      if addr_type_match & size_match & t.select == Compare_Address then {
        let compare_result = compare_address(t.t_match, maskmax, match_all, addr, width, t.tdata2);
        match compare_result {
          Some(addr) => {
            if get_config_print_trigger()
            then print_log("Matched " ^ chain_info ^ " memory address trigger at index #" ^ dec_str(idx) ^ " with action " ^ trigger_action_name(t.action));
            trigger_match_callback(idx);
            Some(addr, MControl_Data_Address)
          },
          None() => None(),
        }
      } else None()
    },
    TriggerStore(addr, data, width) =>
      if t.store & t.select == Compare_Address & compare_access_size(t.size, width) then {
        let compare_result = compare_address(t.t_match, maskmax, match_all, addr, width, t.tdata2);
        match compare_result {
          Some(addr) => {
            if get_config_print_trigger()
            then print_log("Matched " ^ chain_info ^ " memory store address trigger at index #" ^ dec_str(idx) ^ " with action " ^ trigger_action_name(t.action));
            trigger_match_callback(idx);
            Some(addr, MControl_Data_Address)
          },
          None() => None(),
        }
      } else if t.store & t.select == Compare_Data & compare_value(t.t_match, t.size, maskmax, data, width, t.tdata2) then {
        if get_config_print_trigger()
        then print_log("Matched " ^ chain_info ^ " memory store data trigger at index #" ^ dec_str(idx) ^ " with action " ^ trigger_action_name(t.action));
        trigger_match_callback(idx);
        Some(addr, MControl_Store_Data)
      } else None(),
    TriggerLoadData(addr, data, width) =>
      if t.load & t.select == Compare_Data & compare_value(t.t_match, t.size, maskmax, data, width, t.tdata2) then {
        if get_config_print_trigger()
        then print_log("Matched " ^ chain_info ^ " memory load data trigger at index #" ^ dec_str(idx) ^ " with action " ^ trigger_action_name(t.action));
        trigger_match_callback(idx);
        Some(addr, MControl_Load_Data)
      } else None(),
    TriggerAMOData(addr, loaded, stored, width) => {
      if not((t.load | t.store) & t.select == Compare_Data) then return None();

      let load_matched  = t.load  & compare_value(t.t_match, t.size, maskmax, loaded, width, t.tdata2);
      let store_matched = t.store & compare_value(t.t_match, t.size, maskmax, stored, width, t.tdata2);
      if load_matched | store_matched then {
        if get_config_print_trigger()
        then print_log("Matched " ^ chain_info ^ " memory data trigger at index #" ^ dec_str(idx) ^ " with action " ^ trigger_action_name(t.action));
        trigger_match_callback(idx);
        // Since `TriggerAMOData` is implemented as an after trigger,
        // it is marked as `Load_Data` for trigger priority purposes.
        Some(addr, MControl_Load_Data)
      } else None()
    },
  }
}

private enum loop_chain_state = {
  NotInChain,
  InChainWithMatch,
  InChainWithoutMatch,
}

mapping loop_chain_state_name : loop_chain_state <-> string = {
  NotInChain          <-> "not-in-chain",
  InChainWithMatch    <-> "in-chain-with-match",
  InChainWithoutMatch <-> "in-chain-without-match",
}

overload to_str = {loop_chain_state_name}

// NOTE:
//
// The implementation only uses `Hit_before` (1) and `Hit_imm_after`
// (3) values for the hit field of `mcontrol6` triggers, even in cases
// where an instruction (e.g. a vector memory instruction) can cause
// both `Before` and `After` triggers to fire. It may be that the hit
// value for the `After` trigger in such cases needs to be `Hit_after`
// (2) instead of `Hit_imm_after` (3). If that is the case, the hit
// matching and other code would need to be changed.

private function match_memory_triggers(
  priv    : Privilege,
  payload : MemoryTriggerPayload,
  hit     : Hit,
  is_gva  : bool
) -> option(pending_trigger_info) = {
  assert(num_triggers > 0);

  // The hit matching is based on the current implementation choice of
  // only supporting `Hit_before` and `Hit_imm_after` (i.e. only
  // precise triggers).  `Hit_after` support will likely require
  // substantial changes.  See above note.
  assert(hit == Hit_before | hit == Hit_imm_after);

  var chain_state : loop_chain_state =
    if trigger_is_in_chain(triggers[0]) then InChainWithMatch else NotInChain;

  // The chain's priority is that of the lowest priority trigger in
  // the chain.  This is reset for each chain.
  var chain_priority : trigger_priority = max_trigger_priority;

  // The loop takes the highest priority matching chain.
  var matched_info : option(pending_trigger_info) = None();

  // The priority of `matched_info`.
  var matched_prio : trigger_priority = min_trigger_priority;

  foreach (i from 0 to num_triggers - 1) {
    match triggers[i] {
      T_mcontrol6(t) => {

        // Compute the match for this trigger.
        let match_result : option(mcontrol_match_info) = match t.match_info {
          None() =>
            // There is no existing match; only do a match if not
            // prevented by chain conditions.
            if chain_state != InChainWithoutMatch
            then match match_mcontrol6(i, t, priv, payload) {
              None() => None(),
              Some(tval, mvariant) => {
                chain_priority = min(chain_priority, mcontrol_priority(mvariant));
                Some(struct { tval, is_gva, hit, mvariant, chain_priority, priv })
              },
            } else None(),
          Some(struct { chain_priority = trig_priority, _ }) => {
            // Update the chain priority from the existing match.
            assert(chain_state == NotInChain | chain_state == InChainWithMatch);
            // The chain priority should only decrease along the chain.
            assert(trig_priority <= chain_priority);
            chain_priority = trig_priority;
            t.match_info
          },
        };

        triggers[i] = T_mcontrol6({t with match_info = match_result});

        // Set `matched_info` only if the match of the chain is of the
        // same type as `hit`.  This ensures that `before` searches
        // find `before` matches, and similarly for `after`. This assumes
        // the invariant in the above assertion for `hit`.  Also
        // ensure that the match occurred at the privilege being
        // searched for.

        match chain_state {
          NotInChain =>
            if t.chain then {
              chain_state = if is_some(match_result) then InChainWithMatch else InChainWithoutMatch;
            } else {
              // `match_result` might have been from an existing match
              // that is not enabled anymore.
              if is_mcontrol6_enabled(t, priv) then {
                match match_result {
                  None() => (),
                  Some(struct { tval, is_gva, hit = h, chain_priority = prio, priv = match_priv, _ }) =>
                    if h == hit & match_priv == priv & (is_none(matched_info) | prio > matched_prio) then {
                      matched_info = Some(t.action, i, tval, is_gva);
                      matched_prio = prio;
                    },
                }
              };
              chain_priority = max_trigger_priority;
            },
          InChainWithoutMatch => {
            // This trigger should not have matched yet.
            assert(is_none(match_result));
            if not(t.chain) then {
              chain_state = NotInChain;
              chain_priority = max_trigger_priority;
            };
          },
          InChainWithMatch =>
            if t.chain then {
              if is_none(match_result) then chain_state = InChainWithoutMatch;
            } else {
              // The chain ended.
              chain_state = NotInChain;
              chain_priority = max_trigger_priority;
              if is_mcontrol6_enabled(t, priv) then {
                match match_result {
                  None() => (),
                  Some(struct { tval, is_gva, hit = h, chain_priority = prio, priv = match_priv, _ }) => {
                    if h == hit & match_priv == priv & (is_none(matched_info) | prio > matched_prio) then {
                      matched_info = Some(t.action, i, tval, is_gva);
                      matched_prio = prio;
                    }
                  },
                }
              }
            }
        }
      },
      _ => {
        chain_state = NotInChain;
        chain_priority = max_trigger_priority;
      },
    }
  };

  matched_info
}

// This is called to clear load-data matches for an instruction that
// needs to trap based on loaded data (e.g. SSPOPCHK).  This function
// is called before the trap, so any matched load-data trigger should
// still be enabled.
//
// If this trigger is part of a chain, this would have been the last
// trigger to match in the chain, so clearing the trigger's match
// doesn't create an invalid chain.  TODO: assert this. If this is not
// correct, then the chain validity assert in `update_triggers()`
// will fail.

function clear_recent_mcontrol6_load_data_matches(priv : Privilege) -> unit = {
  if not(currentlyEnabled(Ext_Sdtrig)) then return ();

  foreach (i from 0 to num_triggers - 1) {
    match triggers[i] {
      T_mcontrol6(s) =>
        match s.match_info {
          None() => (),
          Some(struct { mvariant, priv = match_priv, _ }) =>
            // Since this function is called before the trap, the privilege should match.
            if mvariant == MControl_Load_Data & priv == match_priv
            then triggers[i] = T_mcontrol6({s with match_info = None()}),
        },
      _ => (),
    }
  }
}

// This function can be called multiple times during the execution of
// an instruction, for progressively lower priority `before` triggers.
function match_memory_trigger_before(priv : Privilege, payload : MemoryTriggerPayload, is_gva : bool) -> option(pending_trigger_info) = {
  if not(currentlyEnabled(Ext_Sdtrig)) then return None();

  match_memory_triggers(priv, payload, Hit_before, is_gva)
}

function match_memory_trigger_after(priv : Privilege, payload : MemoryTriggerPayload, is_gva : bool) -> unit = {
  if not(currentlyEnabled(Ext_Sdtrig)) then return ();

  // Update the trigger internal state for where
  // `find_highest_priority_pending_trigger` can find it.
  let _ = match_memory_triggers(priv, payload, Hit_imm_after, is_gva);
}

// firing

// Find and fire all pending `before` triggers (currently only
// `mcontrol6`).  This clears their match state and sets `hit` to
// `Hit_before`.  It clears the match state of any partially matched
// chains, since they will have lower priority than the current
// matched and pending triggers, and cannot fire for the current
// instruction.

function fire_pending_before_triggers(_pti : pending_trigger_info) -> unit = {
  assert(num_triggers > 0);

  // Scan the triggers to compute the highest priority among those
  // pending.  The second scan below will fire those at this priority.
  //
  // It would be better to maintain the highest priority
  // incrementally, leveraging the existing matching loops for each
  // trigger type, and remove the need for the first scan.  This is
  // left for a future refactor.

  var max_pending_priority : trigger_priority = min_trigger_priority;

  foreach (i from 0 to num_triggers - 1) {
    let t = triggers[i];
    match triggers[i] {
      T_mcontrol6(s) if not(s.chain) => match s.match_info {
        Some(struct { hit, chain_priority, _ }) if hit == Hit_before =>
          max_pending_priority = max(max_pending_priority, chain_priority),
        _ => (),
      },
      _ => (),
    }
  };

  // This function can only be called if there is a trigger to fire.
  assert(max_pending_priority != min_trigger_priority);

  foreach (i from 0 to num_triggers - 1) {
    let t = triggers[i];
    match triggers[i] {
      T_mcontrol6(s) => match s.match_info {
        Some(struct {hit, chain_priority, _ }) if hit == Hit_before =>
          if not(s.chain) & chain_priority == max_pending_priority then {
            // Set hit only on triggers that terminate a chain since they are the ones
            // that fire; the action on the other triggers is ignored.
            if   get_config_print_trigger()
            then print_log("Fired " ^ trigger_name(t) ^ " at index #" ^ dec_str(i) ^ " with action " ^ trigger_action_name(s.action));
            trigger_fire_callback(i);
            triggers[i] = T_mcontrol6({s with hit, match_info = None()})
          } else {
            // This trigger cannot fire, so clear its match.
            triggers[i] = T_mcontrol6({s with match_info = None()})
          },
        _ => (),
      },
      _ => (),
    };
  }
}

private function fire_trigger_after(idx : trigger_index) -> bool = {
  assert(num_triggers > 0);
  let (t, action, fired) : (Trigger, Trig_Action, bool) = match triggers[idx] {
    T_icount(t) => {
      let t = if t.cfg.count_is_hardwired_one
              then {
                let modes : trigger_privilege_modes = struct {m = false, s = false, u = false, vs = false, vu = false};
                {t with modes}
              } else t;
      (T_icount({t with pending = false, hit = true}), t.action, true)
    },
    T_itrigger(t) => {
      (T_itrigger({t with pending = false}), t.action, true)
    },
    T_etrigger(t) => {
      (T_etrigger({t with pending = false}), t.action, true)
    },
    T_mcontrol6(t) => match t.match_info {
      Some(_) => {
        // The `hit` and match `priv` are checked in the caller.  This
        // only needs to ensure that only the terminating trigger in a
        // chain is the one that fires.
        let fire = not(t.chain);
        (T_mcontrol6({t with
           hit = if fire then Hit_imm_after else t.hit,
           match_info = None()
         }), t.action, fire)
      },
      // Shouldn't really get this case, since it is handled in the caller.
      None() => (T_mcontrol6(t), t.action, false),
    },
    T_disabled(_) => internal_error(__FILE__, __LINE__, "Disabled triggers cannot fire."),
  };
  triggers[idx] = t;

  if fired then {
    if get_config_print_trigger()
    then print_log("Fired " ^ trigger_name(t) ^ " at index #" ^ dec_str(idx) ^ " with action " ^ trigger_action_name(action));
    trigger_fire_callback(idx);
  };

  fired
}

// Find and fire the highest priority pending triggers, and return the
// selected action, trigger index and `tval`.  If the selected action is
// not `TA_Breakpoint`, then the `tval` should not be used.

function find_highest_priority_pending_trigger(priv : Privilege) -> option(pending_trigger_info) = {
  if not(currentlyEnabled(Ext_Sdtrig)) then return None();
  // TODO: Triggers do not fire while in Debug Mode.

  assert(num_triggers > 0);

  // See the note in `fire_pending_before_triggers()` about making
  // this more efficient.

  var max_pending_priority : trigger_priority = min_trigger_priority;

  foreach (i from 0 to num_triggers - 1) {
    match triggers[i] {
      T_disabled(_) => (),
      T_icount(t) =>
        if t.pending & icount_match(t, priv, prevent_reentrance(TA_Breakpoint, priv)) then {
          max_pending_priority = max(max_pending_priority, t.priority);
        },
      T_itrigger(t) =>
        if t.pending & not(prevent_reentrance(t.action, priv)) then {
          max_pending_priority = max(max_pending_priority, t.priority);
        },
      T_etrigger(t) =>
        if t.pending & not(prevent_reentrance(t.action, priv)) then {
          max_pending_priority = max(max_pending_priority, t.priority);
        },
      T_mcontrol6(t) =>
        if not(t.chain) then match t.match_info {
          Some(struct {hit, chain_priority, priv = match_priv, _ }) =>
            if hit == Hit_imm_after & match_priv == priv then {
              max_pending_priority = max(max_pending_priority, chain_priority)
            },
          None() => (),
        },
    }
  };

  if max_pending_priority == min_trigger_priority then {
    // There is no trigger at this priority.
    return None();
  };

  // TODO: When TA_Enter_Debug when Sdext is supported and TA_Enter_Debug
  // and TA_Breakpoint actions are both pending, make both actions
  // take place.

  // "If more than one of these triggers has action=0 (TA_Breakpoint),
  // then tval is updated in accordance with one of them, but which
  // one is unspecified."
  //
  // Here, we pick `tval` from the last fired trigger with an action
  // of `TA_Breakpoint`.

  var found_pending : bool = false;
  var pending_index : trigger_index = 0;
  var pending_action : Trig_Action = TA_Breakpoint;
  var pending_tval : xlenbits = zeros();
  var pending_is_gva : bool = false;

  foreach (i from 0 to num_triggers - 1) {
    match triggers[i] {
      T_disabled(_) => (),
      T_icount(t) => {
        assert(t.pending ==> t.active);
        if t.pending & icount_match(t, priv, prevent_reentrance(TA_Breakpoint, priv)) then {
          // This trigger has the highest priority.
          assert(t.priority == max_pending_priority);
          found_pending = true;
          pending_index  = i;
          pending_action = t.action;
          if pending_action == TA_Breakpoint then {
            pending_tval   = zeros();
            pending_is_gva = false;
          };
          let fired = fire_trigger_after(i);
          assert(fired);
        }
      },
      T_itrigger(t) =>
        if t.pending & not(prevent_reentrance(t.action, priv)) then {
          // This trigger has the highest priority.
          assert(t.priority == max_pending_priority);
          found_pending = true;
          pending_index  = i;
          pending_action = t.action;
          if pending_action == TA_Breakpoint then {
            pending_tval   = zeros();
            pending_is_gva = false;
          };
          let fired = fire_trigger_after(i);
          assert(fired);
        },
      T_etrigger(t) =>
        if t.pending & not(prevent_reentrance(t.action, priv)) then {
          // This trigger has the highest priority.
          assert(t.priority == max_pending_priority);
          found_pending = true;
          pending_index  = i;
          pending_action = t.action;
          if pending_action == TA_Breakpoint then {
            pending_tval   = zeros();
            pending_is_gva = false;
          };
          let fired = fire_trigger_after(i);
          assert(fired);
        },
      T_mcontrol6(t) => {
        match t.match_info {
          Some(struct { tval, is_gva, hit, chain_priority, priv = match_priv, _ }) =>
            if hit == Hit_imm_after
              & match_priv == priv
              & chain_priority == max_pending_priority
            then {
              // Though these triggers matched, they may not actually
              // fire due to chain conditions.
              let fired = fire_trigger_after(i);
              if fired then {
                found_pending = true;
                pending_index  = i;
                pending_action = t.action;
                if pending_action == TA_Breakpoint then {
                  pending_tval   = tval;
                  pending_is_gva = is_gva;
                };
              };
            },
          None()  => (),
        }
      },
    }
  };

  if found_pending then Some(pending_action, pending_index, pending_tval, pending_is_gva)
  else None()
}

// update at the end of a step

// Should be called on a (potentially) chain-terminating trigger.
private function new_chain_state(s : MControl6) -> loop_chain_state = {
  assert(not(s.chain));
  if is_some(s.match_info) then InChainWithMatch else InChainWithoutMatch
}

function update_triggers() -> unit = {
  if not(currentlyEnabled(Ext_Sdtrig)) then {
    assert(is_none(written_trigger_index));
    return ();
  };

  assert(num_triggers > 0);

  match written_trigger_index {
    None()    => (),
    Some(idx, TDATA1) => {
      match triggers[idx] {
        T_icount(t) => match t.new_count {
          Some(c) => triggers[idx] = T_icount({t with count = c, new_count = None(), active = true}),
          None()  => assert(t.active),
        },
        _ => (),
      };
      written_trigger_index = None()
    },
    Some(_) => {
      written_trigger_index = None()
    },
  };

  // Scan backwards to clear out partially matched chains.

  assert(num_triggers > 0);

  var chain_state : loop_chain_state = match triggers[num_triggers - 1] {
    T_mcontrol6(s) => if s.chain then InChainWithoutMatch                       // badly terminated chain
                      else new_chain_state(s),
    _              => NotInChain
  };

  foreach (i from num_triggers - 1 downto 0) {
    match triggers[i] {
      T_mcontrol6(s) => match chain_state {
        InChainWithoutMatch => if s.chain then {                                // part of same unmatched chain
                                 triggers[i] = T_mcontrol6({s with match_info = None()})
                               } else chain_state = new_chain_state(s),
        InChainWithMatch    => if s.chain then {
                                 // This will fail if `clear_recent_mcontrol6_load_data_matches()`
                                 // breaks chain validity.
                                 assert(is_some(s.match_info))                  // part of same matched chain
                               } else chain_state = new_chain_state(s),
        NotInChain          => if s.chain then {                                // badly terminated chain
                                 triggers[i] = T_mcontrol6({s with match_info = None()}); // badly terminated chains will not fire
                                 chain_state = InChainWithoutMatch;
                               } else chain_state = new_chain_state(s),
      },
      _  => chain_state = NotInChain,
    }
  }
}
