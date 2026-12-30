// =======================================================================================
// This Sail RISC-V architecture model, comprising all files and
// directories except where otherwise noted is subject the BSD
// two-clause license in the LICENSE file.
//
// SPDX-License-Identifier: BSD-2-Clause
// =======================================================================================

// Enum with all extensions possibly supported by the model.
scattered enum extension

// Name of extension.  The current primary consumer of these names is
// the device tree support, which uses lower case.  Since the ISA
// naming strings are case-insensitive anyway, the names are lowercase.
val extensionName : extension <-> string
scattered mapping extensionName

// Function used to determine if an extension is supported in the current configuration.
val hartSupports : extension -> bool
scattered function hartSupports

// Function used to determine if an extension is currently enabled in the model.
// This means an extension is supported, *and* any necessary bits are set in the
// relevant CSRs (misa, mstatus, etc.) to enable its use. It is possible for some
// extensions to be supported in hardware, but temporarily disabled via a CSR, in
// which case this function should return false.
// Note: when adding a new extension, adjust the `currentlyEnabled_measure` below.
val currentlyEnabled : extension -> bool
scattered function currentlyEnabled

// Note, these are sorted according to the canonical ordering vaguely described
// in the `Subset Naming Convention` section of the unprivileged spec.

// Integer Multiplication and Division; not Machine!
enum clause extension = Ext_M
mapping clause extensionName = Ext_M <-> "m"
function clause hartSupports(Ext_M) = config extensions.M.supported
// Atomic Instructions
enum clause extension = Ext_A
mapping clause extensionName = Ext_A <-> "a"
function clause hartSupports(Ext_A) = config extensions.A.supported
// Single-Precision Floating-Point
enum clause extension = Ext_F
mapping clause extensionName = Ext_F <-> "f"
function clause hartSupports(Ext_F) = config extensions.F.supported
// Double-Precision Floating-Point
// TODO: Ideally we'd use `config extensions.D.supported` here but it doesn't
// work due to https://github.com/rems-project/sail/issues/1255
enum clause extension = Ext_D
mapping clause extensionName = Ext_D <-> "d"
function clause hartSupports(Ext_D) = constraint(ext_d_supported) & hartSupports(Ext_F)
// Bit Manipulation
enum clause extension = Ext_B
mapping clause extensionName = Ext_B <-> "b"
function clause hartSupports(Ext_B) = config extensions.B.supported
// Vector Operations
enum clause extension = Ext_V
mapping clause extensionName = Ext_V <-> "v"
function clause hartSupports(Ext_V) = sizeof(vlen_exp) >= 7 & vector_support_level >= Full
// Supervisor
enum clause extension = Ext_S
mapping clause extensionName = Ext_S <-> "s"
function clause hartSupports(Ext_S) = config extensions.S.supported
// User
enum clause extension = Ext_U
mapping clause extensionName = Ext_U <-> "u"
function clause hartSupports(Ext_U) = config extensions.U.supported
// Hypervisor
enum clause extension = Ext_H
mapping clause extensionName = Ext_H <-> "h"
function clause hartSupports(Ext_H) = config extensions.H.supported
// Augmented Hypervisor
enum clause extension = Ext_Sha
mapping clause extensionName = Ext_Sha <-> "sha"
function clause hartSupports(Ext_Sha) = config extensions.Sha.supported
// Any hpmcounter that is not read-only zero has a writable hcounteren bit
enum clause extension = Ext_Shcounterenw
mapping clause extensionName = Ext_Shcounterenw <-> "shcounterenw"
function clause hartSupports(Ext_Shcounterenw) = config extensions.Shcounterenw.supported
function clause currentlyEnabled(Ext_Shcounterenw) = hartSupports(Ext_Shcounterenw) & currentlyEnabled(Ext_H)
// For each SvNN supported in satp, the matching hgatp SvNNx4 mode is
// supported, as is hgatp Bare.
enum clause extension = Ext_Shgatpa
mapping clause extensionName = Ext_Shgatpa <-> "shgatpa"
function clause hartSupports(Ext_Shgatpa) = config extensions.Shgatpa.supported
function clause currentlyEnabled(Ext_Shgatpa) = hartSupports(Ext_Shgatpa) & currentlyEnabled(Ext_H)
// Supports delegating LCOFI interrupts to VS-mode
enum clause extension = Ext_Shlcofideleg
mapping clause extensionName = Ext_Shlcofideleg <-> "shlcofideleg"
function clause hartSupports(Ext_Shlcofideleg) = config extensions.Shlcofideleg.supported
// `htval` must be written with the faulting guest physical address in all circumstances permitted by the ISA
enum clause extension = Ext_Shtvala
mapping clause extensionName = Ext_Shtvala <-> "shtvala"
function clause hartSupports(Ext_Shtvala) = config extensions.Shtvala.supported
function clause currentlyEnabled(Ext_Shtvala) = hartSupports(Ext_Shtvala) & currentlyEnabled(Ext_H)
// Every translation mode supported in satp is also supported in vsatp.
enum clause extension = Ext_Shvsatpa
mapping clause extensionName = Ext_Shvsatpa <-> "shvsatpa"
function clause hartSupports(Ext_Shvsatpa) = config extensions.Shvsatpa.supported
function clause currentlyEnabled(Ext_Shvsatpa) = hartSupports(Ext_Shvsatpa) & currentlyEnabled(Ext_H)
// `vstval` provides all the values `stval` does
enum clause extension = Ext_Shvstvala
mapping clause extensionName = Ext_Shvstvala <-> "shvstvala"
function clause hartSupports(Ext_Shvstvala) = config extensions.Shvstvala.supported
function clause currentlyEnabled(Ext_Shvstvala) = hartSupports(Ext_Shvstvala) & currentlyEnabled(Ext_H)
// vstvec.MODE supports Direct, and in that mode vstvec.BASE must be
// capable of holding any valid four-byte-aligned address.
enum clause extension = Ext_Shvstvecd
mapping clause extensionName = Ext_Shvstvecd <-> "shvstvecd"
function clause hartSupports(Ext_Shvstvecd) = config extensions.Shvstvecd.supported
function clause currentlyEnabled(Ext_Shvstvecd) = hartSupports(Ext_Shvstvecd) & currentlyEnabled(Ext_H)

