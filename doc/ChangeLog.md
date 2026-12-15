# Release notes for the next version

- Important issues addressed and bugs fixed:
  - https://github.com/riscv/sail-riscv/issues/2199: the RCID and MCID fields in `srmcfg` were swapped
  - https://github.com/riscv/sail-riscv/pull/2206: fixed scalar EMUL alignment and overlap checks for vector crypto `.vs` instructions while preserving legal `.vv` register overlap.
  - https://github.com/riscv/sail-riscv/pull/2220: `vlseg<nf>e<eew>ff.v` kept reading a segment after one of its fields faulted, and could take a trigger breakpoint with `vl` already trimmed

- Updates to the [configuration file](../config/config.json.in):
  - `rcid_length` and `mcid_length` can be set to 0 to make the field read-only zero
  - `xtval_nonzero.software_check` was removed. Software-check exceptions now always write `xtval`.

# Release notes for version 0.17.1

This is a bug-fix release for the bug listed below.
There are no changes to the configuration file, so the model
configuration is fully compatible with that of version 0.17.

- Important issues addressed and bugs fixed:
  - https://github.com/riscv/sail-riscv/pull/2187: legalize `mcontrol6` load/store/execute bits instead of rejecting the entire write
  - https://github.com/riscv/sail-riscv/issues/2183: fixed `tdata1` writes not updating the trigger type correctly
  - https://github.com/riscv/sail-riscv/pull/2188: pending `mcontrol6` matches are now cleared on trap
  - https://github.com/riscv/sail-riscv/pull/2189: fixed assertions firing on some vector loads/stores with invalid EMUL

# Release notes for version 0.17

The main highlights of this release are added support for several
extensions, many bug fixes, improved performance and a more flexible
configuration scheme for Sdtrig. This release now supports all the
extensions in the RVA23 profiles.

- The following extensions have been added:
  - Shlcofideleg
  - Smcsrind
  - Sscsrind
  - Ss1p13
  - Ss1p12
  - Smcdeleg
  - Ssccfg
  - Zvl2048b, Zvl4096b, Zvl8192b, Zvl16384b, Zvl32768b, and Zvl65536b

- Updates to the [configuration file](../config/config.json.in):
  - The WARL behavior of a reserved or unimplemented encoding written to `mstatus.MPP`
    can now map to the least-privileged implemented mode or keep the previous
    legal value; see `base.reserved_behavior.illegal_privilege`.
  - Whether xRET clears any outstanding LR reservation can now be specified;
    see `platform.reservation.invalidate_on_xret`.
  - Whether the `misa` CSR is implemented can now be specified; see
    `base.misa.implemented`.
  - The read-only value of the `misa.X` bit can now be configured; see
    `base.misa.has_non_standard_extensions`.
  - Whether bit 0 of `hedeleg` (instruction address misaligned exceptions)
    is writable can now be specified; see `extensions.H.hedeleg_zero_writable`.
  - Bits of `mideleg` for lower-level interrupts can now be configured
    as read-only one (i.e. always delegated); see
    `base.mideleg.read_only_one_bits`.
  - When GEILEN is 0, `mideleg.SGEI` can now be configured as writable via
    `base.mideleg.delegatable_bits` or read-only one via
    `base.mideleg.read_only_one_bits`.
  - The configuration for the Sdtrig extension has been changed to enable
    per-trigger configuration, and enable different trigger variant combinations
    to be available at different `tselect` indices; see `extensions.Sdtrig.triggers`.
    As a result, the `extensions.Sdtrig.{icount,itrigger,etrigger}` fields
    have been removed.
  - The number of implemented bits of `scontext` and `hcontext`
    (i.e. the `hcontext` field of `mcontext`) can now be specified,
    see `extensions.Sdtrig.hcontext.width` and
    `extensions.Sdtrig.scontext.width`.
  - Whether the `tcontrol` CSR is supported can now be specified. Previously,
    this was controlled implicitly by the use of the `Use_tcontrol` reentrancy
    option; now it can be specified directly; see `extensions.Sdtrig.tcontrol.supported`.
  - The number of implemented bits in `miselect` can be specified; see
    `extensions.Smcsrind.miselectlen`.
  - The number of implemented bits in `siselect` and `vsiselect` can be
    specified; see `extensions.Sscsrind.siselectlen`.
  - The PMAs of a memory region can be optionally overridden for Svpbmt
    using `nc_overrides` (for `PBMT=NC`) and
    `io_overrides` (for `PBMT=IO`); see `extensions.Svpbmt`.
  - Which `CBIE` encodings `menvcfg`, `senvcfg` and `henvcfg` support can be
    specified, see `base.envcfg.menvcfg_legal_cbie`,
    `base.envcfg.senvcfg_legal_cbie` and `base.envcfg.henvcfg_legal_cbie`.
    Writes of unsupported encodings now leave the field unchanged.
  - `platform.wfi_available_to_user_mode` now also applies to VU-mode, and
    `platform.wfi_is_nop` now also applies to VS-mode and VU-mode when
    `mstatus.TW`=1.

- The command line interface has been updated:
  - The `--version` command-line option now shows the `git` version
    for a non-release build. The output of this option from released
    builds are not affected.

