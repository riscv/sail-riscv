#include "htif.h"
#include "common_utils.h"
#include "riscv_model_impl.h"

#include <iomanip>
#include <iostream>
#include <sstream>
#include <unistd.h>

HTIF::HTIF(ModelImpl &model, uint64_t tohost_addr, int term_fd, bool trace_on) :
    device_t(model),
    m_tohost_addr(tohost_addr),
    m_term_fd(term_fd),
    m_trace_on(trace_on) {

  switch (m_model.arch()) {
  case Architecture::RV32:
    m_pad_width = 8;
    break;
  case Architecture::RV64:
    m_pad_width = 16;
    break;
  }
}

bool HTIF::mmio_read(uint64_t, uint64_t addr, uint64_t width, uint64_t &data) {
  auto trace_log = [this, addr, width](bool high, uint64_t val) {
    if (m_trace_on) {
      std::ostringstream msg;
      msg << "htif" << (high ? "-hi" : "") << "<" << width << ">[" << std::hex << std::setw(m_pad_width) << addr
          << "] -> " << std::setw(16) << val;
      m_model.print_log(msg.str().c_str());
    }
  };

  // Only aligned 4-byte and 8-byte accesses are supported.
  if (width == 8 && addr == m_tohost_addr) {
    data = m_cur_cmd.raw();
    trace_log(false, data);
    return true;
  };
  if (width == 4 && addr == m_tohost_addr) {
    data = m_cur_cmd.low();
    trace_log(false, data);
    return true;
  };
  if (width == 4 && addr == m_tohost_addr + 4) {
    data = m_cur_cmd.high();
    trace_log(true, data);
    return true;
  };

  return false;
}

bool HTIF::mmio_write(uint64_t, uint64_t addr, uint64_t width, uint64_t data) {
  auto trace_log = [this, addr, width](bool high, uint64_t val) {
    if (m_trace_on) {
      std::ostringstream msg;
      msg << "htif" << (high ? "-hi" : "") << "<" << width << ">[" << std::hex << std::setw(m_pad_width) << addr
          << "] <- " << val;
      m_model.print_log(msg.str().c_str());
    }
  };

  // Store the written value so that we can ack it later.
  // Only aligned 4-byte and 8-byte accesses are supported.
  if (width == 8 && addr == m_tohost_addr) {
    m_cmd_write = true;
    m_payload_writes++;
    m_cur_cmd = command_t(data);
    trace_log(false, data);
  } else if (width == 4 && addr == m_tohost_addr) {
    auto low = low_word(data);
    if (low == m_cur_cmd.low()) {
      m_payload_writes++;
    } else {
      m_payload_writes = 1;
      auto cmd = clear_low_word(m_cur_cmd.raw()) | low;
      m_cur_cmd = command_t(cmd);
    };
    trace_log(false, low);
  } else if (width == 4 && addr == m_tohost_addr + 4) {
    auto low = low_word(data);
    if (low == m_cur_cmd.high()) {
      m_payload_writes++;
    } else {
      m_payload_writes = 1;
      auto cmd = (low << 32) | m_cur_cmd.low();
      m_cur_cmd = command_t(cmd);
    };
    m_cmd_write = true;
    trace_log(true, low);
  } else {
    return false;
  }

  exec_current_command();
  return true;
}

void HTIF::exec_current_command() {
  // Execute if there were repeated writes of the same payload without
  // a cmd (e.g. in riscv-tests), or we have a complete htif command.
  if ((m_cmd_write && (m_payload_writes > 0)) || (m_payload_writes > 2)) {
    switch (m_cur_cmd.device()) {
    case 0x0:
      // syscall-proxy
      if (m_trace_on) {
        std::ostringstream msg;
        msg << "htif-syscall-proxy: " << std::hex << std::setw(16) << m_cur_cmd.payload();
        m_model.print_log(msg.str().c_str());
      }
      if ((m_cur_cmd.payload() & 0x1U) == 0x1U) {
        m_exit_code = m_cur_cmd.payload() >> 1;
      }
      break;

    case 0x1: // terminal
      if (m_trace_on) {
        std::ostringstream msg;
        msg << "htif-term cmd: " << std::hex << std::setw(16) << m_cur_cmd.payload();
        m_model.print_log(msg.str().c_str());
      }
      switch (m_cur_cmd.cmd()) {
      case 0x0: // TODO: terminal input handling
        break;
      case 0x1:
        if (m_term_fd >= 0) {
          char c = static_cast<char>(m_cur_cmd.payload() & 0xFFU);
          if (write(m_term_fd, &c, sizeof(c)) < 0) {
            std::cerr << "Unable to write to terminal!" << std::endl;
          }
        }
        break;
      default: {
        std::ostringstream msg;
        msg << "Unknown term cmd: " << std::hex << static_cast<unsigned int>(m_cur_cmd.cmd());
        m_model.print_log(msg.str().c_str());
      } break;
      }
      // reset to ack
      reset();
      break;

    default: {
      std::ostringstream msg;
      msg << "htif-???? cmd: " << std::hex << std::setw(16) << m_cur_cmd.raw();
      m_model.print_log(msg.str().c_str());
    } break;
    }
  }
}

void HTIF::reset() {
  m_cmd_write = false;
  m_payload_writes = 0;
  m_cur_cmd.reset();
}