enum clause extension = Ext_Zibi
mapping clause extensionName = Ext_Zibi <-> "zibi"
function clause hartSupports(Ext_Zibi) = sys_enable_experimental_extensions() & config extensions.Zibi.supported
// Cache block size is 64 bytes
enum clause extension = Ext_Zic64b
mapping clause extensionName = Ext_Zic64b <-> "zic64b"
function clause hartSupports(Ext_Zic64b) = config extensions.Zic64b.supported
function clause currentlyEnabled(Ext_Zic64b) = hartSupports(Ext_Zic64b)
// Cache-Block Management Instructions
enum clause extension = Ext_Zicbom
mapping clause extensionName = Ext_Zicbom <-> "zicbom"
function clause hartSupports(Ext_Zicbom) = config extensions.Zicbom.supported
// Cache-Block Prefetch Instructions
enum clause extension = Ext_Zicbop
mapping clause extensionName = Ext_Zicbop <-> "zicbop"
function clause hartSupports(Ext_Zicbop) = config extensions.Zicbop.supported
// Cache-Block Zero Instructions
enum clause extension = Ext_Zicboz
mapping clause extensionName = Ext_Zicboz <-> "zicboz"
function clause hartSupports(Ext_Zicboz) = config extensions.Zicboz.supported
// Control-flow Integrity: Landing Pad
enum clause extension = Ext_Zicfilp
mapping clause extensionName = Ext_Zicfilp <-> "zicfilp"
function clause hartSupports(Ext_Zicfilp) = config extensions.Zicfilp.supported
// Control-flow Integrity: Shadow Stack
enum clause extension = Ext_Zicfiss
mapping clause extensionName = Ext_Zicfiss <-> "zicfiss"
function clause hartSupports(Ext_Zicfiss) = config extensions.Zicfiss.supported
// Base Counters and Timers
enum clause extension = Ext_Zicntr
mapping clause extensionName = Ext_Zicntr <-> "zicntr"
function clause hartSupports(Ext_Zicntr) = config extensions.Zicntr.supported
// Integer Conditional Operations
enum clause extension = Ext_Zicond
mapping clause extensionName = Ext_Zicond <-> "zicond"
function clause hartSupports(Ext_Zicond) = config extensions.Zicond.supported
// Extension for Control and Status Register (CSR) Instructions
enum clause extension = Ext_Zicsr
mapping clause extensionName = Ext_Zicsr <-> "zicsr"
function clause hartSupports(Ext_Zicsr) = config extensions.Zicsr.supported
// Instruction-Fetch Fence
enum clause extension = Ext_Zifencei
mapping clause extensionName = Ext_Zifencei <-> "zifencei"
function clause hartSupports(Ext_Zifencei) = config extensions.Zifencei.supported
// Non-temporal Locality Hints
enum clause extension = Ext_Zihintntl
mapping clause extensionName = Ext_Zihintntl <-> "zihintntl"
function clause hartSupports(Ext_Zihintntl) = config extensions.Zihintntl.supported
// Pause Hint
enum clause extension = Ext_Zihintpause
mapping clause extensionName = Ext_Zihintpause <-> "zihintpause"
function clause hartSupports(Ext_Zihintpause) = config extensions.Zihintpause.supported
// Hardware Performance Counters
enum clause extension = Ext_Zihpm
mapping clause extensionName = Ext_Zihpm <-> "zihpm"
function clause hartSupports(Ext_Zihpm) = config extensions.Zihpm.supported
// Indexed Integer Loads
enum clause extension = Ext_Zilx
mapping clause extensionName = Ext_Zilx <-> "zilx"
function clause hartSupports(Ext_Zilx) = sys_enable_experimental_extensions() & config extensions.Zilx.supported
// May-Be-Operations
enum clause extension = Ext_Zimop
mapping clause extensionName = Ext_Zimop <-> "zimop"
function clause hartSupports(Ext_Zimop) = config extensions.Zimop.supported

// Multiplication and Division: Multiplication only
enum clause extension = Ext_Zmmul
mapping clause extensionName = Ext_Zmmul <-> "zmmul"
function clause hartSupports(Ext_Zmmul) = config extensions.Zmmul.supported

// Atomic Memory Operations
enum clause extension = Ext_Zaamo
mapping clause extensionName = Ext_Zaamo <-> "zaamo"
function clause hartSupports(Ext_Zaamo) = config extensions.Zaamo.supported
// Byte and Halfword Atomic Memory Operations
enum clause extension = Ext_Zabha
mapping clause extensionName = Ext_Zabha <-> "zabha"
function clause hartSupports(Ext_Zabha) = config extensions.Zabha.supported
// Atomic Compare-and-Swap (CAS) Instructions
enum clause extension = Ext_Zacas
mapping clause extensionName = Ext_Zacas <-> "zacas"
function clause hartSupports(Ext_Zacas) = config extensions.Zacas.supported
// Load-Reserved/Store-Conditional Instructions
enum clause extension = Ext_Zalrsc
mapping clause extensionName = Ext_Zalrsc <-> "zalrsc"
function clause hartSupports(Ext_Zalrsc) = config extensions.Zalrsc.supported
// Extension for 16-byte Misaligned Atomicity
enum clause extension = Ext_Zama16b
mapping clause extensionName = Ext_Zama16b <-> "zama16b"
function clause hartSupports(Ext_Zama16b) = config extensions.Zama16b.supported
function clause currentlyEnabled(Ext_Zama16b) = hartSupports(Ext_Zama16b)
// Wait-On-Reservation-Set
enum clause extension = Ext_Zawrs
mapping clause extensionName = Ext_Zawrs <-> "zawrs"
function clause hartSupports(Ext_Zawrs) = config extensions.Zawrs.supported
// Maximum reservation set sizes
enum clause extension = Ext_Za64rs
mapping clause extensionName = Ext_Za64rs <-> "za64rs"
function clause hartSupports(Ext_Za64rs) = plat_reservation_set_size_exp <= 6 & (config extensions.Zalrsc.supported : bool | config extensions.A.supported : bool)
enum clause extension = Ext_Za128rs
mapping clause extensionName = Ext_Za128rs <-> "za128rs"
function clause hartSupports(Ext_Za128rs) = plat_reservation_set_size_exp <= 7 & (config extensions.Zalrsc.supported : bool | config extensions.A.supported : bool)

// Additional Floating-Point Instructions
enum clause extension = Ext_Zfa
mapping clause extensionName = Ext_Zfa <-> "zfa"
function clause hartSupports(Ext_Zfa) = config extensions.Zfa.supported
// Scalar BF16 Converts
enum clause extension = Ext_Zfbfmin
mapping clause extensionName = Ext_Zfbfmin <-> "zfbfmin"
function clause hartSupports(Ext_Zfbfmin) = config extensions.Zfbfmin.supported
// Half-Precision Floating-Point
enum clause extension = Ext_Zfh
mapping clause extensionName = Ext_Zfh <-> "zfh"
function clause hartSupports(Ext_Zfh) = config extensions.Zfh.supported
// Minimal Half-Precision Floating-Point
enum clause extension = Ext_Zfhmin
mapping clause extensionName = Ext_Zfhmin <-> "zfhmin"
function clause hartSupports(Ext_Zfhmin) = config extensions.Zfhmin.supported
// Floating-Point in Integer Registers (single precision)
enum clause extension = Ext_Zfinx
mapping clause extensionName = Ext_Zfinx <-> "zfinx"
function clause hartSupports(Ext_Zfinx) = config extensions.Zfinx.supported

// Floating-Point in Integer Registers (double precision)
enum clause extension = Ext_Zdinx
mapping clause extensionName = Ext_Zdinx <-> "zdinx"
function clause hartSupports(Ext_Zdinx) = config extensions.Zdinx.supported