- Important issues addressed and bugs fixed:
  - https://github.com/riscv/sail-riscv/issues/1522 : updates to `misa` were not handled correctly
  - https://github.com/riscv/sail-riscv/issues/2033 : execute address triggers ignored the instruction size
  - https://github.com/riscv/sail-riscv/issues/2065 : `xstatus.MXR` should only be applied to explicit memory accesses
  - https://github.com/riscv/sail-riscv/issues/2075 : `xret` cleared `mstatus.MPRV` for version 1.11 of the privileged ISA
  - https://github.com/riscv/sail-riscv/issues/2080 : `vsip`/`vsie` writes should not change `hip`/`hie` when not delegated by `hideleg`
  - https://github.com/riscv/sail-riscv/issues/2081 : `HLVX*` instructions should page-fault on VS-stage shadow stack pages
  - https://github.com/riscv/sail-riscv/issues/2083 : `xSSE` changes should take effect immediately, even for cached shadow stack PTEs
  - https://github.com/riscv/sail-riscv/issues/2088 : `vsha2ch`, `vsha2cl`, `vsha2ms` did not trap when `LMUL*VLEN < EGW`
  - https://github.com/riscv/sail-riscv/issues/2089 : `fcsr` access blocked by `{h,s}stateen0.FCSR` should raise virtual instruction instead of illegal instruction exception
  - https://github.com/riscv/sail-riscv/issues/2090 : negated Sdtrig matches fired incorrectly on multibyte accesses
  - https://github.com/riscv/sail-riscv/pull/2093 : `hstateen` should only mask `sstateen` in VS-mode or VU-mode
  - https://github.com/riscv/sail-riscv/issues/2100 : incorrect TLB handling for PTEs with PBMT bits set for Privileged ISA version 1.11 without Svpbmt
  - https://github.com/riscv/sail-riscv/pull/2102 : `fli.h` should not depend on an enabled vector unit when Zvfh is supported.
  - https://github.com/riscv/sail-riscv/pull/2103 : landing pad state was set incorrectly for indirect jumps that trapped
  - https://github.com/riscv/sail-riscv/pull/2105 : `mstatus.{MXR,TVM}` should be read-only 0 when `satp.MODE` is read-only 0
  - https://github.com/riscv/sail-riscv/pull/2108 : accessing double registers for Zdinx caused asserts
  - https://github.com/riscv/sail-riscv/pull/2111 : GVA was set from the current privilege mode for trigger breakpoints, instead of whether `tval` holds a guest virtual address
  - https://github.com/riscv/sail-riscv/pull/2115 : fix `vfwmaccbf16.vf` EMUL check and setting of invalid flag when no element is active
  - https://github.com/riscv/sail-riscv/issues/2122 : `xtval` should always get a 32-bit "instruction" when Zca is disabled
  - https://github.com/riscv/sail-riscv/pull/2124 : accessing a shadow-stack page with a reserved Svnapot encoding raised an access fault instead of a page fault.
  - https://github.com/riscv/sail-riscv/pull/2133 : fix handling of illegal LMUL for `vrgatherei16.vv`
  - https://github.com/riscv/sail-riscv/pull/2135 : fix source/dest register group overlap checks for `viota.m`
  - https://github.com/riscv/sail-riscv/pull/2148 : pointer masking was not applied to each part of a split access
  - https://github.com/riscv/sail-riscv/issues/2149 : CBO guest-page faults incorrectly stored the cache line address instead of the faulting address in `mtval2`/`htval`
  - https://github.com/riscv/sail-riscv/pull/2152 : fix handling of illegal overlapping groups if the EEWs differ for `vfwmacc.vf`, `vfwnmacc.vf`, `vfwmsac.vf`, `vfwnmsac.vf`.
  - https://github.com/riscv/sail-riscv/pull/2153 : fix handling of illegal overlapping groups for compare instructions including `vmadc`/`vmsbc`
  - https://github.com/riscv/sail-riscv/issues/2155 : only transform trapping instruction for explicit memory accesses
  - https://github.com/riscv/sail-riscv/issues/2156 : hideleg.LCOFI stayed writable while mideleg.LCOFI was 0
  - https://github.com/riscv/sail-riscv/issues/2157 : `platform.wfi_is_nop` was ignored in VS-mode and VU-mode
  - https://github.com/riscv/sail-riscv/pull/2163 : a trapping SSPOPCHK instruction should not fire a load-data `mcontrol6` trigger
  - https://github.com/riscv/sail-riscv/pull/2167 : the `hit` fields for `mcontrol6` triggers were incorrectly updated for vector loads
  - https://github.com/riscv/sail-riscv/pull/2169 : trigger firing did not observe specified priorities
  - https://github.com/riscv/sail-riscv/pull/2172 : SSAMOSWAP should be transformed like an AMO for `mtinst`/`htinst`

- Other notes:
  - Performance benchmarking has been added to CI.
  - The C++ codebase now uses C++20.

# Release notes for version 0.16

The highlight of this release is the essential completion of the
Sdtrig extension (though external triggers are not yet supported).

- Sdtrig now supports the `mcontrol6` trigger and context matching in
  `textra32` and `textra64`, allowing more precise control over when
  triggers match and fire.

- Updates to the [configuration file](../config/config.json.in):
  - Configuration options have been added for `mcontrol6` in Sdtrig;
    see `extensions.Sdtrig.mcontrol6`.
  - The supported `textra` context matches for `mhselect` and `sselect`
    and the number of implemented `mhvalue` and `svalue` bits can
    be configured, see `extensions.Sdtrig.textra`.
  - Each bit of `mstateen0`, `hstateen0` and `sstateen0` can now be
    configured as writable, read-only zero or read-only one (`CSRBit_Writable`,
    `CSRBit_ReadOnlyZero` or `CSRBit_ReadOnlyOne`), see `mstateen0`,
    `hstateen0` and `sstateen0` under `extensions.Stateen`.
    Bit 63 of `mstateen1`, `mstateen2` and `mstateen3` can now be
    configured the same way, see `mstateen1`, `mstateen2` and `mstateen3`
    under `extensions.Stateen`. `C_readonly_zero` and `SE0_readonly_zero`
    have been removed as part of this change.
  - Whether an implicit access to a VS-stage PTE sets the D bit of a
    writable G-stage PTE can now be specified, see
    `extensions.H.implicit_vs_pte_access_sets_gstage_d`.
  - When invalid physical addresses need to be transformed to be
    reported in `xtval`, a constant invalid physical address can now
    be specified; see `memory.invalid_physical_address`.

