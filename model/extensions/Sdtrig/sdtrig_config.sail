// =======================================================================================
// This Sail RISC-V architecture model, comprising all files and
// directories except where otherwise noted is subject the BSD
// two-clause license in the LICENSE file.
//
// SPDX-License-Identifier: BSD-2-Clause
// =======================================================================================

// Retain the new bits in the ignored fields.
function make_disabled_trigger(tdata1 : TData1, tdata2 : xlenbits, textra : TExtra) -> Trigger =
  T_disabled(struct { dmode  = false,
                      data   = tdata1[data],
                      tdata2 = tdata2,
                      textra })

// Forward declaration.
val allow_chain_at : (trigger_index) -> bool

function is_supported_textra(opt_cfg : option(textra_config), textra : TExtra) -> bool =
  match opt_cfg {
    // For now, triggers that do not use `textra` need `tdata3` to be zeroed.
    None()    => TExtra_to_bits(textra) == zeros(),
    Some(cfg) => ((textra.mhselect != zeros()) ==> (cfg.mhselect.mcontext_match | cfg.mhselect.vmid_match)) &
                 ((textra.sselect != zeros()) ==> (cfg.sselect.scontext_match | cfg.sselect.asid_match)) &
                 ((textra.sbytemask != zeros()) ==> cfg.sselect.scontext_match),
  }

