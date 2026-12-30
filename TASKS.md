# Tasks — Acer `SFA14-11` (`BK-A14`)

Based on [sqlsec/Snapdragon-Hackintosh](https://github.com/sqlsec/Snapdragon-Hackintosh) (`c0d3d98`).
Status as of **2026-12-30**; detailed verification logs and hashes: [docs/PATCHES.md](docs/PATCHES.md).

## Completed

- [x] Hardware / ACPI inventory; GPT, ESP, and boot-menu backups (Linux `/root/sfa14-backup/`)
- [x] Dual-boot: Ubuntu 26.04 (rescue + build, kernel `7.0.0-56-generic`) + macOS 27.3 (`26C62`) on internal NVMe; GRUB menu + UniXNU
- [x] Build chain on Ubuntu (`llvm-21`, KDK 25F84, XNU 12377.121.6 + patches, `KC_ONLY=1` ~30 s)
- [x] **Native 120 Hz internal display** (`BOE0a92` `2560×1600 @ 120.00 Hz`, `0018`–`0019`, persistent via `x1e-dpu-90hz=2` + WindowServer plist, hot-switch `60↔120 Hz`, `0` underruns)
- [x] **DPU zero-copy `flip=2`** verified at `2560×1600 @ 120 Hz` (`0` fallbacks, `0` underruns, smooth hardware cursor across center seam)
- [x] **100% pure jet-black `-v vc-text=1` boot** (`0022b` + `0023b` + XNU `0053`): zero UEFI blue blocks and zero secondary-CPU yellow/orange bars while retaining `-v vc-text=1`
- [x] **SFA14-11 exclusive SoC 3-profile thermal scheduler (`0021`) + Tier-A/B power savings (`0023d`–`0023g`, `0024a`–`0024b`)**: `debug.x1e_power_profile` (`0/1/2`, `51–58.5°C` & `0 RPM` everyday), IOMFB YUV cleanup, NVMe incremental klog + APST (`states=2`), WCN7850 Wi-Fi station PS, `debug.x1e_saver` battery/load clock saver auto-toggling NVMe APST + Wi-Fi PS, and USB-C xHCI interrupt-driven mode (`usb-host1` INTID 387)
- [x] **3.5mm Headphone Jack (`WCD9385`, `0023a` + HAL v2.1 `d628094a…`)**: live-verified headphone playback, video playback, 4× clean hot-plug/unplug cycles (`bad=0/err=0/misses=0`), automatic CoreAudio switching, and headset-mic hardware DMA capture (`peak=1215`)
- [x] **USB-C DP0 LTTPR mirror + warm-reboot recovery (`0022a`, `0023c`, `0024d`–`0024f`)**: `PS8830` transparent-mode LTTPR link training (`HBR1 2.7G×4` & `HBR2 5.4G×4`) verified on `SKY 28U1`; `0024d` live-clock `DP_SW_RESET` live-verified clearing warm-reboot `MAINLINK_READY=0x8001` residual; `0024e` `parkD` live-verified clean port release with zero AHB hangs
- [x] **PCIe ASPM Stage 0 pure read-only telemetry (`0025a`)**: `debug.x1e_nvme_aspm_ro` / `debug.x1e_wifi_aspm_ro` verified (`wrCnt=0`, writes rejected `EPERM`); confirmed NVMe EP `L1ExitLat=unlimited` (keep off by default) and Wi-Fi EP `L1ExitLat<=64us`
- [x] **Independent dual-screen extended display live-verified (`0026d` + `0026e`, `x1e-ext=1`)**: `SKY 28U1` `2560×1440@60` (`vig=1`) alongside the 120 Hz internal panel — `0026d` `debug.x1e_ext_cursor_park=1` parks the external cursor on `DMA_1` (`CTL_1 fc=80002`) eliminating white flash; `0026e` `dpuClearStaleExternalCtls` found stale `CTL_4` (`stale=0x10`) and removed the UEFI `640×366` black block; live `X1EExternalUnderrun=No`, `Skips=0`, `WindowServer` ~1.3% CPU, 56.1°C, no GPU hang/new `.ips`; visual confirmation: black block gone, zero white flash on mouse move & window drag
- [x] **`0026a`–`0026c` fixes**: PS8830 `0x85` + swing error propagation + EDID panel-cap `1600` (`0026a`; live `ps8830 ... target=01.85.00 after=01.85.00`, `off→on→off` hot-plug retrain PASS); power-profile cooling deadlock + AC-edge detection + immediate `tmCap` sync (`0026b`; live `tmCap` 8/10/11 immediate, 21 s AC steady); opt-in dual-head diagnostic rings (`0026c`; ordinary slots allocate nothing)
- [x] **Tooling & `SFA14Control` engineering debt (`sfa14-11-0025b-tooling`)**: `apply-patches.sh` SHA256 state manifest + `build/**/ArmCpu.cpp` scan + boot-args fallback, `diskutil -plist` APFS Data resolver, hardened postinstall scripts (strict GPU codesign gate, `TARGET=/` ownership guard), SFA14Control concurrent stdout/stderr drain + background serial snapshot refresh + `0021`–`0025a` sysctl panels + typed admin allowlist, `build.sh` preflight, MIT LICENSE/NOTICE + GitHub Actions CI
- [x] **Metal `0020` bundle (`e2472811…`)**: PR #106 + upstream `287888c` fixes + `#123` bicubic + PR `#75` YCbCr (`mtlFmt=543`) + PR `#159` X1-85 narrow-row copy; globally loaded by `WindowServer`
- [x] Keyboard / clickpad (`0001` + `0020` PR `#146`), NVMe APFS + iSC, Wi-Fi 5 GHz 11ax (`0017`–`0020`, `0023f`), Bluetooth A2DP (`0023g`), SMB & NFS (`0020`), CDSP MXC (`0018`)
- [x] Speakers + DMIC auto-start (`org.sfa14.audio.plist`), `coreaudiod` workgroup fix (`xnu/0014`)
- [x] USB-A multiport (`0004`–`0006`, `0024b`), USB-C bulk-IN quirk (`0017` `debug.x1e_usb_rx`), HDMI output on Acer DP2 (`0007`/`0009`/`0010`), internal webcam `1bcf:28c4` (`0008`–`0016`, `~31.8 fps`, `0` decode drops)
- [x] Stats → Sensors via AppleSMC keys (`0015a`); SFA14Control v1.2.0 (zh-CN); Realtek `3274:9003` macOS userspace fingerprint Match-on-Chip CLI prototype
- [x] `scripts/apply-patches.sh` applies all 41 KC patches (`0001`–`0026e`) + 5 XNU patches (`0012`/`0014`/`0051`–`0053`) cleanly and idempotently from `c0d3d98`

## In Progress / Next

- [ ] **Dual-head residual: intermittent `SID: 0x0 buffer: 0 not found` log bursts** (bursty, ~1–2 lines/s average under external desktop; non-fatal — no GPU hang/preemption or external underrun after `0026d`/`0026e`; identify the empty-SID client surface with the `0026c` per-head diagnostic rings)
- [ ] **USB-C DP0 audio** (external monitor speakers/headphones over DP audio) — not implemented; current DP0 path is video-only
- [ ] **S2Idle attended bisection (`macos-test-sleep`, `xnu/0052`)**: run runtime Stage 1 → 5 (`machdep.x1e_sleep_stage`) and evaluate upstream `iicto/Snapdragon-Hackintosh` deep-sleep (`~1.37 W` / `pd_mode=4` / `PSCI_CPU_SUSPEND` / GWDT / DWC iMSI wake-storm fixes)
- [ ] **PCIe ASPM Stage 1 (Wi-Fi WCN7850 only)**: opt-in L1 enablement with full register snapshot/rollback (`L1ExitLat<=64us`); keep Kingston `OM8PGP4` (`L1ExitLat=unlimited`) off by default
- [ ] **USB IRQ Phase 2 (`usb-host2` 1-interrupter)**: evaluate MEDION `0003` / upstream PR `#185` software virtual interrupter ring for `0x0A400000`
- [ ] **Promote verified daily-driver build (`120 Hz + flip=2 + thermal + WCD9385 + Tier-A/B + 0026a/b`, with or without `x1e-ext=1` per user choice)** to default `macos` slot (currently still verified `0016`, untouched pending approval)
- [ ] **Headset-mic userspace TCC capture test** (hardware DMA path already verified `peak=1215`; confirm in a local Terminal/GUI app with mic permission) and **fingerprint CLI wrong-finger status byte / PAM evaluation**

## Known Hardware / Platform Limits

- `x1e_memlat`: Acer CPUCP SCMI firmware returns `NOT_SUPPORTED (-1)` for vendor `SET_PARAM 18` (mainline Linux does not use this vendor protocol either)
- Internal panel HDR: BOE `0x0a92` is an 8-bit 300-nit sRGB IPS panel
- Native SEP Touch ID & EL2 hardware virtualization (`kern.hv_support`): architectural limits on Snapdragon X Elite
