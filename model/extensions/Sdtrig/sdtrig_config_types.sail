// =======================================================================================
// This Sail RISC-V architecture model, comprising all files and
// directories except where otherwise noted is subject the BSD
// two-clause license in the LICENSE file.
//
// SPDX-License-Identifier: BSD-2-Clause
// =======================================================================================

// The types used for the configuration file.  These try to capture
// the optionality in the trigger configuration.

struct mhselect_config = {
  mcontext_match : bool,
  vmid_match     : bool,
}

struct sselect_config = {
  scontext_match : bool,
  asid_match     : bool,
}

struct textra_config = {
  mhselect : mhselect_config,
  sselect  : sselect_config,
}

struct supported_address_access_sizes = {
  bits8   : bool,
  bits16  : bool,
  bits32  : bool,
  bits48  : bool,
  bits64  : bool,
  bits128 : bool,
}

struct supported_data_access_sizes = {
  bits8   : bool,
  bits16  : bool,
  bits32  : bool,
  bits48  : bool,
  bits64  : bool,
}

struct trigger_privilege_modes = {
  m  : bool,
  s  : bool,
  u  : bool,
  vs : bool,
  vu : bool,
}

private enum Allowed_Accesses = {
  Allow_Only_R, Allow_Only_W, Allow_Only_X,
  Allow_Only_RW, Allow_Only_RX, Allow_Only_WX,
  Allow_Any_One, Allow_Any_Two, Allow_All,
}

struct mcontrol6_config = {
  maskmax6                             : nat,
  address_select_matches_all_addresses : bool,
  supported_address_access_sizes       : supported_address_access_sizes,
  supported_data_access_sizes          : supported_data_access_sizes,
  allowed_modes                        : trigger_privilege_modes,
  allowed_accesses                     : Allowed_Accesses,
  allow_chain                          : bool,
  textra_cfg                           : option(textra_config),
  tselects                             : list(config_trigger_index),
}

struct icount_config = {
  count_is_hardwired_one  : bool,
  self_write_sets_pending : bool,
  allowed_modes           : trigger_privilege_modes,
  textra_cfg              : option(textra_config),
  tselects                : list(config_trigger_index),
}

struct itrigger_config = {
  supported_interrupts    : xlenbits,
  allowed_modes           : trigger_privilege_modes,
  textra_cfg              : option(textra_config),
  tselects                : list(config_trigger_index),
}

struct etrigger_config = {
  supported_exceptions    : xlenbits,
  allowed_modes           : trigger_privilege_modes,
  textra_cfg              : option(textra_config),
  tselects                : list(config_trigger_index),
}

union trigger_config = {
  mcontrol6 : mcontrol6_config,
  icount    : icount_config,
  itrigger  : itrigger_config,
  etrigger  : etrigger_config,
}

let configured_triggers : list(trigger_config) = config extensions.Sdtrig.triggers
