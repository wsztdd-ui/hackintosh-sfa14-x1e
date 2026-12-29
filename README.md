# hackintosh-sfa14-x1e

**English** | [简体中文](README.zh-CN.md)

Dedicated porting repository for running **native bare-metal macOS 27.3 (`26C62`)** on the **Acer Swift 14 AI (`SFA14-11`, `QX326 gen4`)** powered by **Qualcomm Snapdragon X Elite (`X1E-78-100`, 32 GB)**.

Built as a clean, reproducible patchset and tooling layer on top of **[sqlsec/Snapdragon-Hackintosh](https://github.com/sqlsec/Snapdragon-Hackintosh)** (tested against base commit `c0d3d9870e02ab16f64d8cd9a497426002b2ec89`).

> [!WARNING]
> **Experimental software.** Never commit `config/machine.env`, serial/MLB/ECID values, device MAC/UUIDs, or OEM firmware binaries. Always deploy with `--no-bootnext`, keep Linux/GRUB recovery intact, and **never write to the ESP from inside macOS**.

> [!IMPORTANT]
> **Boot-args requirement (`-v vc-text=1`):** Do **not** remove both `-v` and `vc-text=1` from `unixnu.toml`. Upstream XNU `0003`/`0004` only sets `x1e_console_ready = true` when the text console is enabled; removing both leaves `x1e_is_early_boot()` permanently true and causes the early crash screen (`0xE5...`) to intercept the first normal kernel page fault.

---

## Highlights (through Patch `0021b` & Metal `0020`, 2026-12-29)

- **Native 120 Hz Internal Display (`0018`–`0019`)**: Real hardware timing captured from the Acer BOE `0x0a92` (`NE140QDM-NX2`) panel (`2560×1600 @ 120.00 Hz`, `538.56 MHz` pixel clock, persistent across reboots with `x1e-dpu-90hz=2`, live `60↔120 Hz` hot-switch with `0` underruns).
- **DPU Zero-Copy `flip=2` Verified (`0021`)**: Native `2560×1600 @ 120 Hz` with hardware zero-copy scanout (`1317` flips, `0` fallbacks, `0` underruns, smooth hardware cursor across the dual-VIG center seam).
- **SFA14-11 Exclusive SoC 3-Profile Thermal Scheduler (`0021`)**: `debug.x1e_power_profile` (`0` Quiet `2.19 GHz` / `1` Balanced `3.21 GHz` / `2` Performance `3.42 GHz`, AC/battery aware, `75/82/88°C` smooth thermal ramp, zero EC writes) — drops everyday temps from `67–80°C` to **`51–58.5°C` with the fan completely stopped (`0 RPM`)**.
- **Metal `0020` Bundle (`e2472811…`)**: PR #106 + upstream `287888c` fixes + `#123` bicubic + **PR #75 YCbCr (`mtlFmt=543`)** + **PR #159 X1-85 narrow-row copy**; globally mapped by `WindowServer` with 0 crashes and all probes passing.
- **Daily-Driver Essentials Working**: 5 GHz Wi-Fi 6/7 (`#162`/`#176`/`#158`), Bluetooth A2DP, 4× WSA8845 speakers + DMIC (`os_workgroup_interval` fixed), 1080p internal webcam (`~31.8 fps`), native HDMI (`DP2`), SMB & NFS (`#152`), trackpad double-click pause fix (`#146`), AppleSMC sensors for Stats, and a macOS userspace Match-on-Chip fingerprint CLI prototype (`Realtek 3274:9003`, live match verified).

---

## Hardware Support Matrix (`Acer Swift 14 AI` / `SFA14-11` Chinese SKU)

Physical external ports on this board: **`1× USB-C (0x0A600000)` + `2× USB-A (0x0A400000)` + `1× HDMI (DP2)` + `1× 3.5mm Audio Jack (WCD9385)`** (no second USB-C port).

| Feature / Subsystem | Hardware | Status | Notes / Tracking |
| :--- | :--- | :--- | :--- |
| **macOS Boot & CPU** | Snapdragon X Elite `X1E-78-100` (12-core Oryon, 32 GB) | **Working** | Native macOS 27.3 (`26C62`), `ArmCpu::start()` IRQ fix (`0002`), XNU `0014`/`0046`/`0047`/`0049`/`0050` |
| **SoC Thermal & Power Profiles** | X1E cpufreq + GMU DCVS + `x1e_tsens` + Acer EC (read-only) | **Working** | Patch `0021`: `debug.x1e_power_profile` (`0` Quiet `2.19 GHz`, `1` Balanced `3.21 GHz`, `2` Perf `3.42 GHz`); everyday `51–58.5°C` / `0 RPM` fan. Acer EC protocol (`I2C6 @ 0x76`: `FC20/FC23/FC24/FC28`) decoded via DSDT + Ghidra RE of `qcpep8380.sys`, kept read-only for safety |
| **GPU & Metal** | Adreno X1-85 (`3d00000.gpu`, Acer `qcdxkmsuc8380.mbn`) | **Working** | `NativeAdrenoMetalV2.bundle` (`0020`, exe SHA256 `e2472811…`: PR #106 + `287888c` fixes + `#123` bicubic + PR `#75` YCbCr + PR `#159` narrow-row copy) globally loaded by `WindowServer`; Weather, HEIC/Preview, all probes PASS; `MTLAssetUpgraderD` kept disabled |
| **Internal Display & Backlight** | BOE `0x0a92` (`NE140QDM-NX2`) `2560×1600 @ 120 Hz` 8-bit sRGB IPS LCD, PMIC LPG PWM ch3 (`gpio8`) | **Working (120 Hz + `flip=2`)** | Native 1:1 `2560×1600 @ 120.00 Hz` (`0018`–`0019`, `x1e-dpu-90hz=2`, persistent in `com.apple.windowserver.displays.plist`, hot-switch `60↔120 Hz`, `0` underruns) + DPU zero-copy `flip=2` (`1317` flips / `0` fallbacks). Note: 8-bit 300-nit panel (no internal HDR) |
| **NVMe Storage** | Kingston `OM8PGP4` (`2646:501b`, `pcie@1bf8000`) | **Working** | Native APFS container + `iSC`; dual-boot Ubuntu 26.04 (build/rescue) + macOS 27.3 (`26C62`) |
| **Keyboard & Trackpad** | `i2c@b80000` KB `0x3a` / Clickpad `0x2c` | **Working** | Clickpad button fix (`0001`) + accidental double-click pause fix (`0020` / PR `#146`) |
| **Wi-Fi** | Qualcomm WCN7850 (`pcie@1c08000`) | **Working** | `x1e-wpa_supplicant` (`en0`), 5 GHz 11ax; `0017`–`0020` add scan-cache notify, `en0` LQM for `apsd`, auto-join (`#162`), 26C62 IOCTL allowlist (`#176`, `strict-set=1`), 5 GHz scan coverage (`#158`) |
| **Bluetooth** | Qualcomm WCN7850 (`serial@a98000`) | **Working** | `x1e-bluetool` + `com.apple.bluetoothd`, persists across reboot, A2DP audio verified |
| **Internal Speakers & DMIC** | 4× WSA8845 (`swr0`/`swr2`) + VA DMIC0/1 | **Working** | Auto-started via `org.sfa14.audio.plist`; `os_workgroup_interval` fix (`xnu/0014`) eliminates `coreaudiod` workgroup errors (`st=70 err=0`) |
| **SMB / NFS Filesystems** | Kernel fileset (`smbfs`, `nfs`) | **Working** | Patch `0020` (PR `#152`): `nfs` loaded at boot, `smbfs` loads cleanly (`kmutil load`) |
| **SMC / Sensors** | PMIC + `x1e_tsens` + EC fan | **Working** | Patch `0015a`: `#KEY` + cmd 8 enumeration, temperature & fan RPM keys exposed to Stats |
| **Battery & Charge Limit** | PMIC GLINK battery + `debug.x1e_batt_limit` | **Working** | Signed rate decoding & stale-time invalidation (`0017`); runtime limit via `debug.x1e_batt_limit` / `SFA14 Control` |
| **USB-A Ports (×2)** | `usb_mp` (`0x0A400000`, Genesys `05e3:0610` + `05e3:0626` hubs) | **Working** | Bus map (`0004`), U3 suspend (`0005`), hub resume (`0006`), RO `PKTCNTSEL` verification (`0020`: already `0`) |
| **HDMI Output** | `mdss_dp2` → Acer DP2 HDMI, `GPIO126` HPD, RTD2171 bridge | **Working** | Patches `0007`/`0009`/`0010`: native HBR2 (`sfa14-hdmi on`, `2560×1440@75 Hz` aspect-fit mirror, `VIG_2+VIG_3` dual fetch) |
| **Internal Webcam** | Sunplus UVC `1bcf:28c4` on `usb_2` (`0x0A200000`, 1-interrupter) | **Working** | Patches `0008`–`0016` (virtual 3-interrupter xHCI + isoch workloop signal); Photo Booth 1080p MJPEG `~31.8 fps`, `0` decode drops |
| **USB-C Port (`DP0` External Display & USB 3.x)** | `usb_1_ss0` (`0x0A600000`) + Parade `PS8830` retimer (`i2c3@0x08`) | **WIP (Active)** | `0017` USB bulk-IN quirk (`debug.x1e_usb_rx`). DP0: `auxReady` guard (`0019`), `DP_PHY_CTRL` reset ordering (`0020`) restored EDID/DPCD (`SKY 28U1 4K`); `0021` QMP PHY0 BCR reset broke `MAINLINK_READY=0x8001` deadlock (TPS1 ready now sets); `0021b` confirmed `0x202 NACK_DEFER` occurs even on 1-byte reads during TPS1 — live step-by-step bisect underway |
| **Fingerprint Reader** | Realtek USB 2.0 MoC (`3274:9003`) | **Prototype (CLI)** | Enumerates on macOS; userspace `libusb` Match-on-Chip CLI verified live slot 0 match (`rc=0`) and wrong-finger rejection (`rc=1`); diagnostic PAM module built (password-only pending error-code audit). Native SEP Touch ID is impossible on Snapdragon |
| **3.5mm Headphone Jack** | Qualcomm `WCD9385` (`swr1` RX `0x06AD0000` / `swr2` TX `0x06D30000`) | **WIP (0022 Ready)** | AudioReach topology (`MM1 SG 0x4001 → RX_CODEC_DMA_RX_0 SG 0x4007`) & active playing register diff (21 WCD9385 + 15 RX-Macro) decoded; passive `debug.x1e_hp_jack` in `0020`; offline Stage 1 jack-detection owner & Stage 2 playback model tested for `0022` ([notes](docs/wcd9385-jack-notes.md)) |
| **Sleep / S2Idle** | `machdep.x1e_sleep` (`0038`) | **WIP (Disabled)** | Hardware wake sources mapped (Lid GPIO92, Kbd GPIO67, Tpad GPIO3, PMIC pwrkey); first 5 s S2Idle test hung in kernel (primary suspect: BSP virtual timer PPI 27 vs `WFI`); 4-stage bisection patch (`0051`) ready for `0022`; `SleepDisabled=1` kept on all daily slots |
| **Hardware Virtualization** | EL2 / `kern.hv_support` | **Unsupported** | Gunyah hypervisor owns EL2; XNU runs at EL1 |

---

## Repository Layout

### Patch Series (`patches/`, applied in order onto `c0d3d98`)

- `0001`–`0006` — Board bring-up, `ArmCpu` IRQ PAC fix (`0002`), UniXNU GOP max mode (`0003`), USB-A/USB4 bus map & multiport U3 hub resume (`0004`–`0006`)
- `0007`–`0016` — DP0 AUX/EDID & Acer native HDMI (`DP2`) aspect-fit mirror (`0007`/`0009`/`0010`), 1-interrupter xHCI virtualizer + UVC 1080p webcam bring-up (`0008`–`0016`), AppleSMC sensors for Stats (`0015a`), XNU `os_workgroup_interval` audio fix (`patches/xnu/0012`, `0014`)
- `0017` — Upstream sync: 26C62 `compact_menubar.py`, Wi-Fi scan-cache notify + `en0` LQM (`apsd`), battery signed rates/stale time, DCVS floor clamp, `dasd` un-deny, USB DWC3.1 bulk-IN quirk + 250 µs IR1 polling (`debug.x1e_usb_rx`)
- `0018` — **Native 120 Hz internal display** (`BOE0a92` hardware timings, `X1EDpuTiming.h` panel profiles, 60↔120 Hz hot-switch & tests), CDSP MXC fix (`8fc4b0a`), Wi-Fi `a8c95a6`, XNU `0046` reboot watchdog intent (`429ac5e`), AUX caps/underrun latch/display sync (`9007373`/`049a950`/`d26a3e9`), experimental `debug.x1e_dp0_dpcd` (`X1E_DP_DEBUG=1`)
- `0019` — DP0 `DP_PHY_CTRL` reset, DP0 10-bpc `CONFIGURATION_CTRL` (`0x4277`), link-training pre/or/state diagnostics, and **`auxReady` watchdog guard** on `debug.x1e_dp0_dpcd`
- `0020` — DP0 `0019b` PHY-reset ordering before QMP init (restores DP0 EDID/DPCD), passive `debug.x1e_hp_jack` observer (`0020A`), USB-A `0x0A400000` `mp_ro` readback, Wi-Fi PR `#162` + `#176` + `#158`, trackpad PR `#146`, SMB/NFS PR `#152`, XNU PR `#150`/`#151`/`#155` (`0047`/`0049`/`0050`)
- `0021` — **SFA14-11 SoC 3-profile thermal scheduler** (`debug.x1e_power_profile`), DP0 QMP PHY0 BCR reset + GDSC check + COM re-init (unlocks TPS1 ready), and `0021b` DP0 1-byte AUX fallback (`fb=`) + Linux split writes

Full per-release verification logs and deployed KC/Metal SHA256s live in **[docs/PATCHES.md](docs/PATCHES.md)**; milestone tracking lives in **[TASKS.md](TASKS.md)**.

### Tools, Apps & Docs

- [scripts/apply-patches.sh](scripts/apply-patches.sh) — Clean, idempotent patch applier for `0001`–`0021` (+ XNU patches & boot-args length validation)
- [apps/SFA14Control](apps/SFA14Control) — Native SwiftUI control app v1.2.0 (zh-CN; CPU power profiles, runtime battery limit, audio/SMC/DP0 panels)
- [scripts/patch-mac-img-data.sh](scripts/patch-mac-img-data.sh) / [scripts/install-metal-bundles.sh](scripts/install-metal-bundles.sh) / [scripts/post-install-macos.sh](scripts/post-install-macos.sh) — Offline `mac.img` patching, Metal bundle installer, and macOS post-install setup
- [scripts/probe_bk_a14.sh](scripts/probe_bk_a14.sh) — Read-only hardware inventory probe
- [docs/sfa14-11-install-guide.md](docs/sfa14-11-install-guide.md) — End-to-end build, install, and troubleshooting guide
- [docs/wcd9385-jack-notes.md](docs/wcd9385-jack-notes.md) — WCD9385 3.5mm jack topology & porting notes
- [docs/hardware-inventory.md](docs/hardware-inventory.md) / [docs/feasibility-and-alternatives.md](docs/feasibility-and-alternatives.md) — Hardware inventory & architecture analysis

---

## Quick Workflow

### 1. Apply Patches & Build KC on Linux (Ubuntu 26.04 / Fedora ARM64)
```bash
./scripts/apply-patches.sh ~/Snapdragon-Hackintosh
cd ~/Snapdragon-Hackintosh

# First build (or whenever XNU patches change — full build required):
KC_NATIVE_PLACEMENT=best-fit X1E_MACOS_BUILD=custom X1E_KC_PROFILE=26C60 \
  bash tools/stage1-kc/build-kc-x1e.sh

# Incremental kext-only rebuild (~30 s, when XNU source is unchanged):
KC_ONLY=1 KC_NATIVE_PLACEMENT=best-fit X1E_MACOS_BUILD=custom X1E_KC_PROFILE=26C60 \
  bash tools/stage1-kc/build-kc-x1e.sh

sudo bash tools/deploy-esp.sh --kc-profile 26C60 --no-bootnext
```
*(Add `X1E_DP_DEBUG=1` when building with experimental `debug.x1e_dp0_dpcd` enabled.)*

### 2. Recommended Daily Runtime Settings
- **120 Hz + Zero-Copy DPU**: Boot with `x1e-dpu-90hz=2 x1e-dpu-flip=2 x1e-dpu-pcc=0` (and keep `-v vc-text=1`), then select `120 Hz` once in **System Settings → Displays** so `WindowServer` persists `Hz=120`.
- **SoC Thermal Profile (`0021`)**: `sudo sysctl -w debug.x1e_power_profile=0` (Quiet `2.19 GHz`), `1` (Balanced `3.21 GHz`, default), or `2` (Performance `3.42 GHz`).

### 3. Patch Offline `mac.img` Data Volume & Flash
```bash
./scripts/patch-mac-img-data.sh /path/to/mac.img
rsync -av --inplace --progress /path/to/mac.img linux-host:~/mac.img
```
Then flash the APFS partition on the Linux rescue host:
```bash
LOOP=$(sudo losetup -Pf --show ~/mac.img)
sudo dd if="${LOOP}p2" of=/dev/nvme0n1p4 bs=4M conv=fsync status=progress
sudo losetup -d "$LOOP"
```