// Code Size Reduction: compressed instructions excluding floating point loads and stores
enum clause extension = Ext_Zca
mapping clause extensionName = Ext_Zca <-> "zca"
function clause hartSupports(Ext_Zca) = config extensions.Zca.supported
// Code Size Reduction: additional 16-bit aliases
enum clause extension = Ext_Zcb
mapping clause extensionName = Ext_Zcb <-> "zcb"
function clause hartSupports(Ext_Zcb) = config extensions.Zcb.supported
// Code Size Reduction: compressed double precision floating point loads and stores
enum clause extension = Ext_Zcd
mapping clause extensionName = Ext_Zcd <-> "zcd"
function clause hartSupports(Ext_Zcd) = config extensions.Zcd.supported
// Code Size Reduction: compressed single precision floating point loads and stores
enum clause extension = Ext_Zcf
mapping clause extensionName = Ext_Zcf <-> "zcf"
function clause hartSupports(Ext_Zcf) = config extensions.Zcf.supported : bool & (xlen == 32)
// Compressed May-Be-Operations
enum clause extension = Ext_Zcmop
mapping clause extensionName = Ext_Zcmop <-> "zcmop"
function clause hartSupports(Ext_Zcmop) = config extensions.Zcmop.supported
// Compressed Instructions
// C is supported if all of the following are true:
//   - Zca is supported
//   - Zcf is supported if F is supported (on rv32)
//   - Zcd is supported if D is supported
enum clause extension = Ext_C
mapping clause extensionName = Ext_C <-> "c"
function clause hartSupports(Ext_C) = hartSupports(Ext_Zca) & (hartSupports(Ext_Zcf) | not(hartSupports(Ext_F)) | xlen != 32) & (hartSupports(Ext_Zcd) | not(hartSupports(Ext_D)))

// Bit Manipulation: Address generation
enum clause extension = Ext_Zba
mapping clause extensionName = Ext_Zba <-> "zba"
function clause hartSupports(Ext_Zba) = config extensions.Zba.supported
// Bit Manipulation: Basic bit-manipulation
enum clause extension = Ext_Zbb
mapping clause extensionName = Ext_Zbb <-> "zbb"
function clause hartSupports(Ext_Zbb) = config extensions.Zbb.supported
// Bit Manipulation: Carry-less multiplication
enum clause extension = Ext_Zbc
mapping clause extensionName = Ext_Zbc <-> "zbc"
function clause hartSupports(Ext_Zbc) = config extensions.Zbc.supported
// Bit Manipulation: Bit-manipulation for Cryptography
enum clause extension = Ext_Zbkb
mapping clause extensionName = Ext_Zbkb <-> "zbkb"
function clause hartSupports(Ext_Zbkb) = config extensions.Zbkb.supported
// Bit Manipulation: Carry-less multiplication for Cryptography
enum clause extension = Ext_Zbkc
mapping clause extensionName = Ext_Zbkc <-> "zbkc"
function clause hartSupports(Ext_Zbkc) = config extensions.Zbkc.supported
// Bit Manipulation: Crossbar permutations
enum clause extension = Ext_Zbkx
mapping clause extensionName = Ext_Zbkx <-> "zbkx"
function clause hartSupports(Ext_Zbkx) = config extensions.Zbkx.supported
// Bit Manipulation: Single-bit instructions
enum clause extension = Ext_Zbs
mapping clause extensionName = Ext_Zbs <-> "zbs"
function clause hartSupports(Ext_Zbs) = config extensions.Zbs.supported

// Main memory supports all atomics in Zaamo
enum clause extension = Ext_Ziccamoa
mapping clause extensionName= Ext_Ziccamoa <-> "ziccamoa"
function clause hartSupports(Ext_Ziccamoa) = config extensions.Ziccamoa.supported
// Main memory supports atomics in Zacas
enum clause extension = Ext_Ziccamoc
mapping clause extensionName= Ext_Ziccamoc <-> "ziccamoc"
function clause hartSupports(Ext_Ziccamoc) = config extensions.Ziccamoc.supported
// Instruction-Fetch Atomicity
enum clause extension = Ext_Ziccif
mapping clause extensionName = Ext_Ziccif <-> "ziccif"
function clause hartSupports(Ext_Ziccif) = config extensions.Ziccif.supported
function clause currentlyEnabled(Ext_Ziccif) = hartSupports(Ext_Ziccif)
// Main memory misaligned accesses
enum clause extension = Ext_Zicclsm
mapping clause extensionName = Ext_Zicclsm <-> "zicclsm"
function clause hartSupports(Ext_Zicclsm) = config extensions.Zicclsm.supported
function clause currentlyEnabled(Ext_Zicclsm) = hartSupports(Ext_Zicclsm)
// Main memory supports forward progress on LR/SC sequences
enum clause extension = Ext_Ziccrse
mapping clause extensionName= Ext_Ziccrse <-> "ziccrse"
function clause hartSupports(Ext_Ziccrse) = config extensions.Ziccrse.supported

// Scalar & Entropy Source Instructions: NIST Suite: AES Decryption
enum clause extension = Ext_Zknd
mapping clause extensionName = Ext_Zknd <-> "zknd"
function clause hartSupports(Ext_Zknd) = config extensions.Zknd.supported
// Scalar & Entropy Source Instructions: NIST Suite: AES Encryption
enum clause extension = Ext_Zkne
mapping clause extensionName = Ext_Zkne <-> "zkne"
function clause hartSupports(Ext_Zkne) = config extensions.Zkne.supported
// Scalar & Entropy Source Instructions: NIST Suite: Hash Function Instructions
enum clause extension = Ext_Zknh
mapping clause extensionName = Ext_Zknh <-> "zknh"
function clause hartSupports(Ext_Zknh) = config extensions.Zknh.supported
// Scalar & Entropy Source Instructions: Entropy Source Extension
enum clause extension = Ext_Zkr
mapping clause extensionName = Ext_Zkr <-> "zkr"
function clause hartSupports(Ext_Zkr) = config extensions.Zkr.supported
// Scalar & Entropy Source Instructions: ShangMi Suite: SM4 Block Cipher Instructions
enum clause extension = Ext_Zksed
mapping clause extensionName = Ext_Zksed <-> "zksed"
function clause hartSupports(Ext_Zksed) = config extensions.Zksed.supported
// Scalar & Entropy Source Instructions: ShangMi Suite: SM3 Hash Cipher Instructions
enum clause extension = Ext_Zksh
mapping clause extensionName = Ext_Zksh <-> "zksh"
function clause hartSupports(Ext_Zksh) = config extensions.Zksh.supported
// Data Independent Execution Latency
enum clause extension = Ext_Zkt
mapping clause extensionName = Ext_Zkt <-> "zkt"
function clause hartSupports(Ext_Zkt) = config extensions.Zkt.supported
function clause currentlyEnabled(Ext_Zkt) = hartSupports(Ext_Zkt)

// Floating-Point in Integer Registers (half precision)
enum clause extension = Ext_Zhinx
mapping clause extensionName = Ext_Zhinx <-> "zhinx"
function clause hartSupports(Ext_Zhinx) = config extensions.Zhinx.supported
// Floating-Point in Integer Registers (minimal half precision)
enum clause extension = Ext_Zhinxmin
mapping clause extensionName = Ext_Zhinxmin <-> "zhinxmin"
function clause hartSupports(Ext_Zhinxmin) = config extensions.Zhinxmin.supported

