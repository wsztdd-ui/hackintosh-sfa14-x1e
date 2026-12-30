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
- [x] **First real S2Idle round-trip (`xnu/0054`–`0056`, `0058`)**: `0058` ptrauth `fPCDFunctionOverride` fix restores `powerChangeDone()`/`IOCPUSleepKernel()`; Stage 1–3 PASS, Stage 4 guard-exit `tag=44` (bounded-wait follow-up), Stage 5 not run; real Stage 0 `max_s=5` ran **188 ms** and woke from `last_irq=173` (WCN7850 `msi0`); `iidr=0x71010070`, `owner=3 gen=1→4 err=0`, 180s later `owner=0 err=0`; Wi-Fi `en0` reconnected 0% loss, 12 CPUs, `SleepDisabled=1`, zero `.ips`; `0057` internal trace probe not released
- [x] **0026 default slot + webcam regression + slim ESP menu**: default `macos` promoted to 0026 (`macos` + `macos-0016-fallback` retained); 0026 camera regression passed (`PC Camera` UVC enumerated/active, `UVCAssistant` running); ESP `unixnu.toml` slimmed to 5+2 (`macos`, `macos-0016-fallback`, `macos-safe`, `macos-test`, `macos-test-sleep`, `exit`, `reset`; TOML `6a8476bf…`), payloads untouched
- [x] **Tooling & `SFA14Control` engineering debt (`sfa14-11-0025b-tooling`)**: `apply-patches.sh` SHA256 state manifest + `build/**/ArmCpu.cpp` scan + boot-args fallback, `diskutil -plist` APFS Data resolver, hardened postinstall scripts (strict GPU codesign gate, `TARGET=/` ownership guard), SFA14Control concurrent stdout/stderr drain + background serial snapshot refresh + `0021`–`0025a` sysctl panels + typed admin allowlist, `build.sh` preflight, MIT LICENSE/NOTICE + GitHub Actions CI
- [x] **Metal `0020` bundle (`e2472811…`)**: PR #106 + upstream `287888c` fixes + `#123` bicubic + PR `#75` YCbCr (`mtlFmt=543`) + PR `#159` X1-85 narrow-row copy; globally loaded by `WindowServer`
- [x] Keyboard / clickpad (`0001` + `0020` PR `#146`), NVMe APFS + iSC, Wi-Fi 5 GHz 11ax (`0017`–`0020`, `0023f`), Bluetooth A2DP (`0023g`), SMB & NFS (`0020`), CDSP MXC (`0018`)
- [x] Speakers + DMIC auto-start (`org.sfa14.audio.plist`), `coreaudiod` workgroup fix (`xnu/0014`)
- [x] USB-A multiport (`0004`–`0006`, `0024b`), USB-C bulk-IN quirk (`0017` `debug.x1e_usb_rx`), HDMI output on Acer DP2 (`0007`/`0009`/`0010`), internal webcam `1bcf:28c4` (`0008`–`0016`, `~31.8 fps`, `0` decode drops)
- [x] Stats → Sensors via AppleSMC keys (`0015a`); SFA14Control v1.2.0 (zh-CN); Realtek `3274:9003` macOS userspace fingerprint Match-on-Chip CLI prototype
- [x] `scripts/apply-patches.sh` applies all 41 KC patches (`0001`–`0026e`) + 9 XNU patches (`0012`/`0014`/`0051`–`0056`/`0058`) + 1 ath12k reference cleanly and idempotently from `c0d3d98` (`0057` internal probe not released)

## In Progress / Next

- [ ] **Dual-head residual: intermittent `SID: 0x0 buffer: 0 not found` log bursts** (bursty, ~1–2 lines/s average under external desktop; non-fatal — no GPU hang/preemption or external underrun after `0026d`/`0026e`; identify the empty-SID client surface with the `0026c` per-head diagnostic rings)
- [ ] **USB-C DP0 audio** (external monitor speakers/headphones over DP audio) — not implemented; current DP0 path is video-only
- [ ] **S2Idle 0027B deep-sleep**: add bounded HPPIR1 wait for Stage 4 `tag=44`; evaluate upstream PR #196 (WCN7850 MHI M3) + PR #95 (mask INTID 173) to stop the 188ms early wake and reach long S2Idle; live-test shutdown/restart `systemWillShutdown()` driver ACK
- [ ] **PCIe ASPM Stage 1 (Wi-Fi WCN7850 only)**: opt-in L1 enablement with full register snapshot/rollback (`L1ExitLat<=64us`); keep Kingston `OM8PGP4` (`L1ExitLat=unlimited`) off by default
- [ ] **USB IRQ Phase 2 (`usb-host2` 1-interrupter)**: evaluate a software virtual interrupter ring for `0x0A400000` as a separate task. Upstream PR `#185` is UVC webcam (reference only; our `0008`–`0016` camera already verified in the 0026 regression) and MEDION `0003` is a parallel camera virtualizer (skipped; not USB IRQ)
- [ ] **Promote verified 0027 S2Idle (after 0027B long sleep + shutdown ACK) into daily/default slots if desired; keep 0016 fallback**. Default `macos` is already 0026 (120 Hz + HP + Ext + Tier-A/B + 0026 fixes); `x1e-sleep=1` remains off on daily slots until 0027B lands
- [ ] **Headset-mic userspace TCC capture test** (hardware DMA path already verified `peak=1215`; confirm in a local Terminal/GUI app with mic permission) and **fingerprint CLI wrong-finger status byte / PAM evaluation**

## Known Hardware / Platform Limits

- `x1e_memlat`: Acer CPUCP SCMI firmware returns `NOT_SUPPORTED (-1)` for vendor `SET_PARAM 18` (mainline Linux does not use this vendor protocol either)
- Internal panel HDR: BOE `0x0a92` is an 8-bit 300-nit sRGB IPS panel
- Native SEP Touch ID & EL2 hardware virtualization (`kern.hv_support`): architectural limits on Snapdragon X Elite
- `GPIO71` is `qup-spi17-cs-state` (SPI17 CS), not a hall/lid GPIO; the lid switch uses `GPIO92` only
- `INTID 173` is WCN7850 PCIe `pcie@1c08000` `msi0` (SPI 141 + 32); this is the 188ms Stage 0 wake source for 0027B
- USB-A `@03100000` currently retries 5–8 enumeration failures at boot before succeeding; tracked separately
