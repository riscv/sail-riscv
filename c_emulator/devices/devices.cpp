#include "devices.h"
#include "common_utils.h"
#include "riscv_model_impl.h"

#include <algorithm>
#include <iostream>

namespace {

bool overflows(Architecture arch, uint64_t addr, uint64_t width) {
  bool overflow = false;
  switch (arch) {
  case Architecture::RV64:
    overflow = addr + width - 1 < addr;
    break;
  case Architecture::RV32:
    overflow = addr + width > 0xFFFF'FFFFU;
    break;
  };
  return overflow;
}

} // namespace

bool bus_t::add_device(uint64_t addr, std::shared_ptr<device_t> dev) {
  const auto span = dev->mmio_span();
  const auto name = dev->name();

  // Reject empty devices that could alias in the address space.
  if (span == 0) {
    std::cerr << "Cannot add 0-sized device '" << name << "'." << std::endl;
    return false;
  }

  // Reject devices that don't fit in the address space.
  if (overflows(m_model.arch(), addr, span)) {
    std::cerr << "Device '" << name << "' @[0x" << std::hex << addr << ", 0x" << addr + span
              << ") does not fit in address space." << std::endl;
    return false;
  }

  // Reject devices that overlap.
  const auto it = std::find_if(m_devices.cbegin(), m_devices.cend(), [&addr, &span](const auto &ent) {
    return ent.first < addr + span && addr < ent.first + ent.second->mmio_span();
  });
  if (it != m_devices.cend()) {
    std::cerr << "Device '" << name << "' @[0x" << std::hex << addr << ", 0x" << addr + span
              << ") overlaps with device '" << it->second->name() << "' @[0x" << it->first << ", 0x"
              << it->second->mmio_span() << ")." << std::endl;
    return false;
  }

  m_devices[addr] = dev;
  return true;
}

bus_t::device_map::iterator bus_t::find_device(uint64_t addr, uint64_t width) {
  if (overflows(m_model.arch(), addr, width)) {
    return m_devices.end();
  }

  // The device should own all of the specified range.
  return std::find_if(m_devices.begin(), m_devices.end(), [&addr, &width](const auto &ent) {
    return ent.first <= addr && addr + width <= ent.first + ent.second->mmio_span();
  });
}

uint64_t bus_t::base_addr() const {
  uint64_t base = 0;
  for (const auto &ent : m_devices) {
    base = std::min(base, ent.first);
  }
  return base;
}

uint64_t bus_t::mmio_span() const {
  uint64_t end_addr = 0;
  for (const auto &ent : m_devices) {
    end_addr = std::max(end_addr, ent.first + ent.second->mmio_span());
  }
  return end_addr - base_addr();
}

bool bus_t::within(uint64_t addr, uint64_t width) {
  return find_device(addr, width) != m_devices.end();
}

bool bus_t::mmio_read(uint64_t hartid, uint64_t addr, uint64_t width, uint64_t &data) {
  auto it = find_device(addr, width);
  if (it != m_devices.end()) {
    return it->second->mmio_read(hartid, addr, width, data);
  }
  return false;
}

bool bus_t::mmio_write(uint64_t hartid, uint64_t addr, uint64_t width, uint64_t data) {
  auto it = find_device(addr, width);
  if (it != m_devices.end()) {
    return it->second->mmio_write(hartid, addr, width, data);
  }
  return false;
}