// TODO: support enabling tdata1.dmode when Debug Mode is supported with Sdext.
function make_trigger(idx : trigger_index, tdata1 : TData1, tdata2 : xlenbits, textra : TExtra) -> Trigger = {
  let tt = tdata1[trig_type];
  if not(is_legal_trigger_type(tt)) then {
    if get_config_print_trigger()
    then print_log("Cannot create unsupported trigger type " ^ bits_str(tt) ^ ".");
    return make_disabled_trigger(tdata1, tdata2, textra)
  };

  let tt = trig_type_bits(tt);
  if tt == TT_disabled then {
    if get_config_print_trigger()
    then print_log("Disabling trigger at index " ^ dec_str(idx) ^ ".");
    return make_disabled_trigger(tdata1, tdata2, textra)
  };

  let cfg : trigger_config = match find_trigger_config_at(tt, idx, configured_triggers) {
    None() => {
      if get_config_print_trigger()
      then print_log("Cannot create trigger type " ^ trig_type_name(tt) ^ " at index " ^ dec_str(idx) ^ ".");
      return make_disabled_trigger(tdata1, tdata2, textra)
    },
    Some(cfg) => cfg,
  };

  let textra_bits = TExtra_to_bits(textra);

  match tt {
    TT_icount => {
      let cfg : icount_config = match get_icount_config(cfg) {
        Some(cfg) => cfg,
        None()    => internal_error(__FILE__, __LINE__, "unexpected trigger config found for icount"),
      };

      let v = Mk_ICount_bits(tdata1.bits);
      let act = v[action];
      let count = if cfg.count_is_hardwired_one then zero_extend(0x1) else v[count];

      let is_action_supported = is_supported_action(act);
      let is_textra_supported = is_supported_textra(cfg.textra_cfg, textra);
      let is_valid_config     = is_action_supported & is_textra_supported;

      if is_valid_config then {
        T_icount(struct {
          cfg,
          dmode = false,
          vs = if cfg.allowed_modes.vs & currentlyEnabled(Ext_H) then bool_bit(v[vs]) else false,
          vu = if cfg.allowed_modes.vu & currentlyEnabled(Ext_H) then bool_bit(v[vu]) else false,
          hit = bool_bit(v[hit]),
          count,
          new_count = Some(count),
          m = if cfg.allowed_modes.m then bool_bit(v[m]) else false,
          pending = bool_bit(v[pending]),
          s = if cfg.allowed_modes.s & currentlyEnabled(Ext_S) then bool_bit(v[s]) else false,
          u = if cfg.allowed_modes.u & currentlyEnabled(Ext_U) then bool_bit(v[u]) else false,
          action = trig_action(act),
          active = false,
          tdata2,
          textra,
          priority = trigger_priority(tt),
        })
      } else {
        if get_config_print_trigger() then {
          if not(is_action_supported)
          then print_log("Cannot create trigger type " ^ trig_type_name(tt) ^ " due to unsupported action " ^ bits_str(act) ^ ".");
          if not(is_textra_supported)
          then print_log("Cannot create trigger type " ^ trig_type_name(tt) ^ " due to unsupported textra.");
        };
        make_disabled_trigger(tdata1, tdata2, textra)
      }
    },
    TT_itrigger => {
      let cfg : itrigger_config = match get_itrigger_config(cfg) {
        Some(cfg) => cfg,
        None()    => internal_error(__FILE__, __LINE__, "unexpected trigger config found for itrigger"),
      };
      let v = Mk_IETrigger_bits(tdata1.bits);
      let act = v[action];

      let is_action_supported     = is_supported_action(act);
      let is_interrupts_supported = (tdata2 & cfg.supported_interrupts) == tdata2;
      let is_textra_supported     = is_supported_textra(cfg.textra_cfg, textra);
      let is_valid_config         = is_action_supported & is_interrupts_supported & is_textra_supported;

      if is_valid_config then {
        T_itrigger(struct {
          cfg,
          dmode = false,
          hit = bool_bit(v[hit]),
          vs = if cfg.allowed_modes.vs & currentlyEnabled(Ext_H) then bool_bit(v[vs]) else false,
          vu = if cfg.allowed_modes.vu & currentlyEnabled(Ext_H) then bool_bit(v[vu]) else false,
          // Update this once non-maskable interrupts are supported.
          nmi = false,
          m = if cfg.allowed_modes.m then bool_bit(v[m]) else false,
          s = if cfg.allowed_modes.s & currentlyEnabled(Ext_S) then bool_bit(v[s]) else false,
          u = if cfg.allowed_modes.u & currentlyEnabled(Ext_U) then bool_bit(v[u]) else false,
          action = trig_action(act),
          tdata2 = tdata2,
          textra,
          pending = false,
          priority = trigger_priority(tt),
        })
      } else {
        if get_config_print_trigger() then {
          if not(is_action_supported)
          then print_log("Cannot create trigger type " ^ trig_type_name(tt) ^ " with unsupported action " ^ bits_str(act) ^ ".");
          if not(is_interrupts_supported)
          then print_log("Cannot create trigger type " ^ trig_type_name(tt) ^ " with unsupported interrupts " ^ bits_str(tdata2) ^ " (supported = " ^ bits_str(cfg.supported_interrupts) ^ ").");
          if not(is_textra_supported)
          then print_log("Cannot create trigger type " ^ trig_type_name(tt) ^ " due to unsupported textra.");
        };
        make_disabled_trigger(tdata1, tdata2, textra)
      }
    },
    TT_etrigger => {
      let cfg : etrigger_config = match get_etrigger_config(cfg) {
        Some(cfg) => cfg,
        None()    => internal_error(__FILE__, __LINE__, "unexpected trigger config found for etrigger"),
      };
      let v = Mk_IETrigger_bits(tdata1.bits);
      let act = v[action];

      let is_action_supported     = is_supported_action(act);
      let is_exceptions_supported = (tdata2 & cfg.supported_exceptions) == tdata2;
      let is_textra_supported     = is_supported_textra(cfg.textra_cfg, textra);
      let is_valid_config         = is_action_supported & is_exceptions_supported & is_textra_supported;

      if is_valid_config then {
        T_etrigger(struct {
          cfg,
          dmode = false,
          hit = bool_bit(v[hit]),
          vs = if cfg.allowed_modes.vs & currentlyEnabled(Ext_H) then bool_bit(v[vs]) else false,
          vu = if cfg.allowed_modes.vu & currentlyEnabled(Ext_H) then bool_bit(v[vu]) else false,
          m  = if cfg.allowed_modes.m then bool_bit(v[m]) else false,
          s  = if cfg.allowed_modes.s & currentlyEnabled(Ext_S) then bool_bit(v[s]) else false,
          u  = if cfg.allowed_modes.u & currentlyEnabled(Ext_U) then bool_bit(v[u]) else false,
          action = trig_action(act),
          tdata2 = tdata2,
          textra,
          pending = false,
          priority = trigger_priority(tt),
        })
      } else {
        if get_config_print_trigger() then {
          if not(is_action_supported)
          then print_log("Cannot create trigger type " ^ trig_type_name(tt) ^ " with unsupported action " ^ bits_str(act) ^ ".");
          if not(is_exceptions_supported)
          then print_log("Cannot create trigger type " ^ trig_type_name(tt) ^ " with unsupported exceptions " ^ bits_str(tdata2) ^ " (supported = " ^ bits_str(cfg.supported_exceptions) ^ ").");
          if not(is_textra_supported)
          then print_log("Cannot create trigger type " ^ trig_type_name(tt) ^ " due to unsupported textra.");
        };
        make_disabled_trigger(tdata1, tdata2, textra)
      }
    },
    TT_mcontrol6 => {
      let cfg : mcontrol6_config = match get_mcontrol6_config(cfg) {
        Some(cfg) => cfg,
        None()    => internal_error(__FILE__, __LINE__, "unexpected trigger config found for mcontrol6"),
      };

      let maskmax = cfg.maskmax6;
      // This is validated in `validate_config`.
      assert(0 < maskmax & maskmax < xlen);

      let v = Mk_MControl6_bits(tdata1.bits);
      let act = v[action];
      let select = compare_select_bits(v[select]);
      let t_match = v[t_match];

      let is_size_supported      = is_supported_match_size(cfg.supported_address_access_sizes, cfg.supported_data_access_sizes, v[size], select);
      let is_action_supported    = is_supported_action(zero_extend(act));
      // For now, support all legal matches
      let is_match_supported     = is_legal_match_val(t_match);
      let is_compare_value_valid =
        is_match_supported &
        ((trig_match_val(t_match) != TM_NAPOT & trig_match_val(t_match) != TM_NOT_NAPOT)
         | is_valid_napot_compare_value(tdata2, maskmax));
      let is_textra_supported    = is_supported_textra(cfg.textra_cfg, textra);

      let chain = if cfg.allow_chain & bool_bit(v[chain]) then allow_chain_at(idx) else false;

      let load    = bool_bit(v[load]);
      let store   = bool_bit(v[store]);
      let execute = bool_bit(v[execute]);
      let accesses_are_supported = are_supported_accesses(cfg.allowed_accesses, load, store, execute);

      let is_valid_config = is_size_supported & is_action_supported &
                            is_match_supported & is_compare_value_valid & is_textra_supported &
                            accesses_are_supported;

      if is_valid_config then {
        T_mcontrol6(struct {
          cfg,
          dmode = false,
          // Always match perfectly.
          uncertain = false,
          // A new trigger hasn't yet fired.
          hit = Hit_false,
          vs = if cfg.allowed_modes.vs & currentlyEnabled(Ext_H) then bool_bit(v[vs]) else false,
          vu = if cfg.allowed_modes.vu & currentlyEnabled(Ext_H) then bool_bit(v[vu]) else false,
          select,
          size = trig_match_size(v[size]),
          action = trig_action(zero_extend(act)),
          chain,
          t_match = trig_match_val(v[t_match]),
          m = if cfg.allowed_modes.m then bool_bit(v[m]) else false,
          // Always match perfectly.
          uncertainen = false,
          s = if cfg.allowed_modes.s & currentlyEnabled(Ext_S) then bool_bit(v[s]) else false,
          u = if cfg.allowed_modes.u & currentlyEnabled(Ext_U) then bool_bit(v[u]) else false,
          execute,
          store,
          load,
          tdata2,
          textra,
          match_info = None(),
        })
      } else {
        if get_config_print_trigger() then {
          if not(is_action_supported)
          then print_log("Cannot create trigger type " ^ trig_type_name(tt) ^ " with unsupported action " ^ bits_str(act) ^ ".");
          if not(is_size_supported)
          then print_log("Cannot create trigger type " ^ trig_type_name(tt) ^ " with unsupported match size " ^ bits_str(v[size]) ^ ".");
          if not(is_match_supported)
          then print_log("Cannot create trigger type " ^ trig_type_name(tt) ^ " with unsupported match " ^ bits_str(t_match) ^ ".");
          if is_match_supported & not(is_size_supported)
          then print_log("Cannot create trigger type " ^ trig_type_name(tt) ^ " with invalid NAPOT compare value " ^ bits_str(tdata2) ^ ".");
          if not(is_textra_supported)
          then print_log("Cannot create trigger type " ^ trig_type_name(tt) ^ " due to unsupported textra.");
          if not(accesses_are_supported)
          then print_log("Cannot create trigger type " ^ trig_type_name(tt) ^ " due to an unsupported access combination.");
        };
        make_disabled_trigger(tdata1, tdata2, textra)
      }
    },
    // TODO: other trigger types.
    _ => {
      if get_config_print_trigger()
      then print_log("Creating disabled trigger for type '" ^ trig_type_name(tt) ^ "'.");
      make_disabled_trigger(tdata1, tdata2, textra)
    },
  }
}

