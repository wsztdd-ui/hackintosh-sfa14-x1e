# Tasks — Acer `SFA14-11` (`BK-A14`)

Based on [sqlsec/Snapdragon-Hackintosh](https://github.com/sqlsec/Snapdragon-Hackintosh) (`c0d3d98`).
Status as of **2026-12-29**; detailed verification logs and hashes: [docs/PATCHES.md](docs/PATCHES.md).

## Completed

- [x] Hardware / ACPI inventory; GPT, ESP, and boot-menu backups (Linux `/root/sfa14-backup/`)
- [x] Dual-boot: Ubuntu 26.04 (rescue + build, kernel `7.0.0-56-generic`) + macOS 27.3 (`26C62`) on internal NVMe; GRUB menu + UniXNU
- [x] Build chain on Ubuntu (`llvm-21`, KDK 25F84, XNU 12377.121.6 + patches, `KC_ONLY=1` ~30 s)
- [x] **Native 120 Hz internal display** (`BOE0a92` `2560×1600 @ 120.00 Hz`, `0018`–`0019`, persistent via `x1e-dpu-90hz=2` + WindowServer plist, hot-switch `60↔120 Hz`, `0` underruns)
- [x] **DPU zero-copy `flip=2`** verified at `2560×1600 @ 120 Hz` (`1317` flips, `0` fallbacks, `0` underruns, smooth hardware cursor across center seam)
- [x] **SFA14-11 exclusive SoC 3-profile thermal scheduler (`0021`)**: `debug.x1e_power_profile` (`0` Quiet `2.19 GHz` / `1` Balanced `3.21 GHz` / `2` Performance `3.42 GHz`, `75/82/88°C` ramp, zero EC writes; everyday `51–58.5°C` & `0 RPM` fan)
- [x] **Acer EC protocol decoded offline**: `I2C6 @ 0x76` (`FC20`/`FC23`/`FC24`/`FC28`) decoded via DSDT + Ghidra RE of `qcpep8380.sys` (kept read-only until readback/reset safety is proven)
- [x] **Metal `0020` bundle (`e2472811…`)**: PR #106 + upstream `287888c` fixes + `#123` bicubic + **PR #75 YCbCr (`mtlFmt=543`)** + **PR #159 X1-85 narrow-row copy**; globally loaded by `WindowServer`, all probes PASS, Weather & HEIC/Preview OK
- [x] Keyboard / clickpad (`0001` + `0020` PR `#146` double-click pause fix), NVMe APFS + iSC
- [x] Wi-Fi 5 GHz 11ax (`0017`–`0020`: scan-cache notify, `en0` LQM, auto-join `#162`, 26C62 IOCTL allowlist `#176` `strict-set=1`, 5 GHz coverage `#158`), Bluetooth A2DP (`x1e-bluetool`)
- [x] SMB & NFS filesystems (`0020` / PR `#152`), CDSP MXC (`0018`), XNU `0014`/`0046`/`0047`/`0049`/`0050`
- [x] Speakers + DMIC auto-start (`org.sfa14.audio.plist`), `coreaudiod` workgroup fix (`xnu/0014`)
- [x] USB-A multiport (`0004`–`0006`, `0020` verified `0x0A400000` `PKTCNTSEL=0`), USB-C bulk-IN quirk (`0017` `debug.x1e_usb_rx`)
- [x] HDMI output on Acer's DP2 path (`0007`, `0009`, `0010`; `sfa14-hdmi on`, `2560×1440@75 Hz` aspect-fit mirror)
- [x] Internal webcam `1bcf:28c4` in Photo Booth (`0008`–`0016`; `~31.8 fps`, `0` decode drops)
- [x] Stats → Sensors via AppleSMC keys (`0015a`); SFA14Control v1.2.0 (zh-CN); X1ERoundedCorners upgraded
- [x] **Realtek `3274:9003` macOS userspace fingerprint CLI**: live Match-on-Chip verify passed on slot 0 (enrolled finger `rc=0`, wrong finger rejected `rc=1`); diagnostic PAM module compiled (password-only)
- [x] **WCD9385 3.5mm headphone R&D**: AudioReach topology (`MM1 SG 0x4001 → RX_CODEC_DMA_RX_0 SG 0x4007`) and active-playing register diff (21 WCD9385 + 15 RX-Macro) decoded; `0020A` passive `debug.x1e_hp_jack` merged; `0022` offline Stage 1 jack-detection owner & Stage 2 playback state machine unit-tested
- [x] **S2Idle hardware wake map & 4-stage bisection patch (`0051`)**: Lid GPIO92, Kbd GPIO67, Tpad GPIO3, PMIC pwrkey mapped; initial 5 s test root-caused (primary suspect: BSP virtual timer PPI 27 vs `WFI`); `0051` ready for `0022`
- [x] **`-v vc-text=1` boot-garble root cause & `0003`/`0004` guard**: identified early `initDpuVsync` 1360→2560 switch vs fixed `vc` console geometry; documented `-v vc-text=1` hard dependency in XNU `0004`
- [x] `scripts/apply-patches.sh` applies `0001`–`0021` cleanly and idempotently from `c0d3d98`

## In Progress / Next (`0022` Roadmap)

- [ ] **USB-C DP0 (`SKY 28U1` 4K) link training**: `0021` unlocked TPS1 ready (`MAINLINK_READY` bit3); `0021b` showed 1-byte `0x202` reads also receive `NACK_DEFER` during TPS1 — live step-by-step bisect underway to separate `STATE_CTRL=1`, DPCD `0x102=0x21`, LTTPR (`0xF0000`), and timing
- [ ] **Restore `-v vc-text=1` on `macos-test-flip` + fix `-v` boot garble in code**: defer `XnuDisplay` native `2560×1600` VIG switch until first swap (keeping `fDpuBootStride=0x2800`)
- [ ] **Measure true 120 fps compositing cadence**: capture `debug.x1e_vbl_log` during 60 Hz vs 120 Hz animation (Ghidra audit completed for `ca-free-wakeup`)
- [ ] **3.5mm Headphone (`WCD9385`) Stage 1 live test (`0022`)**: wire opt-in `debug.x1e_hp_ctrl=1` jack detection first, then Stage 2 muted/low-gain playback
- [ ] **S2Idle 4-stage bisection (`0022`, full XNU rebuild)**: isolate PreSleep callbacks → secondary park → 100 ms poll → WFI + PPI 27 in a dedicated diagnostic boot slot
- [ ] **Fingerprint CLI wrong-finger status byte & PAM evaluation** (`ACCEPT`/`IDENTIFY` status logging before considering opt-in unlock)
- [ ] **Promote verified `0021b`/`0022` (`120 Hz + flip=2 + thermal`)** to default `macos` slot (currently still verified `0016`) once approved
- [ ] **Upstream tracking**: Apple ID / iCloud PRs `#172`/`#173` (hold until upstream merge + isolated NVMe persistence test); `MTLBinaryArchive` full serialization (Ghidra confirmed `MTLAssetUpgraderD` also requires `targetDeviceArchitecture` + dynamic library recompile — keep disabled for now); `RTL9210B-CG` USB3 enclosure enumeration check

## Known Hardware / Platform Limits

- `x1e_memlat`: Acer CPUCP SCMI firmware returns `NOT_SUPPORTED (-1)` for vendor `SET_PARAM 18` (mainline Linux does not use this vendor protocol either)
- Internal panel HDR: BOE `0x0a92` is an 8-bit 300-nit sRGB IPS panel
- Native SEP Touch ID & EL2 hardware virtualization (`kern.hv_support`): architectural limits on Snapdragon X Elite