// Standard Vector Extensions
// Minimum Vector Length Standard Extensions
enum clause extension = Ext_Zvl32b
mapping clause extensionName = Ext_Zvl32b <-> "zvl32b"
function clause hartSupports(Ext_Zvl32b) = sizeof(vlen_exp) >= 5 & vector_support_level >= Integer
enum clause extension = Ext_Zvl64b
mapping clause extensionName = Ext_Zvl64b <-> "zvl64b"
function clause hartSupports(Ext_Zvl64b) = sizeof(vlen_exp) >= 6 & vector_support_level >= Integer
enum clause extension = Ext_Zvl128b
mapping clause extensionName = Ext_Zvl128b <-> "zvl128b"
function clause hartSupports(Ext_Zvl128b) = sizeof(vlen_exp) >= 7 & vector_support_level >= Integer
enum clause extension = Ext_Zvl256b
mapping clause extensionName = Ext_Zvl256b <-> "zvl256b"
function clause hartSupports(Ext_Zvl256b) = sizeof(vlen_exp) >= 8 & vector_support_level >= Integer
enum clause extension = Ext_Zvl512b
mapping clause extensionName = Ext_Zvl512b <-> "zvl512b"
function clause hartSupports(Ext_Zvl512b) = sizeof(vlen_exp) >= 9 & vector_support_level >= Integer
enum clause extension = Ext_Zvl1024b
mapping clause extensionName = Ext_Zvl1024b <-> "zvl1024b"
function clause hartSupports(Ext_Zvl1024b) = sizeof(vlen_exp) >= 10 & vector_support_level >= Integer
enum clause extension = Ext_Zvl2048b
mapping clause extensionName = Ext_Zvl2048b <-> "zvl2048b"
function clause hartSupports(Ext_Zvl2048b) = sizeof(vlen_exp) >= 11 & vector_support_level >= Integer
enum clause extension = Ext_Zvl4096b
mapping clause extensionName = Ext_Zvl4096b <-> "zvl4096b"
function clause hartSupports(Ext_Zvl4096b) = sizeof(vlen_exp) >= 12 & vector_support_level >= Integer
enum clause extension = Ext_Zvl8192b
mapping clause extensionName = Ext_Zvl8192b <-> "zvl8192b"
function clause hartSupports(Ext_Zvl8192b) = sizeof(vlen_exp) >= 13 & vector_support_level >= Integer
enum clause extension = Ext_Zvl16384b
mapping clause extensionName = Ext_Zvl16384b <-> "zvl16384b"
function clause hartSupports(Ext_Zvl16384b) = sizeof(vlen_exp) >= 14 & vector_support_level >= Integer
enum clause extension = Ext_Zvl32768b
mapping clause extensionName = Ext_Zvl32768b <-> "zvl32768b"
function clause hartSupports(Ext_Zvl32768b) = sizeof(vlen_exp) >= 15 & vector_support_level >= Integer
enum clause extension = Ext_Zvl65536b
mapping clause extensionName = Ext_Zvl65536b <-> "zvl65536b"
function clause hartSupports(Ext_Zvl65536b) = sizeof(vlen_exp) >= 16 & vector_support_level >= Integer
// Vector Extensions for Embedded Processors
enum clause extension = Ext_Zve32f
mapping clause extensionName = Ext_Zve32f <-> "zve32f"
function clause hartSupports(Ext_Zve32f) = sizeof(elen_exp) >= 5 & vector_support_level >= Float_single
enum clause extension = Ext_Zve32x
mapping clause extensionName = Ext_Zve32x <-> "zve32x"
function clause hartSupports(Ext_Zve32x) = sizeof(elen_exp) >= 5 & vector_support_level >= Integer
enum clause extension = Ext_Zve64d
mapping clause extensionName = Ext_Zve64d <-> "zve64d"
function clause hartSupports(Ext_Zve64d) = sizeof(elen_exp) >= 6 & vector_support_level >= Float_double
enum clause extension = Ext_Zve64f
mapping clause extensionName = Ext_Zve64f <-> "zve64f"
function clause hartSupports(Ext_Zve64f) = sizeof(elen_exp) >= 6 & vector_support_level >= Float_single
enum clause extension = Ext_Zve64x
mapping clause extensionName = Ext_Zve64x <-> "zve64x"
function clause hartSupports(Ext_Zve64x) = sizeof(elen_exp) >= 6 & vector_support_level >= Integer
// Vector Integer Absolute Difference
enum clause extension = Ext_Zvabd
mapping clause extensionName = Ext_Zvabd <-> "zvabd"
function clause hartSupports(Ext_Zvabd) = sys_enable_experimental_extensions() & config extensions.Zvabd.supported
// Vector BF16 Converts
enum clause extension = Ext_Zvfbfmin
mapping clause extensionName = Ext_Zvfbfmin <-> "zvfbfmin"
function clause hartSupports(Ext_Zvfbfmin) = config extensions.Zvfbfmin.supported
// Vector BF16 widening mul-add
enum clause extension = Ext_Zvfbfwma
mapping clause extensionName = Ext_Zvfbfwma <-> "zvfbfwma"
function clause hartSupports(Ext_Zvfbfwma) = config extensions.Zvfbfwma.supported
// Vector Extension for Half-Precision Floating-Point
enum clause extension = Ext_Zvfh
mapping clause extensionName = Ext_Zvfh <-> "zvfh"
function clause hartSupports(Ext_Zvfh) = config extensions.Zvfh.supported
// Vector Extension for Minimal Half-Precision Floating-Point
enum clause extension = Ext_Zvfhmin
mapping clause extensionName = Ext_Zvfhmin <-> "zvfhmin"
function clause hartSupports(Ext_Zvfhmin) = config extensions.Zvfhmin.supported

