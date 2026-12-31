#pragma once

#include "devices.h"

// CLINT (Core Local Interruptor), based on Spike.

// This implements the interrupt controller interface for a platform
// containing a single hart only. Typically the `msip` and `mtimecmp`
// registers below are exposed as an array in a CLINT. The CLINT
// implementation here is currently hard-coded to use the `msip` and
// `mtimecmp` for the hart identified by `mhartid`.  The CLINT
// serves 4095 harts, so the register arrays have 4095 entries and are
// indexed by their `mhartid`.  Harts with out-of-range `mhartid` values
// cannot be served by the CLINT.

class CLINT : public device_t {
public:
  // CLINT memory-mapped IO

  // relative address map:
  //
  // 0000 msip hart 0         -- memory-mapped software interrupt
  // 0004 msip hart 1
  // 4000 mtimecmp hart 0 lo  -- memory-mapped timer thresholds
  // 4004 mtimecmp hart 0 hi
  // 4008 mtimecmp hart 1 lo
  // 400c mtimecmp hart 1 hi
  // bff8 mtime lo            -- memory-mapped clocktimer value
  // bffc mtime hi
  // -----------------------
  // c000

  static constexpr uint64_t MSIP_BASE = 0x00000U;
  static constexpr uint64_t MTIMECMP_BASE = 0x04000U;
  static constexpr uint64_t MTIMECMP_BASE_HI = 0x04004U;
  static constexpr uint64_t MTIME_BASE = 0x0bff8U;
  static constexpr uint64_t MTIME_BASE_HI = 0x0bffcU;
  static constexpr uint64_t CLINT_SPAN = 0x0C000U;

  CLINT(ModelImpl &model, uint64_t base_addr, bool trace_on);

  const std::string &name() const override {
    return m_name;
  }

  uint64_t mmio_span() const override {
    return CLINT_SPAN;
  }

  bool mmio_read(uint64_t hartid, uint64_t addr, uint64_t width, uint64_t &data) override;
  bool mmio_write(uint64_t hartid, uint64_t addr, uint64_t width, uint64_t data) override;

  void tick() override;

  // CLINT specific APIs

  uint64_t mtime() const {
    return m_mtime;
  }

  uint64_t hart_mtimecmp() const {
    return m_mtimecmp;
  }

  bool machine_software_interrupt_pending() const {
    return (m_msip & 0x1U) != 0;
  }

private:
  std::string m_name = "clint";
  uint64_t m_base_addr;
  bool m_trace_on;
  int m_pad_width = 0;

  // Each `msip` register is a 32-bit wide register where the upper 31
  // bits are tied to 0. The least significant bit is reflected in the
  // `MSIP` bit of the `mip` CSR. Other bits in the `msip` registers are
  // hardwired to zero. On reset, each `msip` register is cleared to zero.
  uint32_t m_msip = 0;

  // Each hart has a memory-mapped `mtimecmp` register.
  uint64_t m_mtimecmp = 0;

  // This is a platform-wide memory-mapped register that counts the
  // number of cycles from the system clock.
  uint64_t m_mtime = 0;
};
