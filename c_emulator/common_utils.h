#pragma once

#include <cstdint>
#include <string>

enum class Architecture {
  RV32,
  RV64,
};

inline uint64_t clear_low_word(uint64_t i) {
  return (i >> 32) << 32;
}

inline uint64_t high_word(uint64_t i) {
  return i >> 32;
}

inline uint64_t low_word(uint64_t i) {
  return (i << 32) >> 32;
}

inline bool page_aligned(uint64_t addr) {
  return (addr & ((1 << 12) - 1)) == 0;
}