// Vector Basic Bit-manipulation
enum clause extension = Ext_Zvbb
mapping clause extensionName = Ext_Zvbb <-> "zvbb"
function clause hartSupports(Ext_Zvbb) = config extensions.Zvbb.supported
// Vector Carryless Multiplication
enum clause extension = Ext_Zvbc
mapping clause extensionName = Ext_Zvbc <-> "zvbc"
function clause hartSupports(Ext_Zvbc) = config extensions.Zvbc.supported
// Vector Cryptography Bit-manipulation
enum clause extension = Ext_Zvkb
mapping clause extensionName = Ext_Zvkb <-> "zvkb"
function clause hartSupports(Ext_Zvkb) = config extensions.Zvkb.supported
// Vector GCM/GMAC
enum clause extension = Ext_Zvkg
mapping clause extensionName = Ext_Zvkg <-> "zvkg"
function clause hartSupports(Ext_Zvkg) = config extensions.Zvkg.supported
// NIST Suite: Vector AES Block Cipher
enum clause extension = Ext_Zvkned
mapping clause extensionName = Ext_Zvkned <-> "zvkned"
function clause hartSupports(Ext_Zvkned) = config extensions.Zvkned.supported
// NIST Suite: Vector SHA-2 Secure Hash (SHA-256 only)
enum clause extension = Ext_Zvknha
mapping clause extensionName = Ext_Zvknha <-> "zvknha"
function clause hartSupports(Ext_Zvknha) = config extensions.Zvknha.supported
// NIST Suite: Vector SHA-2 Secure Hash (SHA-256 and SHA-512)
enum clause extension = Ext_Zvknhb
mapping clause extensionName = Ext_Zvknhb <-> "zvknhb"
function clause hartSupports(Ext_Zvknhb) = config extensions.Zvknhb.supported
// ShangMi Suite: SM4 Block Cipher
enum clause extension = Ext_Zvksed
mapping clause extensionName = Ext_Zvksed <-> "zvksed"
function clause hartSupports(Ext_Zvksed) = config extensions.Zvksed.supported
// ShangMi Suite: SM3 Secure Hash
enum clause extension = Ext_Zvksh
mapping clause extensionName = Ext_Zvksh <-> "zvksh"
function clause hartSupports(Ext_Zvksh) = config extensions.Zvksh.supported
// Vector Data Independent Execution Latency
enum clause extension = Ext_Zvkt
mapping clause extensionName = Ext_Zvkt <-> "zvkt"
function clause hartSupports(Ext_Zvkt) = config extensions.Zvkt.supported
function clause currentlyEnabled(Ext_Zvkt) = hartSupports(Ext_Zvkt)
// The following extensions are superset/shorthand extensions. They cannot be
// directly configured in the config file and are automatically supported when
// all their required subset extensions are supported.
enum clause extension = Ext_Zvkn
mapping clause extensionName = Ext_Zvkn <-> "zvkn"
function clause hartSupports(Ext_Zvkn) =
  hartSupports(Ext_Zvkned) &
  hartSupports(Ext_Zvknhb) &
  hartSupports(Ext_Zvkb)   &
  hartSupports(Ext_Zvkt)
function clause currentlyEnabled(Ext_Zvkn) = hartSupports(Ext_Zvkn)
// NIST Algorithm Suite with carryless multiply
enum clause extension = Ext_Zvknc
mapping clause extensionName = Ext_Zvknc <-> "zvknc"
function clause hartSupports(Ext_Zvknc) = hartSupports(Ext_Zvkn) & hartSupports(Ext_Zvbc)
function clause currentlyEnabled(Ext_Zvknc) = hartSupports(Ext_Zvknc)
// NIST Algorithm Suite with GCM
enum clause extension = Ext_Zvkng
mapping clause extensionName = Ext_Zvkng <-> "zvkng"
function clause hartSupports(Ext_Zvkng) = hartSupports(Ext_Zvkn) & hartSupports(Ext_Zvkg)
function clause currentlyEnabled(Ext_Zvkng) = hartSupports(Ext_Zvkng)
// ShangMi Algorithm Suite
enum clause extension = Ext_Zvks
mapping clause extensionName = Ext_Zvks <-> "zvks"
function clause hartSupports(Ext_Zvks) =
  hartSupports(Ext_Zvksed) &
  hartSupports(Ext_Zvksh)  &
  hartSupports(Ext_Zvkb)   &
  hartSupports(Ext_Zvkt)
function clause currentlyEnabled(Ext_Zvks) = hartSupports(Ext_Zvks)
// ShangMi Algorithm Suite with carryless multiplication
enum clause extension = Ext_Zvksc
mapping clause extensionName = Ext_Zvksc <-> "zvksc"
function clause hartSupports(Ext_Zvksc) = hartSupports(Ext_Zvks) & hartSupports(Ext_Zvbc)
function clause currentlyEnabled(Ext_Zvksc) = hartSupports(Ext_Zvksc)
// ShangMi Algorithm Suite with GCM
enum clause extension = Ext_Zvksg
mapping clause extensionName = Ext_Zvksg <-> "zvksg"
function clause hartSupports(Ext_Zvksg) = hartSupports(Ext_Zvks) & hartSupports(Ext_Zvkg)
function clause currentlyEnabled(Ext_Zvksg) = hartSupports(Ext_Zvksg)

// Privileged architecture version 1.12.
enum clause extension = Ext_Ss1p12
mapping clause extensionName = Ext_Ss1p12 <-> "ss1p12"
function clause hartSupports(Ext_Ss1p12) = hartSupports(Ext_S) & priv_isa_version == Privileged_ISA_1_12
function clause currentlyEnabled(Ext_Ss1p12) = hartSupports(Ext_Ss1p12)
// Supervisor architecture version 1.13.
enum clause extension = Ext_Ss1p13
mapping clause extensionName = Ext_Ss1p13 <-> "ss1p13"
function clause hartSupports(Ext_Ss1p13) = hartSupports(Ext_S) & priv_isa_version == Privileged_ISA_1_13
function clause currentlyEnabled(Ext_Ss1p13) = hartSupports(Ext_Ss1p13)
// Main memory supports page table reads
enum clause extension = Ext_Ssccptr
mapping clause extensionName = Ext_Ssccptr <-> "ssccptr"
function clause hartSupports(Ext_Ssccptr) = config extensions.Ssccptr.supported
// Supervisor Counter Configuration
enum clause extension = Ext_Ssccfg
mapping clause extensionName = Ext_Ssccfg <-> "ssccfg"
function clause hartSupports(Ext_Ssccfg) = config extensions.Ssccfg.supported
// Count Overflow and Mode-Based Filtering
enum clause extension = Ext_Sscofpmf
mapping clause extensionName = Ext_Sscofpmf <-> "sscofpmf"
function clause hartSupports(Ext_Sscofpmf) = config extensions.Sscofpmf.supported
// Support writeable enables for any supported counter
enum clause extension = Ext_Sscounterenw
mapping clause extensionName = Ext_Sscounterenw <-> "sscounterenw"
function clause hartSupports(Ext_Sscounterenw) = config extensions.Sscounterenw.supported
// Supervisor-mode view of the Indirect CSR Access
enum clause extension = Ext_Sscsrind
mapping clause extensionName = Ext_Sscsrind <-> "sscsrind"
function clause hartSupports(Ext_Sscsrind) = config extensions.Sscsrind.supported
// Double Trap (Supervisor)
enum clause extension = Ext_Ssdbltrp
mapping clause extensionName = Ext_Ssdbltrp <-> "ssdbltrp"
function clause hartSupports(Ext_Ssdbltrp) = config extensions.Ssdbltrp.supported
// Supervisor-Level pointer masking for next lower privilege mode
enum clause extension = Ext_Ssnpm
mapping clause extensionName = Ext_Ssnpm <-> "ssnpm"
function clause hartSupports(Ext_Ssnpm) = config extensions.Ssnpm.supported : bool & (xlen == 64)
function clause currentlyEnabled(Ext_Ssnpm) = hartSupports(Ext_Ssnpm) & currentlyEnabled(Ext_S)
// Supervisor-mode view of the state-enable extension
enum clause extension = Ext_Ssstateen
mapping clause extensionName = Ext_Ssstateen <-> "ssstateen"
function clause hartSupports(Ext_Ssstateen) = config extensions.Stateen.Ssstateen.supported
// Extension conformance
enum clause extension = Ext_Ssstrict
mapping clause extensionName = Ext_Ssstrict <-> "ssstrict"
function clause hartSupports(Ext_Ssstrict) = config extensions.Ssstrict.supported
function clause currentlyEnabled(Ext_Ssstrict) = hartSupports(Ext_Ssstrict) & currentlyEnabled(Ext_S)