// Handle a minimal set of writes to tdata1 registers.
function trigger_write_tdata1(idx : trigger_index, t : Trigger, tdata1 : xlenbits) -> Trigger = {
  let tdata1_bitfield = Mk_TData1(tdata1);

  let disable = tdata1 == zeros() | tdata1_bitfield[trig_type] == trig_type_bits(TT_disabled);
  if disable then {
    let newt = make_disabled_trigger(tdata1_bitfield, tdata2_of_trigger(t), textra_of_trigger(t));
    if get_config_print_trigger()
    then print_log(trigger_name(newt) ^ " trigger #" ^ dec_str(idx) ^ " (was " ^ trigger_name(t) ^ ").");
    return newt
  };

  match t {
    T_disabled(s) => {
      let newt = make_trigger(idx, tdata1_bitfield, s.tdata2, s.textra);
      if get_config_print_trigger()
      then print_log(trigger_name(newt) ^ " trigger #" ^ dec_str(idx) ^ ": enabled (was " ^ trigger_name(t) ^ ").");
      newt
    },
    T_icount(s) => {
      let cfg = s.cfg;
      let data = Mk_ICount_bits(tdata1);
      let hit = data[hit];
      let pending = data[pending];
      let count = if cfg.count_is_hardwired_one then zero_extend(0x1) else data[count];

      let s = {s with
        vs = if cfg.allowed_modes.vs & currentlyEnabled(Ext_H) then bool_bit(data[vs]) else false,
        vu = if cfg.allowed_modes.vu & currentlyEnabled(Ext_H) then bool_bit(data[vu]) else false,
        m  = if cfg.allowed_modes.m then bool_bit(data[m]) else false,
        s  = if cfg.allowed_modes.s & currentlyEnabled(Ext_S) then bool_bit(data[s]) else false,
        u  = if cfg.allowed_modes.u & currentlyEnabled(Ext_U) then bool_bit(data[u]) else false,
      };

      if get_config_print_trigger()
      then print_log(trigger_name(t) ^ " trigger #" ^ dec_str(idx) ^ ": hit <- " ^ bits_str(hit) ^ ", count <- " ^ bits_str(count));
      T_icount({s with hit = bool_bit(hit), pending = bool_bit(pending), new_count = Some(count)})
    },
    T_itrigger(s) => {
      let cfg = s.cfg;
      let data = Mk_IETrigger_bits(tdata1);
      let hit = data[hit];

      let s = {s with
        vs = if cfg.allowed_modes.vs & currentlyEnabled(Ext_H) then bool_bit(data[vs]) else false,
        vu = if cfg.allowed_modes.vu & currentlyEnabled(Ext_H) then bool_bit(data[vu]) else false,
        m  = if cfg.allowed_modes.m then bool_bit(data[m]) else false,
        s  = if cfg.allowed_modes.s & currentlyEnabled(Ext_S) then bool_bit(data[s]) else false,
        u  = if cfg.allowed_modes.u & currentlyEnabled(Ext_U) then bool_bit(data[u]) else false,
      };

      if get_config_print_trigger()
      then print_log(trigger_name(t) ^ " trigger #" ^ dec_str(idx) ^ ": hit <- " ^ bits_str(hit));
      T_itrigger({s with hit = bool_bit(hit)})
    },
    T_etrigger(s) => {
      let cfg = s.cfg;
      let data = Mk_IETrigger_bits(tdata1);
      let hit = data[hit];

      let s = {s with
        vs = if cfg.allowed_modes.vs & currentlyEnabled(Ext_H) then bool_bit(data[vs]) else false,
        vu = if cfg.allowed_modes.vu & currentlyEnabled(Ext_H) then bool_bit(data[vu]) else false,
        m  = if cfg.allowed_modes.m then bool_bit(data[m]) else false,
        s  = if cfg.allowed_modes.s & currentlyEnabled(Ext_S) then bool_bit(data[s]) else false,
        u  = if cfg.allowed_modes.u & currentlyEnabled(Ext_U) then bool_bit(data[u]) else false,
      };

      if get_config_print_trigger()
      then print_log(trigger_name(t) ^ " trigger #" ^ dec_str(idx) ^ ": hit <- " ^ bits_str(hit));
      T_etrigger({s with hit = bool_bit(hit)})
    },
    T_mcontrol6(s) => {
      let cfg = s.cfg;

      let maskmax = cfg.maskmax6;
      // This is validated in `validate_config`.
      assert(0 < maskmax & maskmax < xlen);

      let data = Mk_MControl6_bits(tdata1);
      let act = data[action];
      let select = compare_select_bits(data[select]);
      let hit = hit_bits(data[hit1] @ data[hit0]);
      let t_match = data[t_match];

      let is_size_supported      = is_supported_match_size(cfg.supported_address_access_sizes, cfg.supported_data_access_sizes, data[size], select);
      let is_action_supported    = is_supported_action(zero_extend(act));
      let is_match_supported     = is_legal_match_val(t_match);
      let is_compare_value_valid =
        is_match_supported &
        ((trig_match_val(t_match) != TM_NAPOT & trig_match_val(t_match) != TM_NOT_NAPOT)
         | is_valid_napot_compare_value(s.tdata2, maskmax));

      let load    = bool_bit(data[load]);
      let store   = bool_bit(data[store]);
      let execute = bool_bit(data[execute]);
      let accesses_are_supported = are_supported_accesses(cfg.allowed_accesses, load, store, execute);

      let is_valid_config = is_size_supported & is_action_supported &
                            is_match_supported & is_compare_value_valid &
                            accesses_are_supported;

      // Make changes only if the whole write is valid.
      let s = if is_valid_config then {
                if get_config_print_trigger()
                then print_log(trigger_name(t) ^ " trigger #" ^ dec_str(idx) ^ ": reconfigured with hit <- " ^ hit_name(hit));
                {s with
                  hit,
                  select,
                  size    = trig_match_size(data[size]),
                  action  = trig_action(zero_extend(act)),
                  t_match = trig_match_val(t_match),
                  vs = if cfg.allowed_modes.vs & currentlyEnabled(Ext_H) then bool_bit(data[vs]) else false,
                  vu = if cfg.allowed_modes.vu & currentlyEnabled(Ext_H) then bool_bit(data[vu]) else false,
                  m  = if cfg.allowed_modes.m then bool_bit(data[m]) else false,
                  s  = if cfg.allowed_modes.s & currentlyEnabled(Ext_S) then bool_bit(data[s]) else false,
                  u  = if cfg.allowed_modes.u & currentlyEnabled(Ext_U) then bool_bit(data[u]) else false,
                  load,
                  store,
                  execute,
                  // For now, do not allow changing the chain bit once
                  // a trigger has been configured since this might
                  // invalidate the validity of an existing chain.
                }
              } else {
                if get_config_print_trigger() then {
                  let tt = TT_mcontrol6;
                  if not(is_action_supported)
                  then print_log("Cannot reconfigure trigger type " ^ trig_type_name(tt) ^ " with unsupported action " ^ bits_str(act) ^ ".");
                  if not(is_size_supported)
                  then print_log("Cannot reconfigure trigger type " ^ trig_type_name(tt) ^ " with unsupported match size " ^ bits_str(data[size]) ^ ".");
                  if not(is_match_supported)
                  then print_log("Cannot reconfigure trigger type " ^ trig_type_name(tt) ^ " with unsupported match " ^ bits_str(t_match) ^ ".");
                  if is_match_supported & not(is_compare_value_valid)
                  then print_log("Cannot reconfigure trigger type " ^ trig_type_name(tt) ^ " with invalid NAPOT compare value " ^ bits_str(s.tdata2) ^ ".");
                  if not(accesses_are_supported)
                  then print_log("Cannot reconfigure trigger type " ^ trig_type_name(tt) ^ " due to an unsupported access combination.");
                };
                s
              };

      T_mcontrol6(s)
    },
  }
}