- Important issues addressed and bugs fixed:
  - https://github.com/riscv/sail-riscv/issues/2021 : `mstateen1/2/3` and `hstateen1/2/3` bit 63 should be writable when H is implemented
  - https://github.com/riscv/sail-riscv/issues/2005 : `medeleg` and `hedeleg` bit 18 (software check) should be read-only zero before priv 1.13 unless Zicfilp or Zicfiss is supported
  - https://github.com/riscv/sail-riscv/issues/2001 : `hstatus.GVA` and `mstatus.GVA` were set even when no guest virtual address was written to `stval`/`mtval`
  - https://github.com/riscv/sail-riscv/issues/1986 : Indexed segment stores only check the index group against the first field for source EEW overlap
  - https://github.com/riscv/sail-riscv/issues/1962 : invalid addresses were converted into valid addresses in `xtval`

# Release notes for version 0.15

The highlights of this release are the addition of the Double Trap
extension, partial support for the Sdtrig extension, and a basic event
framework.

- The following extensions have been added:
  - Smdbltrp
  - Ssdbltrp
  - Ssstrict
  - Sdtrig
    - This support is partial: only icount, itrigger, and etrigger
      triggers are supported; tdata3 and context CSRs are supported
      however context matching in textra is not yet supported.

- The model now supports the selection and configuration for a few
  basic events; this enables event counters to be incremented.

- Updates to the [configuration file](../config/config.json.in):
  - The number of implemented bits in the `mhpmevent` and
    `mhpmcounter` CSRs can be configured; see
    `base.hpmevent_width_bits` and `base.hpmcounter_width_bits`.
  - Events can be configured using `platform.event_selectors`.
  - Whether a HPM counter increments during a write to its associated
    event CSR can be configured; see
    `base.hpmcounter_increments_in_self_hpmevent_write`.
  - Whether the `mcountinhibit` CSR is supported, and if so, which
    bits are writable, can now be specified; see `base.mcountinhibit`.
  - Whether a trap writes a transformed instruction to `mtinst`/`htinst`
    instead of zero can now be specified per exception type, see
    `extensions.H.transformed_instruction`.
  - Each bit of `misa` can now be individually marked mutable; see
    `extensions.M.mutable_misa`, `extensions.F.mutable_misa`, etc.
    `base.writable_misa` has been removed as part of this change.
  - Various configuration options have been added for Sdtrig; see
    `extensions.Sdtrig`.

- The command line interface has been updated:
  - A `--trace-trigger` command-line option has been added to track
    triggers in the execution trace.

- Important issues addressed and bugs fixed:
  - https://github.com/riscv/sail-riscv/pull/2009 : `medeleg` and `hedeleg` bit 19 (hardware error) should be read-only zero before priv 1.13
  - https://github.com/riscv/sail-riscv/issues/1997 : a non-leaf PTE with bit 59 or 60 set raises a page fault even when Svrsw60t59b is enabled
  - https://github.com/riscv/sail-riscv/issues/1988 : `mcycle` and `minstret` should not depend on Zicntr
  - https://github.com/riscv/sail-riscv/issues/1984 : `fence.i` is supported though `Zifencei` is configured as unsupported
  - https://github.com/riscv/sail-riscv/issues/1981 : `mtval` must be read-only zero if no exceptions set `mtval` to a non-zero value
  - https://github.com/riscv/sail-riscv/issues/1979 : the MAG PMA does not apply to `ssamoswap`
  - https://github.com/riscv/sail-riscv/issues/1972 : `hie.SGEIE` and `mie.SGEIE` should be read-only zero when GEILEN is 0
  - https://github.com/riscv/sail-riscv/issues/1971 : `htval`/`mtval2` must be zero for non guest-page faults caused by G-stage failures
  - https://github.com/riscv/sail-riscv/issues/1967 : `mhpmevent*` and `mhpmcounter*` should not depend on Zihpm
  - https://github.com/riscv/sail-riscv/pull/1965 : a G-stage TLB hit under Sv32x4 used an 8-byte PTE, overwriting the adjacent PTE on A/D updates
  - https://github.com/riscv/sail-riscv/issues/1850 : schema validation fails to catch invalid configs

- Other notes:
  - The model now requires the Sail 0.20.3 compiler version.
  - The model now uses version 2 of the Sail concurrency interface.

# Release notes for version 0.14.1

This is primarily a bug-fix release with fixes for the issues listed
below. There are no changes to the configuration file, so the model
configuration is fully compatible with that of version 0.14.

This release fixes the page-straddling access limitation for
hypervisor `HLV*`/`HSV*` load/store instructions mentioned in release
0.14.

- Support for booting Linux with an `initramfs` has been added, see
  [os-boot/README.md](../os-boot/README.md). This allows a boot upto a
  terminal shell prompt.