// Triggers
enum clause extension = Ext_Sdtrig
mapping clause extensionName = Ext_Sdtrig <-> "sdtrig"
function clause hartSupports(Ext_Sdtrig) = config extensions.Sdtrig.supported

// Sha is declared above with the other hypervisor extensions. This clause has to
// live here because it needs every dependency to be declared first.
function clause currentlyEnabled(Ext_Sha) = hartSupports(Ext_Sha)
  & currentlyEnabled(Ext_H)
  & currentlyEnabled(Ext_Ssstateen)
  & currentlyEnabled(Ext_Shcounterenw)
  & currentlyEnabled(Ext_Shgatpa)
  & currentlyEnabled(Ext_Shtvala)
  & currentlyEnabled(Ext_Shvsatpa)
  & currentlyEnabled(Ext_Shvstvala)
  & currentlyEnabled(Ext_Shvstvecd)

// Shlcofideleg is declared above with the other hypervisor extensions. This
// clause has to live here because it needs Sscofpmf to be declared first.
function clause currentlyEnabled(Ext_Shlcofideleg) = hartSupports(Ext_Shlcofideleg)
  & currentlyEnabled(Ext_H)
  & currentlyEnabled(Ext_Sscofpmf)

// Supervisor-mode Timer Interrupts
enum clause extension = Ext_Sstc
mapping clause extensionName = Ext_Sstc <-> "sstc"
function clause hartSupports(Ext_Sstc) = config extensions.Sstc.supported
// `stval` provides all needed values
enum clause extension = Ext_Sstvala
mapping clause extensionName = Ext_Sstvala <-> "sstvala"
function clause hartSupports(Ext_Sstvala) = config extensions.Sstvala.supported
function clause currentlyEnabled(Ext_Sstvala) = hartSupports(Ext_Sstvala) & currentlyEnabled(Ext_S)
// stvec.MODE supports Direct, and in that mode stvec.BASE must be
// capable of holding any valid four-byte-aligned address.
enum clause extension = Ext_Sstvecd
mapping clause extensionName = Ext_Sstvecd <-> "sstvecd"
function clause hartSupports(Ext_Sstvecd) = config extensions.Sstvecd.supported
function clause currentlyEnabled(Ext_Sstvecd) = hartSupports(Ext_Sstvecd) & currentlyEnabled(Ext_S)
// sstatus.UXL must be capable of holding the value 2 (i.e., UXLEN=64 must be supported)
enum clause extension = Ext_Ssu64xl
mapping clause extensionName = Ext_Ssu64xl <-> "ssu64xl"
function clause hartSupports(Ext_Ssu64xl) = hartSupports(Ext_S) & (xlen == 64)

// Supervisor-Level Address Translation Modes
enum clause extension = Ext_Svbare
mapping clause extensionName = Ext_Svbare <-> "svbare"
function clause hartSupports(Ext_Svbare) = config extensions.Svbare.supported
enum clause extension = Ext_Sv32
mapping clause extensionName = Ext_Sv32 <-> "sv32"
function clause hartSupports(Ext_Sv32) = config extensions.Sv32.supported : bool & (xlen == 32)
enum clause extension = Ext_Sv39
mapping clause extensionName = Ext_Sv39 <-> "sv39"
function clause hartSupports(Ext_Sv39) = config extensions.Sv39.supported : bool & (xlen == 64)
enum clause extension = Ext_Sv48
mapping clause extensionName = Ext_Sv48 <-> "sv48"
function clause hartSupports(Ext_Sv48) = config extensions.Sv48.supported : bool & (xlen == 64)
enum clause extension = Ext_Sv57
mapping clause extensionName = Ext_Sv57 <-> "sv57"
function clause hartSupports(Ext_Sv57) = config extensions.Sv57.supported : bool & (xlen == 64)

// Raise exceptions on improper A/D bits
enum clause extension = Ext_Svade
mapping clause extensionName = Ext_Svade <-> "svade"
function clause hartSupports(Ext_Svade) = config extensions.Svade.supported
// Hardware Updating of A/D Bits
enum clause extension = Ext_Svadu
mapping clause extensionName = Ext_Svadu <-> "svadu"
function clause hartSupports(Ext_Svadu) = config extensions.Svadu.supported
// Fine-Grained Address-Translation Cache Invalidation
enum clause extension = Ext_Svinval
mapping clause extensionName = Ext_Svinval <-> "svinval"
function clause hartSupports(Ext_Svinval) = config extensions.Svinval.supported
// NAPOT Translation Contiguity
enum clause extension = Ext_Svnapot
mapping clause extensionName = Ext_Svnapot <-> "svnapot"
function clause hartSupports(Ext_Svnapot) = config extensions.Svnapot.supported : bool & (xlen == 64)
// Page-Based Memory Types
enum clause extension = Ext_Svpbmt
mapping clause extensionName = Ext_Svpbmt <-> "svpbmt"
function clause hartSupports(Ext_Svpbmt) = config extensions.Svpbmt.supported : bool & (xlen == 64)
// PTE Reserved-for-Software Bits 60-59
enum clause extension = Ext_Svrsw60t59b
mapping clause extensionName = Ext_Svrsw60t59b <-> "svrsw60t59b"
function clause hartSupports(Ext_Svrsw60t59b) = config extensions.Svrsw60t59b.supported
// Address-Independent Latency of User-Mode Faults to Supervisor Addresses
enum clause extension = Ext_Svukte
mapping clause extensionName = Ext_Svukte <-> "svukte"
function clause hartSupports(Ext_Svukte) = sys_enable_experimental_extensions() & config extensions.Svukte.supported : bool & (xlen == 64)
// Obviating Memory-management Instructions after Marking PTEs valid
enum clause extension = Ext_Svvptc
mapping clause extensionName = Ext_Svvptc <-> "svvptc"
function clause hartSupports(Ext_Svvptc) = config extensions.Svvptc.supported