// For now, ignore most writes to `tdata2` of non-disabled triggers.
function trigger_write_tdata2(idx : trigger_index, t : Trigger, tdata2 : xlenbits) -> Trigger =
  match t {
    T_disabled(s) => {
      if get_config_print_trigger()
      then print_log(trigger_name(t) ^ " trigger #" ^ dec_str(idx) ^ ": tdata2 <- " ^ bits_str(tdata2));
      T_disabled({s with tdata2 = tdata2})
    },
    T_mcontrol6(s) => {
      let maskmax = s.cfg.maskmax6;
      // This is validated in `validate_config()`.
      assert(0 < maskmax & maskmax < xlen);

      let legalized = if s.t_match == TM_NAPOT | s.t_match == TM_NOT_NAPOT
                      then legalize_napot_compare_value(tdata2, maskmax)
                      else tdata2;
      if get_config_print_trigger()
      then print_log(trigger_name(t) ^ " trigger #" ^ dec_str(idx) ^ ": tdata2 <- " ^ bits_str(legalized) ^ " (write=" ^ bits_str(tdata2) ^ ")");
      T_mcontrol6({s with tdata2 = legalized})
    },
    T_itrigger(s) => {
      let legalized = tdata2 & s.cfg.supported_interrupts;
      if get_config_print_trigger()
      then print_log(trigger_name(t) ^ " trigger #" ^ dec_str(idx) ^ ": tdata2 <- " ^ bits_str(legalized) ^ " (write=" ^ bits_str(tdata2) ^ ")");
      T_itrigger({s with tdata2 = legalized})
    },
    T_etrigger(s) => {
      let legalized = tdata2 & s.cfg.supported_exceptions;
      if get_config_print_trigger()
      then print_log(trigger_name(t) ^ " trigger #" ^ dec_str(idx) ^ ": tdata2 <- " ^ bits_str(legalized) ^ " (write=" ^ bits_str(tdata2) ^ ")");
      T_etrigger({s with tdata2 = legalized})
    },
    _ => {
      if get_config_print_trigger()
      then print_log(trigger_name(t) ^ " trigger #" ^ dec_str(idx) ^ ": ignoring write to tdata2 of " ^ bits_str(tdata2));
      t
    },
  }