- Important issues addressed and bugs fixed:
  - https://github.com/riscv/sail-riscv/issues/1943 : `mstatus.SPELP` should be read-only zero when Supervisor mode is not implemented
  - https://github.com/riscv/sail-riscv/issues/1938 : `scause`/`vscause` rejected Exception Codes in 0-31 that the spec requires them to hold, such as hypervisor codes when `H` is not implemented
  - https://github.com/riscv/sail-riscv/issues/1913 : `hlv*` and `hsv*` did not correctly handle page-straddling misaligned accesses

# Release notes for version 0.14

The highlight of this release is the addition of the `H` hypervisor
extension and several of the `Sh` family of extensions. This is
accompanied by hypervisor tests that have been added to the CI; see
below. There is a known limitation in the implementation: the
hypervisor `HLV*`/`HSV*` load/store instructions do not handle
page-straddling accesses correctly. This will be fixed in the next
release.

The JSON schema for the configuration file has been added as an
individual release artifact and can be downloaded from the releases
page.

- The following extensions have been added:
  - H
  - Sha
  - Shcounterenw
  - Shgatpa
  - Shtvala
  - Shvsatpa
  - Shvstvala
  - Shvstvecd

- The following unratified extensions have been added:
  - Svukte
  - Zilx

- Updates to the [configuration file](../config/config.json.in):
  - The number of guest external interrupts (GEILEN) can be specified, see
    `extensions.H.geilen`. The default is XLEN-1.
  - The default `platform.clint.size` is now 0xc000 rather than 0xc0000.
    The CLINT register map ends at offset 0xbfff, so everything beyond it
    was claimed by the model but never used.
  - Which VS-stage translation modes `vsatp` supports can be specified, see
    `extensions.H.vsatp_modes`. Bare is always supported.
  - Whether the Sstvecd extension is supported can be specified, see
    `extensions.Sstvecd.supported`. It was previously implied by
    supervisor mode, so the model claimed `sstvecd` even when `stvec`
    did not support the `direct` mode.
  - Which trap vector modes `vstvec` supports can be specified, see
    `base.vstvec.direct` and `base.vstvec.vectored`, mirroring the
    existing `base.stvec` options.
  - Which G-stage translation modes `hgatp` supports can be specified,
    see `extensions.H.hgatp_modes`. Bare is always supported. With
    Shgatpa enabled, each mode supported in `satp` must have its
    matching SvNNx4 mode enabled.
  - Whether a guest-page fault writes the faulting guest physical
    address to `htval`/`mtval2` can be specified, see
    `extensions.H.guest_page_fault_writes_htval`. Enabling Shtvala
    requires this option to be enabled.
  - Whether each bit of `hcounteren` is writable or read-only zero can
    be specified, see `base.hcounteren_writable_bits`.
  - Additional exceptions are now supported by `base.xtval_nonzero`,
    which specifies which exceptions write non-zero values to the
    `xtval` CSRs; these are the guest-page-fault exceptions, and the
    virtual-instruction and hardware-error exceptions. See
    `base.xtval_nonzero`.
  - Whether machine-mode and supervisor-mode interrupts are supported
    by a platform can be individually configured, see
    `platform.interrupts` for machine-mode and
    `extensions.S.interrupts` for supervisor-mode interrupts respectively.
  - The default value of `base.medeleg.delegatable_bits` now also
    includes the exception codes introduced by H, i.e. VS-mode
    environment calls, virtual instructions, and the guest-page faults.
  - The configuration for exceptions from misaligned LR/SC has been
    modified; they now have a configuration that is similar to, but
    independent of, AMOs. See `memory.misaligned.exceptions.lrsc`
    and the `misaligned_exceptions.lrsc` PMA attribute.
  - Writes of reserved values to `xenvcfg.CBIE` and `xtvec.MODE` can
    now also be ignored; see `reserved_behavior.pmpcfg_write_only` and
    `reserved_behavior.xenvcfg_cbie`.
  - The number of implemented ASID bits (`satp.ASID` / `vsatp.ASID`)
    can be specified, see `memory.asidlen`. The default is ASIDMAX
    (9 for RV32, 16 for RV64). Values from 0 through ASIDMAX are
    allowed; bits above ASIDLEN are read-only zero.
  - The number of implemented VMID bits (`hgatp.VMID`) can be
    specified, see `memory.vmidlen`. The default is VMIDMAX (7 for
    RV32, 14 for RV64). Values from 0 through VMIDMAX are allowed;
    bits above VMIDLEN are read-only zero.

- The Zicntr extension now requires a source of time. Currently, the
  only source of time is the CLINT, hence enabling support for Zicntr
  now also requires that the CLINT be enabled.

- Xvisor boot is now tested in CI. The `os-boot` Makefile has been
  generalized to build both the Linux and Xvisor images.

- The simple interrupt generator can now drive guest external interrupts.
  A new `guest` register at offset 8 sets or clears one `hgeip` bit, which
  allows triggering `mip.SGEIP` and `hip.VSEIP`. The device version is bumped
  to 1.1, see [the documentation](SimpleInterruptGenerator.md).

- Important issues addressed and bugs fixed:
  - `extensions.Svbare.supported` had no effect, `satp` accepted the Bare
    mode whether or not Svbare was configured. `validate_config()` now also
    rejects a configuration that supports supervisor mode but no `satp` mode.
  - https://github.com/riscv/sail-riscv/issues/1883 : `Zvabd` was bumped from 0.7 to 0.9. The encoding changed incompatibly during ARC review
  - https://github.com/riscv/sail-riscv/issues/1882 : missed overlap checks for widening vector multiply accumulates
  - https://github.com/riscv/sail-riscv/issues/1880 : some cases of Zvknh instructions did not check for valid `vl`