// Machine Counter Delegation
enum clause extension = Ext_Smcdeleg
mapping clause extensionName = Ext_Smcdeleg <-> "smcdeleg"
function clause hartSupports(Ext_Smcdeleg) = config extensions.Smcdeleg.supported
// Cycle and Instret Privilege Mode Filtering
enum clause extension = Ext_Smcntrpmf
mapping clause extensionName = Ext_Smcntrpmf <-> "smcntrpmf"
function clause hartSupports(Ext_Smcntrpmf) = config extensions.Smcntrpmf.supported
// Machine-mode view of the Indirect CSR Access
enum clause extension = Ext_Smcsrind
mapping clause extensionName = Ext_Smcsrind <-> "smcsrind"
function clause hartSupports(Ext_Smcsrind) = config extensions.Smcsrind.supported
// Double Trap (Machine)
enum clause extension = Ext_Smdbltrp
mapping clause extensionName = Ext_Smdbltrp <-> "smdbltrp"
function clause hartSupports(Ext_Smdbltrp) = config extensions.Smdbltrp.supported
function clause currentlyEnabled(Ext_Smdbltrp) = hartSupports(Ext_Smdbltrp)
// Machine-Level pointer masking for machine mode
enum clause extension = Ext_Smmpm
mapping clause extensionName = Ext_Smmpm <-> "smmpm"
function clause hartSupports(Ext_Smmpm) = config extensions.Smmpm.supported : bool & (xlen == 64)
function clause currentlyEnabled(Ext_Smmpm) = hartSupports(Ext_Smmpm)
// Machine-Level pointer masking for next lower privilege mode
enum clause extension = Ext_Smnpm
mapping clause extensionName = Ext_Smnpm <-> "smnpm"
function clause hartSupports(Ext_Smnpm) = config extensions.Smnpm.supported : bool & (xlen == 64)
function clause currentlyEnabled(Ext_Smnpm) = hartSupports(Ext_Smnpm) & currentlyEnabled(Ext_U)
// Machine-mode view of the state-enable extension
enum clause extension = Ext_Smstateen
mapping clause extensionName = Ext_Smstateen <-> "smstateen"
function clause hartSupports(Ext_Smstateen) = config extensions.Stateen.Smstateen.supported

// QoS identifiers
enum clause extension = Ext_Ssqosid
mapping clause extensionName = Ext_Ssqosid <-> "ssqosid"
function clause hartSupports(Ext_Ssqosid) = config extensions.Ssqosid.supported

// Environment extensions
// These extensions are not configurable via the config file
// To avoid ordering issues, they are placed at the bottom

// Indicates whether pointer masking support is available in supervisor mode
enum clause extension = Ext_Sspm
mapping clause extensionName = Ext_Sspm <-> "sspm"
function clause hartSupports(Ext_Sspm) = hartSupports(Ext_Smnpm) & hartSupports(Ext_S)
function clause currentlyEnabled(Ext_Sspm) = hartSupports(Ext_Sspm) & currentlyEnabled(Ext_S)
// Indicates whether pointer masking support is available in user mode
enum clause extension = Ext_Supm
mapping clause extensionName = Ext_Supm <-> "supm"
function clause hartSupports(Ext_Supm) = hartSupports(Ext_U) & (if hartSupports(Ext_S) then hartSupports(Ext_Ssnpm) else hartSupports(Ext_Smnpm))
function clause currentlyEnabled(Ext_Supm) = hartSupports(Ext_Supm) & currentlyEnabled(Ext_U)

// When adding a new extension X, we need to make sure that if X being supported
// depends on Y being supported, then the value associated to X is _greater_ than
// the value associated to Y. The default value is 0.

function hartSupports_measure(ext : extension) -> int =
  match ext {
    Ext_D => 1, // > F
    Ext_Ssu64xl => 1, // > S
    Ext_Zvkn => 1, // > Zvkned
    Ext_Zvks => 1, // > Zvksed
    Ext_Sspm => 1, // > S
    Ext_Supm => 1, // > S
    Ext_Ss1p12 => 1, // > S
    Ext_Ss1p13 => 1, // > S

    Ext_C => 2, // > D
    Ext_Zvknc => 2, // > Zvkn
    Ext_Zvkng => 2, // > Zvkn
    Ext_Zvksc => 2, // > Zvks
    Ext_Zvksg => 2, // > Zvks

    _ => 0,
  }

termination_measure hartSupports(ext) = hartSupports_measure(ext)

// When adding a new extension X, we need to make sure that if X being enabled
// depends on Y being enabled, then the value associated to X is _greater_ than
// the value associated to Y. The default value is 2, so that if it does not
// depend on anything or only on extensions A, B, C, D, F, M, S, Zve32x, Zvl* or Zicsr,
// nothing needs to be done.

function currentlyEnabled_measure(ext : extension) -> int =
  match ext {
    Ext_A => 0,
    Ext_B => 0,
    Ext_C => 0,
    Ext_M => 0,
    Ext_Zicsr => 0,
    Ext_Zvl128b => 0,
    Ext_Zvl32b => 0,
    Ext_Zvl64b => 0,
    Ext_Zimop => 0,

    Ext_F => 1, // > Zicsr
    Ext_S => 1, // > Zicsr
    Ext_U => 1, // > Zicsr
    Ext_Zaamo => 1, // > A
    Ext_Zalrsc => 1, // > A
    Ext_Zca => 1, // > C
    Ext_Zicntr => 1, // > Zicsr
    Ext_Zihpm => 1, // > Zicsr
    Ext_Zve32x => 1, // > Zvl32b
    Ext_Smstateen => 1, // > Zicsr
    Ext_Ssstateen => 1, // > Zicsr

    // Note: even though these match the default case, making them explicit to
    // annotate the chain of dependencies
    Ext_D => 2, // > F
    Ext_Ss1p12 => 2, // > S
    Ext_Ss1p13 => 2, // > S
    Ext_Sscounterenw => 2, // > S
    Ext_Ssdbltrp => 2, // > S
    Ext_Ssstrict => 2, // > S
    Ext_Sv39 => 2, // > S
    Ext_Zfh => 2, // > F
    Ext_Zvbb => 2, // > Zve32x
    Ext_Zve32f => 2, // > Zve32x
    Ext_Zve64x => 2, // > Zve32x
    Ext_Zcmop => 2, // > Zca
    Ext_Zicfiss => 2, // > Zaamo

    Ext_Ssccptr => 3, // > Sv39
    Ext_Sscsrind => 3, // > Smcsrind
    Ext_Supm => 3, // > U
    Ext_Svnapot => 3, // > Sv39
    Ext_Svpbmt => 3, // > Sv39
    Ext_Svukte => 3, // > Sv39
    Ext_Svvptc => 3, // > Sv39
    Ext_Svrsw60t59b => 3, // > Sv39
    Ext_Zacas => 3, // > Zaamo
    Ext_Zcd => 3, // > D
    Ext_Zfhmin => 3, // > Zfh
    Ext_Zicfilp => 3, // > get_xLPE
    Ext_Zvbc => 3, // > Zve64x
    Ext_Zve64f => 3, // > Zve64x
    Ext_Zvfbfmin => 3, // > Zve32f
    Ext_Zvkb => 3, // > Zvbb
    Ext_Zvknhb => 3, // > Zve64x

    Ext_H => 4, // > virtual_mem_supported
    Ext_Ziccamoc => 4, // > Zacas
    Ext_Zve64d => 4, // > Zve64f
    Ext_Zvfbfwma => 4, // > Zvfbfmin
    Ext_Zvfh => 4, // > Zfhmin

    Ext_Ssccfg => 5, // > Sscsrind
    Ext_Smcdeleg => 5, // > Sscsrind
    Ext_Shcounterenw => 5, // > H
    Ext_Shgatpa => 5, // > H
    Ext_Shlcofideleg => 5, // > H
    Ext_Shtvala => 5, // > H
    Ext_Shvsatpa => 5, // > H
    Ext_Shvstvala => 5, // > H
    Ext_Shvstvecd => 5, // > H
    Ext_V => 5, // > Zve64d
    Ext_Zvfhmin => 5, // > Zvfh

    Ext_Sha => 6, // > its dependencies

    Ext_Zfinx => 10, // > is_zfinx_enabled_by_stateen

    Ext_Zdinx => 11, // > Zfinx
    Ext_Zhinx => 11, // > Zfinx

    Ext_Zhinxmin => 12, // > Zhinx

    _ => 2
  }

