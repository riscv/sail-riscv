// =======================================================================================
// This Sail RISC-V architecture model, comprising all files and
// directories except where otherwise noted is subject the BSD
// two-clause license in the LICENSE file.
//
// SPDX-License-Identifier: BSD-2-Clause
// =======================================================================================

type trigger_priority = range(0, 4)

let max_trigger_priority : trigger_priority = 4
let min_trigger_priority : trigger_priority = 0

private enum MControl_Variant = {
  MControl_Fetch_Address,
  MControl_Fetch_Data,
  MControl_Data_Address,
  MControl_Store_Data,
  MControl_Load_Data,
}

function mcontrol_priority(m : MControl_Variant) -> trigger_priority =
  match m {
    // Load data triggers (which includes AMO data) are implemented as
    // `after` triggers, which have the highest priority.
    MControl_Load_Data     => 4,
    MControl_Fetch_Address => 3,
    MControl_Fetch_Data    => 2,
    MControl_Data_Address  => 1,
    MControl_Store_Data    => 1,
    // The model does not implement 'load data before' triggers,
    // which would otherwise have priority 0.
  }

private function trigger_priority(t : Trig_Type) -> trigger_priority =
  match t {
    TT_icount    => 4,
    TT_itrigger  => 4,
    TT_etrigger  => 4,
    // This should not be called for `mcontrol6` triggers; they should
    // use `mcontrol_priority()` directly.  This should also not be
    // called for other trigger types.
    _            => internal_error(__FILE__, __LINE__, "unimplemented priority for unexpected trigger type: " ^ trig_type_name(t)),
  }