function update_textra(opt_cfg : option(textra_config), original : TExtra, tdata3 : xlenbits) -> TExtra =
  match opt_cfg {
    // For now, this will not let `tdata3` be modified for triggers that don't use `textra`.  This might
    // need to be made configurable later.
    None()    => original,
    Some(cfg) => make_trigger_textra(cfg, tdata3)
  }

function trigger_write_tdata3(idx : trigger_index, t : Trigger, tdata3 : xlenbits) -> Trigger = {
match t {
    T_disabled(s)  => {
      let textra = make_trigger_textra(disabled_textra_config, tdata3);
      if get_config_print_trigger()
      then print_log(trigger_name(t) ^ " trigger #" ^ dec_str(idx) ^ ": tdata3 <- " ^ bits_str(TExtra_to_bits(textra)) ^ " (write=" ^ bits_str(tdata3) ^ ")");
      T_disabled({s with textra})
    },
    T_icount(s)    => {
      let textra = update_textra(s.cfg.textra_cfg, s.textra, tdata3);
      if get_config_print_trigger()
      then print_log(trigger_name(t) ^ " trigger #" ^ dec_str(idx) ^ ": tdata3 <- " ^ bits_str(TExtra_to_bits(textra)) ^ " (write=" ^ bits_str(tdata3) ^ ")");
      T_icount({s with textra})
    },
    T_itrigger(s)  => {
      let textra = update_textra(s.cfg.textra_cfg, s.textra, tdata3);
      if get_config_print_trigger()
      then print_log(trigger_name(t) ^ " trigger #" ^ dec_str(idx) ^ ": tdata3 <- " ^ bits_str(TExtra_to_bits(textra)) ^ " (write=" ^ bits_str(tdata3) ^ ")");
      T_itrigger({s with textra})
    },
    T_etrigger(s)  => {
      let textra = update_textra(s.cfg.textra_cfg, s.textra, tdata3);
      if get_config_print_trigger()
      then print_log(trigger_name(t) ^ " trigger #" ^ dec_str(idx) ^ ": tdata3 <- " ^ bits_str(TExtra_to_bits(textra)) ^ " (write=" ^ bits_str(tdata3) ^ ")");
      T_etrigger({s with textra})
    },
    T_mcontrol6(s) => {
      let textra = update_textra(s.cfg.textra_cfg, s.textra, tdata3);
      if get_config_print_trigger()
      then print_log(trigger_name(t) ^ " trigger #" ^ dec_str(idx) ^ ": tdata3 <- " ^ bits_str(TExtra_to_bits(textra)) ^ " (write=" ^ bits_str(tdata3) ^ ")");
      T_mcontrol6({s with textra})
    },
  }
}