- Other notes:
  - The test suite has been updated to the latest release (2026-08-20)
    from sail-riscv-tests. This adds the `XUANTIE-RV/damo-rv-priv-ats` hypervisor
    tests, enabled with `-DENABLE_DAMO_TESTS=TRUE`.

# Release notes for version 0.13.1

This is primarily a bug-fix release with fixes for the issues listed
below. There are no changes to the configuration file, so the model
configuration is fully compatible with that of version 0.13.

- The command line interface has been updated:
  - A new `--trace-pmp` option has been added to enable trace output
    for PMP checks.

- Important issues addressed and bugs fixed:
  - https://github.com/riscv/sail-riscv/issues/1836 : machine mode interrupts in mip and mie were not delegated correctly to sip and sie
  - https://github.com/riscv/sail-riscv/issues/1832 : Zama16b validation check should require at least 16 bytes, not exactly 16 bytes
  - https://github.com/riscv/sail-riscv/issues/1829 : seed CSR OPST field contained random values

# Release notes for version 0.13

The main highlights of this release are the addition of the misaligned
atomicity granule PMA, an [experimental RISC-V
emulator](../lean_emulator/README.md) in Lean extracted from the Sail
model, and experimental support for a [remote server endpoint for GDB
and LLDB](../c_emulator/gdb/README.md).

- The following extensions have been added:
  - Zama16b

- Updates to the [configuration file](../config/config.json.in):
  - The version of the privileged ISA specification for the model can
    be specified; see `base.privileged_isa_version`. Note that not
    all versions can be specified as yet, and not all version-affected
    functionality is implemented.
  - The number of implemented physical address bits can be specified;
    see `memory.physaddr_bits`.
  - Delegatable subsets of `medeleg` and `mideleg` can be specified;
    see `base.medeleg.delegatable_bits` and `base.mideleg.delegatable_bits`.
  - Finer-grained control on when `mstatus.FS` is dirtied by changes
    to `fflags` is now possible; see `extensions.F.fflags_dirty_policy`.
  - PMA regions now have two additional attributes to support the
    Misaligned Atomicity Granule PMA: `misaligned_atomicity_granule_size_exp`
    and `vector_misaligned_atomicity_granule_size_exp`, specifying the
    MAG as a power of 2 for scalar and vector accesses respectively. A
    value of `0` indicates an absence of the MAG PMA. The value is
    restricted to a maximum of `12` (corresponding to a page size).
  - The pre-address-translation `memory.misaligned.exceptions.amo`
    configuration now allows misaligned AMOs to not raise an exception
    (but see following sentence); in this case, the misalignment will
    be checked by the MAG PMA for the access address. However,
    exceptions are still raised for misaligned AMOs that straddle 4K
    page boundaries when virtual memory is active, since the maximum
    MAG is 2^12. The default has been changed to not raise exceptions;
    this is not compatible with previous versions. To recover previous
    behavior, specify `memory.misaligned.exceptions.amo` as
    `{"Some": "AccessFault"}`.
  - `memory.misaligned.allowed_within_exp` was renamed to
    `memory.misaligned.default_allowed_within_exp` to indicate that
    this parameter now specifies the default misaligned atomicity
    granule that is used when no MAG PMA is specified for a memory
    region.

- The command line interface has been updated:
  - A `--stop-at-pc` option terminates execution when the program counter
    reaches the specified address.
  - A `--dump-memory` option can be used to generate raw memory dump files
    for each main memory region after execution ends.

- Important issues addressed and bugs fixed:
  - https://github.com/riscv/sail-riscv/issues/1807 : fix assertion on non-zero `mideleg` triggered by clearing `misa.S`
  - https://github.com/riscv/sail-riscv/issues/1794 : `vtype.vill` was not set when SEW was configured to exceed ELEN
  - https://github.com/riscv/sail-riscv/issues/1782 : Invalid register group assertion for `vrgatherei16.vv`
  - https://github.com/riscv/sail-riscv/issues/1753 : Access to `xenvcfg` CSRs need to be gated by the specification version
  - https://github.com/riscv/sail-riscv/issues/1750 : Non-segmented indexed loads were trapping on legal overlaps
  - https://github.com/riscv/sail-riscv/issues/1748 : Segment loads/stores whose register numbers increment past v31 were not treated as reserved.
  - https://github.com/riscv/sail-riscv/issues/1069 : `vssubu` did not set `vxsat`

- Other notes:
  - The model now requires the Sail 0.20.2 compiler version.
  - The test suite has been updated to the latest release (2026-06-10)
    from sail-riscv-tests. VLEN=64 is now tested in CI.

# Release notes for version 0.12

The main highlights of this release are the addition of the pointer
masking extensions, improved performance, more configuration
parameters and stricter handling of register constraints in the vector
extension.

- The following extensions have been added:
  - Smmpm
  - Smnpm
  - Ssnpm
  - Sspm
  - Supm

- Performance improvements:
  - https://github.com/riscv/sail-riscv/pull/1692 : An optional `ENABLE_LTO`
    build option, when enabled, applies link-time optimization to both the
    simulator and the bundled libgmp, with performance improvements
    (e.g. Linux boot time reduced by up to ~50%). This is off by default to keep
    incremental builds fast, enabled in CI and release builds.