termination_measure currentlyEnabled(ext) = currentlyEnabled_measure(ext)

let extensions_ordered_for_isa_string = [
  // Single letter extensions.
  Ext_M,
  Ext_A,
  Ext_F,
  Ext_D,
  // Ext_G,
  // Ext_Q,
  Ext_C,
  Ext_B,
  // Ext_P,
  Ext_V,
  Ext_H,
  // S and U are not valid extensions in the device-tree, whereas H is.

  // Z extensions, ordered by category and then alphabetically.
  // Zi
  Ext_Zibi,
  Ext_Zic64b,
  Ext_Zicbom,
  Ext_Zicbop,
  Ext_Zicboz,
  Ext_Ziccamoa,
  Ext_Ziccamoc,
  Ext_Ziccif,
  Ext_Zicclsm,
  Ext_Ziccrse,
  Ext_Zicfilp,
  Ext_Zicfiss,
  Ext_Zicntr,
  Ext_Zicond,
  Ext_Zicsr,
  Ext_Zifencei,
  Ext_Zihintntl,
  Ext_Zihintpause,
  Ext_Zihpm,
  Ext_Zilx,
  Ext_Zimop,

  // Zm
  Ext_Zmmul,

  // Za
  Ext_Za128rs,
  Ext_Za64rs,
  Ext_Zaamo,
  Ext_Zabha,
  Ext_Zacas,
  Ext_Zalrsc,
  Ext_Zama16b,
  Ext_Zawrs,

  // Zf, Zd, and Zq
  Ext_Zfa,
  Ext_Zfbfmin,
  Ext_Zfh,
  Ext_Zfhmin,
  Ext_Zfinx,
  Ext_Zdinx,
  Ext_Zhinx,
  Ext_Zhinxmin,

  // Zc
  Ext_Zca,
  Ext_Zcb,
  Ext_Zcd,
  Ext_Zcf,
  Ext_Zcmop,

  // Zb
  Ext_Zba,
  Ext_Zbb,
  Ext_Zbc,
  Ext_Zbkb,
  Ext_Zbkc,
  Ext_Zbkx,
  Ext_Zbs,

  // Zk
  Ext_Zknd,
  Ext_Zkne,
  Ext_Zknh,
  Ext_Zkr,
  Ext_Zksed,
  Ext_Zksh,
  Ext_Zkt,

  //Zvabd
  Ext_Zvabd,

  // Zvb
  Ext_Zvbb,
  Ext_Zvbc,

  // Zve
  Ext_Zve32f,
  Ext_Zve32x,
  Ext_Zve64d,
  Ext_Zve64f,
  Ext_Zve64x,

  // Zvfbf
  Ext_Zvfbfmin,
  Ext_Zvfbfwma,

  // Zvfh
  Ext_Zvfh,
  Ext_Zvfhmin,

  // Zvk
  Ext_Zvkb,
  Ext_Zvkg,
  Ext_Zvkn,
  Ext_Zvknc,
  Ext_Zvkned,
  Ext_Zvkng,
  Ext_Zvknha,
  Ext_Zvknhb,
  Ext_Zvks,
  Ext_Zvksc,
  Ext_Zvksed,
  Ext_Zvksg,
  Ext_Zvksh,
  Ext_Zvkt,

  // Zvl
  Ext_Zvl32b,
  Ext_Zvl64b,
  Ext_Zvl128b,
  Ext_Zvl256b,
  Ext_Zvl512b,
  Ext_Zvl1024b,
  Ext_Zvl2048b,
  Ext_Zvl4096b,
  Ext_Zvl8192b,
  Ext_Zvl16384b,
  Ext_Zvl32768b,
  Ext_Zvl65536b,

  // User-level extensions, ordered alphabetically.
  Ext_Supm,

  // Supervisor extensions, ordered alphabetically.
  Ext_Ss1p12,
  Ext_Ss1p13,
  Ext_Ssccfg,
  Ext_Ssccptr,
  Ext_Sscofpmf,
  Ext_Sscounterenw,
  Ext_Sscsrind,
  Ext_Ssdbltrp,
  Ext_Ssnpm,
  Ext_Sspm,
  Ext_Ssqosid,
  Ext_Ssstateen,
  Ext_Ssstrict,
  Ext_Sstc,
  Ext_Sstvala,
  Ext_Sstvecd,
  Ext_Ssu64xl,
  Ext_Svade,
  Ext_Svadu,
  Ext_Svinval,
  Ext_Svnapot,
  Ext_Svpbmt,
  Ext_Svrsw60t59b,
  Ext_Svukte,
  Ext_Svvptc,

  // Hypervisor extensions, ordered alphabetically.
  Ext_Sha,
  Ext_Shcounterenw,
  Ext_Shgatpa,
  Ext_Shlcofideleg,
  Ext_Shtvala,
  Ext_Shvsatpa,
  Ext_Shvstvala,
  Ext_Shvstvecd,

  // Machine mode extensions, ordered alphabetically.
  Ext_Smcdeleg,
  Ext_Smcntrpmf,
  Ext_Smcsrind,
  Ext_Smdbltrp,
  Ext_Smmpm,
  Ext_Smnpm,
  Ext_Smstateen,

  // Debug extensions
  Ext_Sdtrig,
]

// Computing the `vl` from an `AVL` for a vector extension has to
// account for EGSMAX, which is the largest EGS (element group size,
// which must be a power-of-two) supported by the implementation. Each
// vector crypto instruction that operates on element groups
// explicitly specifies this parameter.  This list specifies an
// extension with its EGS specified as the exponent of 2.

type egs_exp = range(1, 3)

let extensions_with_element_group_size : list((extension, egs_exp)) = [|
  (Ext_Zvkned, 2),
  (Ext_Zvknha, 2),
  (Ext_Zvknhb, 2),
  (Ext_Zvkg  , 2),
  (Ext_Zvksed, 2),
  (Ext_Zvksh , 3),
|]

register supported_egsmax_exp : option(egs_exp) = None()

// This function should be called on startup.
function set_supported_egsmax(exts : list((extension, egs_exp))) -> unit =
  match (supported_egsmax_exp, exts) {
    (_, [||]) => (),
    (None(), (ext, egs_exp) :: rest) => {
      if hartSupports(ext)
      then supported_egsmax_exp = Some(egs_exp);
      set_supported_egsmax(rest)
    },
    (Some(egsmax_exp), (ext, egs_exp) :: rest) => {
      if hartSupports(ext) & egsmax_exp < egs_exp
      then supported_egsmax_exp = Some(egs_exp);
      set_supported_egsmax(rest)
    },
  }
