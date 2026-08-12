#include "clint.h"
#include "common_utils.h"
#include "riscv_model_impl.h"

#include <iomanip>
#include <sstream>

CLINT::CLINT(ModelImpl &model, uint64_t base_addr, bool trace_on) :
    device_t(model),
    m_base_addr(base_addr),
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

bool CLINT::mmio_read(uint64_t hartid, uint64_t addr, uint64_t width, uint64_t &data) {
  uint64_t hart_msip_addr = MSIP_BASE + (hartid << 2);
  uint64_t hart_mtimecmp_addr = MTIMECMP_BASE + (hartid << 3);
  uint64_t hart_mtimecmp_hi_addr = MTIMECMP_BASE_HI + (hartid << 3);

  uint64_t offs = addr - m_base_addr;

  auto trace_log = [this, offs, width](bool high, uint64_t val) {
    if (m_trace_on) {
      std::ostringstream msg;
      msg << "clint" << (high ? "-hi" : "") << "<" << width << ">[" << std::hex << std::setw(m_pad_width) << offs
          << "] -> " << val;
      m_model.print_log(msg.str().c_str());
    }
  };

  // FIXME: For now, only allow exact aligned access.
  if (offs == hart_msip_addr && (width == 8 || width == 4)) {
    data = m_msip;
    trace_log(false, data);
    return true;
  }

  if (offs == hart_mtimecmp_addr && width == 4) {
    data = low_word(m_mtimecmp);
    trace_log(false, data);
    return true;
  }
  if (offs == hart_mtimecmp_addr && width == 8) {
    data = m_mtimecmp;
    trace_log(false, data);
    return true;
  }
  if (offs == hart_mtimecmp_hi_addr && width == 4) {
    data = high_word(m_mtimecmp);
    trace_log(true, data);
    return true;
  }

  if (offs == MTIME_BASE && width == 4) {
    data = low_word(m_mtime);
    trace_log(false, data);
    return true;
  }
  if (offs == MTIME_BASE && width == 8) {
    data = m_mtime;
    trace_log(false, data);
    return true;
  }
  if (offs == MTIME_BASE_HI && width == 4) {
    data = high_word(m_mtime);
    trace_log(true, data);
    return true;
  }

  return false;
}

void CLINT::tick() {
  m_mtime++;
}

bool CLINT::mmio_write(uint64_t hartid, uint64_t addr, uint64_t width, uint64_t data) {
  uint64_t hart_msip_addr = MSIP_BASE + (hartid << 2);
  uint64_t hart_mtimecmp_addr = MTIMECMP_BASE + (hartid << 3);
  uint64_t hart_mtimecmp_hi_addr = MTIMECMP_BASE_HI + (hartid << 3);

  uint64_t offs = addr - m_base_addr;

  auto trace_log = [this, offs, width](bool high, uint64_t val, std::string reg) {
    if (m_trace_on) {
      std::ostringstream msg;
      msg << "clint" << (high ? "-hi" : "") << "<" << width << ">[" << std::hex << std::setw(m_pad_width) << offs
          << "] <- " << val << "(" << reg << ")";
      m_model.print_log(msg.str().c_str());
    }
  };

  if (offs == hart_msip_addr && (width == 8 || width == 4)) {
    m_msip = data & 0x1U;
    trace_log(false, data, "msip");
    return true;
  }

  if (offs == hart_mtimecmp_addr && width == 8) {
    m_mtimecmp = data;
    trace_log(false, data, "mtimecmp");
    return true;
  }
  if (offs == hart_mtimecmp_addr && width == 4) {
    m_mtimecmp = clear_low_word(m_mtimecmp) | low_word(data);
    trace_log(false, data, "mtimecmp");
    return true;
  }
  if (offs == hart_mtimecmp_hi_addr && width == 4) {
    m_mtimecmp = low_word(m_mtimecmp) | (low_word(data) << 32);
    trace_log(true, data, "mtimecmp");
    return true;
  }

  if (offs == MTIME_BASE && width == 8) {
    m_mtime = data;
    trace_log(false, data, "mtime");
    return true;
  }
  if (offs == MTIME_BASE && width == 4) {
    m_mtime = clear_low_word(m_mtime) | low_word(data);
    trace_log(false, data, "mtime");
    return true;
  }
  if (offs == MTIME_BASE_HI && width == 4) {
    m_mtime = low_word(m_mtime) | (low_word(data) << 32);
    trace_log(true, data, "mtime");
    return true;
  }

  trace_log(false, data, "<unmapped>");
  return false;
}
