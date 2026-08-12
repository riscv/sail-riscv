#pragma once

#include <map>
#include <memory>
#include <string>

class ModelImpl;

// The basic device interface.
class device_t {
public:
  device_t(ModelImpl &model) : m_model(model) {
  }

  virtual const std::string &name() const = 0;

  // Address span measured in bytes.
  virtual uint64_t mmio_span() const = 0;

  // For now, the hart does IO in `uint64_t` chunks.  If `width` is
  // less than 8 bytes, the data is in the lower bytes.
  // `width` is constrained by `max_mem_access`, which is a 4KB page-size.
  virtual bool mmio_read(uint64_t hartid, uint64_t addr, uint64_t width, uint64_t &data) = 0;
  virtual bool mmio_write(uint64_t hartid, uint64_t addr, uint64_t width, uint64_t data) = 0;

  virtual void tick() {
  }

  virtual ~device_t() {
  }

protected:
  ModelImpl &m_model;
};

// A bus wraps the devices under its control.
class bus_t : public device_t {
public:
  bus_t(ModelImpl &model, std::string name) : device_t(model), m_name(name) {
  }

  const std::string &name() const override {
    return m_name;
  }

  uint64_t mmio_span() const override;

  bool add_device(uint64_t addr, std::shared_ptr<device_t> dev);
  bool within(uint64_t addr, uint64_t width);

  bool mmio_read(uint64_t hartid, uint64_t addr, uint64_t width, uint64_t &data) override;
  bool mmio_write(uint64_t hartid, uint64_t addr, uint64_t width, uint64_t data) override;

private:
  std::string m_name;

  using device_map = std::map<uint64_t, std::shared_ptr<device_t>>;

  // Find the device owning this address range.
  device_map::iterator find_device(uint64_t addr, uint64_t width);

  // Smallest address owned by this bus.
  uint64_t base_addr() const;

  // Map from the base MMIO address to the address owning device.
  device_map m_devices;
};