- Updates to the [configuration file](../config/config.json.in):
  - The CLINT and simple interrupt generator can be marked as not
    supported for platforms that do not contain these MMIO devices;
    see `platform.clint.supported` and `platform.simple_interrupt_generator.supported`.
  - An option to control whether reservations can be cancelled by stores
    by the same hart to the reservation set has been added; see
    `platform.reservation.invalidate_on_same_hart_store`. This defaults
    to false to match previous behavior.
  - The maximum supported index EEW for the indexed vector addressing
    mode can be specified; see `extensions.V.max_index_eew_exp`.
  - The supported modes of `mtvec` and `stvec` and the alignment
    constraints of their bases can now be specified; see `base.mtvec`
    and `base.stvec`.
  - The `base.scounteren_writable_bits` option now does not ignore the
    lowest three bits, governing access to the `cycle`, `time` and
    `instret` CSRs from U-mode.
  - Writable bits of the `mcounteren` CSR can now be specified;
    see `base.mcounteren_writable_bits`. (This was previously controlled
    by `base.writable_hpm_counters`, which was incorrect.)
  - The WFI instruction can be optionally made available to User mode;
    see `platform.wfi_available_to_user_mode`. This is set to false
    by default for backwards compatibility.
  - New option `extensions.V.vstart.zero_required.arith` (default `true`)
    controls whether vector arithmetic instructions raise an illegal instruction
    exception when vstart is non-zero. This option also governs instructions from
    the Zvbb, Zvbc, Zvabd, Zvfbfmin, and Zvfbfwma extensions. The default value of
    true introduces a backward-incompatible change compared to previous versions,
    but can be changed to preserve the earlier behaviour.
  - New option `extensions.V.vstart.zero_required.scalar_move` (default
    `true`) controls whether the scalar move instructions (`vmv.x.s`,
    `vmv.s.x`, `vfmv.f.s`, `vfmv.s.f`) raise an illegal instruction exception
    when `vstart` is non-zero. The default value of true introduces a backward-
    incompatible change compared to previous versions, but can be changed to
    preserve the earlier behaviour.
  - New option `extensions.V.reserved_behavior.vstart_out_of_bounds`
    (default `Vstart_Illegal`) controls how an out-of-bounds `vstart`
    (`vstart` >= VLMAX, i.e. one greater than the largest element index
    for the current `vtype`) is handled. This applies to all vector
    instructions, including the vector crypto extensions. `Vstart_Illegal`
    raises an illegal instruction exception, `Vstart_Ignore` treats the
    instruction as a no-op that writes no elements. The model now enforces
    this bound by default, correctly accounting for fractional LMUL, which
    introduces a backward-incompatible change compared to previous versions.
  - The handling of attempts to set an unsupported or reserved `vtype`
    can now be configured; see `extensions.V.reserved_behavior.illegal_vtype`.
  - The supported values for `mstatus.FS` and `mstatus.VS` can be
    configured; see `base.mstatus.fs_legal_values` and
    `base.mstatus.vs_legal_values`.
  - The supported pointer-masking lengths for the Pointer Masking
    extensions can be specified; see `extensions.{Ssnpm,Smnpm,Smmpm}`.

- Important issues addressed and bugs fixed:
  - https://github.com/riscv/sail-riscv/issues/1687 : Reserved overlaps of vector source register groups were not checked
  - https://github.com/riscv/sail-riscv/issues/1709 : Checks of `vill` for some vector instructions were missed
  - https://github.com/riscv/sail-riscv/issues/1711 : A reserved instruction encoding was decoded as `add.uw`.

- Other notes:
  - The HTIF failure exit code is now printed in hex as well as decimal.
  - The test suite has been updated to the latest release (2026-05-29) from sail-riscv-tests.

# Release notes for version 0.11

