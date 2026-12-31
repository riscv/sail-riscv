#pragma once

#include "sail.h"

class callbacks_if;

namespace hart {

class Model;

struct zMemoryAccessTypezIEmem_payloadz5zK;
struct zPTW_Error;
struct zz5vecz8z5unionz0zzoptionzzIRTLB_EntryzzKz9;
struct ztuple_z8z5boolzCz0z5sbv64z9;

enum zPrivilege : int;
enum zTranslationStage : int;
enum zEvent : int;

} // namespace hart

// The Model class derives from this one so when Sail calls C callback
// functions it actually calls methods of this class. However they are
// virtual functions so they actually call the Platform implementations
// (see riscv_model_impl.h). It's done this way because:
//
// a) This allows the platform implementation to access the Model.
// b) This allows exposing the Model in the library without fixing
//    the Platform implementation.

class PlatformInterface {
public:
  virtual unit fetch_callback(sbits pc, sbits opcode);

  virtual unit mem_write_callback(
    hart::zPrivilege privilege,
    hart::zMemoryAccessTypezIEmem_payloadz5zK access,
    sbits paddr,
    int64_t width,
    lbits value
  );

  virtual unit mem_read_callback(
    hart::zPrivilege privilege,
    hart::zMemoryAccessTypezIEmem_payloadz5zK access,
    sbits paddr,
    int64_t width,
    lbits value
  );

  virtual unit mem_exception_callback(sbits paddr, uint64_t num_of_exception);

  virtual unit xreg_write_callback(sbits reg, sbits value);

  virtual unit freg_write_callback(uint64_t reg, sbits value);

  virtual unit csr_write_callback(uint64_t reg, sbits value);

  virtual unit csr_read_callback(uint64_t reg, sbits value);

  virtual unit vreg_write_callback(uint64_t reg, lbits value);

  virtual unit pc_write_callback(sbits new_pc);

  virtual unit redirect_callback(sbits new_pc);

  virtual unit trap_callback(bool is_interrupt, fbits cause);
  virtual unit xret_callback(bool is_mret);
  virtual unit instret_callback(unit);

  virtual unit trigger_match_callback(sail_int index);
  virtual unit trigger_fire_callback(sail_int index);

  // Page table walk callbacks
  virtual unit ptw_start_callback(
    hart::zTranslationStage stage,
    int64_t level,
    uint64_t vpn,
    hart::zMemoryAccessTypezIEmem_payloadz5zK access_type,
    hart::zPrivilege privilege
  );
  virtual unit ptw_step_callback(hart::zTranslationStage stage, int64_t level, sbits pte_addr, uint64_t pte);
  virtual unit ptw_success_callback(hart::zTranslationStage stage, int64_t level, uint64_t final_ppn);
  virtual unit ptw_fail_callback(
    hart::zTranslationStage stage,
    int64_t level,
    hart::zPTW_Error error_type,
    sbits pte_addr
  );

  virtual unit tlb_add_callback(hart::zz5vecz8z5unionz0zzoptionzzIRTLB_EntryzzKz9 tlb, uint64_t index);
  virtual unit tlb_flush_begin_callback(unit);
  virtual unit tlb_flush_callback(uint64_t index);
  virtual unit tlb_flush_end_callback(hart::zz5vecz8z5unionz0zzoptionzzIRTLB_EntryzzKz9 tlb);

  // Events
  virtual bool validate_event_selectors(unit);
  virtual unit event_callback(hart::zEvent ev, hart::zPrivilege privilege);
  virtual unit event_csr_write_callback(int64_t index, uint64_t old_selector, uint64_t new_selector);
  virtual unit dispatch_events(unit);

  // Provides entropy for the scalar cryptography extension.
  virtual mach_bits plat_get_16_random_bits(unit);

  virtual unit load_reservation(sbits, uint64_t);
  virtual bool match_reservation(sbits);
  virtual unit cancel_reservation(unit);

  virtual bool valid_reservation(unit);

  // MMIO devices
  virtual bool within_platform_mmio(sbits addr, int64_t width);
  virtual hart::ztuple_z8z5boolzCz0z5sbv64z9 platform_mmio_read(sbits hartid, sbits addr, int64_t width);
  virtual bool platform_mmio_write(sbits hartid, sbits addr, int64_t width, sbits data);

  virtual uint64_t clint_get_mtime(unit);
  virtual uint64_t clint_get_hart_mtimecmp(unit);
  virtual bool clint_machine_software_interrupt_pending(unit);
  virtual unit clint_tick_clock(unit);

  virtual bool htif_done(unit);
  virtual uint64_t htif_exit_code(unit);

  virtual unit plat_term_write(mach_bits);

  virtual bool sys_enable_experimental_extensions(unit);

  virtual unit print_string(const_sail_string prefix, const_sail_string msg);
  virtual unit print_log(const_sail_string s);
  virtual unit print_log_instr(const_sail_string s, uint64_t pc);
  virtual unit print_step(unit);

  virtual bool get_config_print_instr(unit);
  virtual bool get_config_print_clint(unit);
  virtual bool get_config_print_exception(unit);
  virtual bool get_config_print_interrupt(unit);
  virtual bool get_config_print_trigger(unit);
  virtual bool get_config_print_htif(unit);
  virtual bool get_config_print_pma(unit);
  virtual bool get_config_print_pmp(unit);
  virtual bool get_config_rvfi(unit);
  virtual bool get_config_use_abi_names(unit);

  virtual mach_bits get_initramfs_base(unit);
  virtual mach_bits get_initramfs_size(unit);
};
