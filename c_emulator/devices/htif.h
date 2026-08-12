#pragma once

#include "common_utils.h"
#include "devices.h"

#include <cassert>
#include <optional>

class command_t {
public:
  command_t() : m_cmd(0) {
  }
  explicit command_t(uint64_t cmd) : m_cmd(cmd) {
  }

  uint8_t device() {
    return m_cmd >> 56;
  }
  uint8_t cmd() {
    return m_cmd >> 48;
  }
  uint64_t payload() {
    return (m_cmd << 16) >> 16;
  }
  uint64_t high() {
    return high_word(m_cmd);
  }
  uint64_t low() {
    return low_word(m_cmd);
  }
  uint64_t raw() {
    return m_cmd;
  }
  void reset() {
    m_cmd = 0;
  }

private:
  uint64_t m_cmd;
};

// This implements only the console fragment of the HTIF device from
// Spike.  It only implements the `to_host` portion of the interface.
class HTIF : public device_t {
public:
  HTIF(ModelImpl &model, uint64_t tohost_addr, int term_fd, bool trace_on);

  const std::string &name() const override {
    return m_name;
  }

  // This device spans 8 bytes at each address.
  uint64_t mmio_span() const override {
    return 8;
  }

  bool mmio_read(uint64_t hartid, uint64_t addr, uint64_t width, uint64_t &data) override;
  bool mmio_write(uint64_t hartid, uint64_t addr, uint64_t width, uint64_t data) override;

  bool should_exit() const {
    return m_exit_code.has_value();
  }

  int exit_code() const {
    assert(m_exit_code.has_value());
    return m_exit_code.value();
  }

private:
  void exec_current_command();
  void reset();

  std::string m_name = "htif";

  uint64_t m_tohost_addr;

  int m_term_fd;
  bool m_trace_on;
  int m_pad_width = 0;

  std::optional<int> m_exit_code;

  // Current value of the HTIF tohost register.
  command_t m_cur_cmd{};

  // Applications sometimes write the lower 32-bit payload bytes without
  // writing the control bytes; this is seen in the riscv-tests suite.
  // However, processing the payload bytes too early could miss a
  // subsequent write to the control bytes.  As a workaround, if the
  // payload is written a few times with the same value, without an
  // intervening write to the control bytes, we process the whole htif
  // command anyway.
  uint64_t m_payload_writes = 0;
  bool m_cmd_write = false;
};