- Updates to the [configuration file](../config/config.json.in):
  - PMAs now have additional attributes (see `memory.regions`):
    - `mem_type` for the type of memory covered by the region,
      which can be either `MainMemory` or `IOMemory`.
    - `atomic_support` for the level of atomicity supported in the
      memory region.
    - `supports_pte_read` and `supports_pte_write` for whether the region
      supports the hardware read and write of page table entries respectively.
  - Writable bits of the `scounteren` CSR can now be specified;
    see `base.scounteren_writable_bits`.
  - The behavior when reserved modes are written to the `mtvec` and
    `stvec` CSRs can now be specified; see `base.reserved_behavior.xtvec_mode`.
  - The time limit that wait instructions (e.g. WFI, WRS.NTO, WRS.STO)
    can wait for is now configurable; see `platform.max_time_to_wait`
    (see also https://github.com/riscv/sail-riscv/issues/1564). The
    default setting for `platform.wfi_is_nop` was also changed from
    `true` to `false`.
  - The `dirty_update` attribute of `memory.translation` has been removed,
    since the behavior that attribute configured can now be modeled
    using the Svadu and Svade extensions. When neither of these extensions
    are configured as supported, the model defaults to a hardware update of
    the PTE.
  - The global (i.e. before address translation) handling of
    misaligned accesses can be configured in a more fine-grained way:
    the handling of AMOs, LR/SC and scalar and vector load/stores can
    be individually specified. Misaligned AMOs and LR/SC now both
    raise access faults by default; this is a change from the previous
    default, which raised a misaligned exception, and now matches the
    more common behavior. See `memory.misaligned.exceptions`, which
    replaces `memory.misaligned.supported`.
  - The fine-grained handling of misaligned accesses can also be
    similarly specified in a PMA. See the
    `attributes.misaligned_exceptions` field of each region under
    `memory.regions`; `attributes.misaligned_exceptions` replaces the
    earlier `attributes.misaligned_fault` property.
  - A new `platform.reservation.require_exact_reservation_addr` parameter controls
    whether Store-Conditional instructions are required to provide the
    same address as the matching Load-Reserve in order to succeed.
    This defaults to `false` to match earlier behavior, but can be set
    to `true` to match some implementations such as Spike. The earlier
    `platform.reservation_set_size_exp` parameter has moved to
    `platform.reservation.reservation_set_size_exp`.
  - A new `platform.simple_interrupt_generator.base` parameter specifies
    the memory location of the simple interrupt generator; see below for
    more on this device.

- The following extensions have been added:
  - Ziccamoa
  - Ziccamoc
  - Ziccif
  - Zicclsm
  - Ziccrse
  - Zicfiss
  - Ssccptr
  - Sscounterenw
  - Svade
  - Svadu
  - Svnapot
  - Svpbmt
  - Svvptc

- D, A, U and other bits that are reserved in non-leaf PTEs now raise a page-fault exception.
  This is a backwards incompatible change, and is required since version 1.12 (also known as version 20211203)
  of the privileged specification.

- The emulator tries to detect some potentially infinite trap loops using
  the difference between the traps generated and `xret` instructions
  executed by the hart. If such a potential loop is detected, the
  emulator exits with an error. This detection is enabled by default,
  and a command line option has been added to disable it (see below).

- The command line interface has been updated:
  - A `--rv32` option has been added to use a default RV32
    configuration. This allows emulating RV32 binaries without needing
    to point to a specific RV32 configuration file. This option cannot
    be used with the `--config` option.
  - A new `--trace-tlb` option has been added to enable TLB specific trace output.
  - The previous `--trace-all` option has been renamed to `--trace`.
    `--trace` now enables all trace output except TLB and page table walker (PTW) traces.
  - A `--disable-trap-loop-detection` option has been added to disable
    the default detection of trap loops.

- A Mac ARM binary release is now available.

- Performance improvements:
  - https://github.com/riscv/sail-riscv/pull/1643 : Superpage TLB entries
    were inserted at the wrong index, causing a full page table walk on every
    access within a superpage. This has been fixed, with significant performance
    improvements for superpage-heavy workloads (e.g. Linux boot time reduced
    by ~71%).

- Testing in CI now includes the ACT4 test suite from `riscv/riscv-arch-test`.

- Important issues addressed and bugs fixed:
  - https://github.com/riscv/sail-riscv/issues/1553 : Sail exceptions were not usefully shown in the execution trace
  - https://github.com/riscv/sail-riscv/issues/1560 : Updates to `mip` were not captured in the trace file
  - https://github.com/riscv/sail-riscv/issues/1574 : Misaligned store-conditionals didn't raise a misaligned address exception

- A [Simple Interrupt Generator](../doc/SimpleInterruptGenerator.md) MMIO device has been added for testing purposes. This allows generating external and software interrupts that cannot be directly generated from within the hart.

# Release notes for version 0.10

- The highlight of this release is the switch to using the C++ backend
  of the Sail compiler. The generated model for the hart is wrapped in
  a C++ `class`, which opens up the possibility of instantiating
  multiple harts to simulate multicore platforms (though this is not
  yet implemented).

- A `--config-override` cli option has been added to specify one or more
  additional JSON configuration files that override the corresponding fields
  in a configuration.

- Updates to the [configuration file](../config/config.json.in):
  - New configuration parameters to control reserved behavior have
    been added. See the `reserved_behavior` section for details. More
    such options will continue to be added in subsequent releases.

  - Read-only-zero PMP entries can now be configured; see
    `memory.pmp.usable_count` (see https://github.com/riscv/sail-riscv/issues/1111).

  - The size of the reservation set for Zalrsc atomics can now be
    specified; see `platform.reservation_set_size_exp`.

  - Page faults can now also be configured to set `xtval` registers,
    and `breakpoint` has been disambiguated into `hardware_breakpoint`
    and `software_breakpoint`; see `base.xtval_non_zero`.

  - Explicit configuration for the Zdinx extension was added; see `extensions.Zdinx`.
    Previously, Zdinx was implicitly configured by the Zfinx extension.

- The following extensions have been added:
  - Za64rs, Za128rs
  - Zic64b
  - Sstvala
  - Sstvecd
  - Ssu64xl
  - Smstateen, Sstateen
  - Ssqosid

- The following unratified extensions have been added:
  - Zibi
  - Zvabd

- Command-line options for finer-grained execution tracing have been
  added. Use the `--help` option for details.

- Weekly binary releases are now available for more up-to-date builds
  of the model.

- The model now requires the Sail 0.20.1 compiler version.

- Testing in CI has been updated to the latest `riscv-tests` and
  `riscv-vector-tests`, and the OS boot test now uses Linux 6.18.2 and
  OpenSBI v1.8.1.

- Important issues addressed and bugs fixed:
  - https://github.com/riscv/sail-riscv/issues/1014 : reserved fences were treated as illegal instructions
  - https://github.com/riscv/sail-riscv/issues/1239 : missed PMA access control checks for failing store-conditionals
  - https://github.com/riscv/sail-riscv/issues/1434 : missing write to `rd` for some cases of `vset{i}vl{i}`
  - https://github.com/riscv/sail-riscv/issues/1455 : missing source-destination overlap checks for vector instructions
  - https://github.com/riscv/sail-riscv/issues/1527 : incorrect NaN result from `fcvt.s.bf16` for improperly NaN-boxed inputs

# Release notes for version 0.9

- Support for the RV32E and RV64E base ISAs has been added. These
  are enabled by setting `base.E` to `true` in `config/rv32d.json`
  and `config/rv64d.json` respectively. Dynamic switching between
  the 'E' and 'I' base ISAs is not supported.

- The following extensions have been added:
  - Zvfbfwma
  - Zvfbfmin
  - Zfbfmin
  - Zicbop
  - Zicfilp
  - Zihintntl
  - Zihintpause
  - Zve32x, Zve32f, Zve64x, Zve64f, and Zve64d
  - Zvl32b, Zvl64b, Zvl128b, Zvl256b, Zvl512b, and Zvl1024b
  - Zvfh and Zvfhmin
  - Svrsw60t59b

- Support for specifying arbitrary memory regions and some basic
  static PMAs (Physical Memory Attributes) has been added.

- Switch to ELFIO for ELF parsing, and add symbolization in the
  instruction log output. Each instruction will print
  `<symbol>+<offset>` at the end of the line, e.g. `_start+4`.

- The documentation (in particular, the [Reading
  Guide](./ReadingGuide.md)) has been brought up to date. A new
  [document](./AddingExtensions.md) providing basic suggestions on
  adding an extension to the model has been added.

- A tarfile of the HTML-rendered Sail sources was added to the
  build and release artifacts.

- The JSON configuration used for execution by the C++ simulator is
  now validated against the expected JSON schema. The JSON schema for
  the configuration can be printed using the `--print-config-schema`
  option.

- Linux boot is now tested in CI.

- The model now requires the Sail 0.20 compiler version.

- The release now includes a binary for Linux Arm AArch64. This
  enables using the emulator on Apple Silicon Macs using a Linux
  Docker image.

  The release artifacts are now also attested.

# Release notes for the 0.8 release

This is a major release with some backwards-incompatible changes.

The highlights of the release are:

- A single executable binary for the various ISA versions (RV32/RV64)
  and floating-point extensions (F/D).

- The introduction of a JSON-based configuration system.

- The use of the Sail module system to provide a modular structure
  to the RISC-V model.

- Many new extensions, including complete coverage of the RVA23
  vector crypto extensions.

- The removal of obsolete in-tree ELF tests in favor of more recent
  upstream tests (currently from `riscv-software-src/riscv-tests` and
  `chipsalliance/riscv-vector-tests`) in a unified test repo; these
  upstream tests are now used in CI.

- The removal of obsolete in-tree images for OS boot in favor of build
  scripts for more recent Linux boot images.

## Single executable binary

Releases of previous versions of the model had two executable binaries
(`riscv_sim_rv32d` and `riscv_sim_rv64d`) to support the RV32 and RV64
ISAs respectively, that each integrated support for the F and D
extensions. This release provides a single binary (`sail_riscv_sim`)
that can be configured to implement either RV32 or RV64, and either
the F or D extensions.

## JSON-based configuration system

The configuration parameters for the model are now specified in a JSON
file. These parameters include `base.xlen` (which is set to `32` for
RV32 or `64` for RV64), various platform settings and flags to enable
each individual extension, and any parameters for these extensions.
Sample configurations are provided for RV32 (`config/rv32d.json`) and
RV64 (`config/rv64d.json`).

The `--config` option to `sail_riscv_sim` is used to specify the
configuration file. The default configuration can be printed using
`--print-default-config`. A configuration can be checked for validity
using `--validate-config`.

A JSON schema for the configuration is provided in
`sail_riscv_config_schema.json`.

Several CLI options that were used to specify configuration parameters
are no longer necessary and have been removed.

## Modular model structure

The Sail code in the RISC-V model is now specified in the
`model/riscv.sail_project` file using the module system support in the
Sail language. This project file groups related Sail files into Sail
modules and specifies the dependency structure of these modules.

## New extensions

The following extensions have been added since the 0.7 release:

Zacas, Zawrs, Zimop, Zcmop, Zhinxmin, Zvbc, Zvknha, Zvknhb, Zvksh,
Zvkned, Zvksed, Zvkg

With the latter extensions, the model now provides complete coverage of
the suite of vector extensions needed to pass the
`chipsalliance/riscv-vector-tests` testsuite.

## CLI changes

Backwards-incompatible changes have been made to the CLI. As mentioned
above, options for model configuration have been removed. In addition,
all short (single-character) options have been removed, and tracing
options have changed.

The help message has been improved and now mentions the supported
tracing options.

All tracing is now disabled by default. Each tracer (such as `instr`,
`mem`, `reg`, `platform`) has its own option to enable it. A
`--trace-all` option enables all tracers.

The simulator can now generate a device-tree (using
`--print-device-tree`) and ISA string (using `--print-isa-string`)
corresponding to the specified configuration.

A `--version` option prints the release version of the model.

A `--build-info` option prints more build information for the model.
This should be used when reporting issues in the model.

## Other changes

- The model now requires the Sail 0.19.1 compiler version.

- The Berkeley SoftFloat dependency has been updated to the latest
  upstream version.

# Release notes for version 0.7

This is the first binary release of the emulators, currently for Linux
x86_64 only. These are statically compiled on Rocky 8 with only glibc
2.17 (from 2012) as a dependency so they should run on most distros.

The tarball includes emulators for RV32D and RV64D. If you need RV32F
or RV64F you must still compile from source.

The JSON file is intended for use with asciidoctor-sail to allow
inclusion of Sail code snippets in documentation.

# Release notes for version 0.6

Currently we do not release binaries for the emulator (it is planned),
so if you are using the emulator we recommend you compile it from the
latest `master`.

This release exists to provide the JSON bundle, which can be used to
embed Sail code into [the ISA manual](https://github.com/riscv/riscv-isa-manual).
