# hackintosh-sfa14-x1e

**English** | [简体中文](README.zh-CN.md)

Dedicated porting repository for running **native bare-metal macOS 27.3 (`26C62`)** on the **Acer Swift 14 AI (`SFA14-11`, `QX326 gen4`)** powered by **Qualcomm Snapdragon X Elite (`X1E-78-100`, 32 GB)**.

Built as a clean, reproducible patchset and tooling layer on top of **[sqlsec/Snapdragon-Hackintosh](https://github.com/sqlsec/Snapdragon-Hackintosh)** (tested against base commit `c0d3d9870e02ab16f64d8cd9a497426002b2ec89`).

> [!WARNING]
> **Experimental software.** Never commit `config/machine.env`, serial/MLB/ECID values, device MAC/UUIDs, or OEM firmware binaries. Always deploy with `--no-bootnext`, keep Linux/GRUB recovery intact, and **never write to the ESP from inside macOS**.

> [!IMPORTANT]
> **Boot-args requirement (`-v vc-text=1`):** Do **not** remove both `-v` and `vc-text=1` from `unixnu.toml`. Upstream XNU `0003`/`0004` only sets `x1e_console_ready = true` when the text console is enabled; removing both leaves `x1e_is_early_boot()` permanently true and causes the early crash screen (`0xE5...`) to intercept the first normal kernel page fault.

---

## Highlights (through Patch `0027d` & Metal `0020`, 2026-12-30)

- **3.5mm Headphone Jack (`WCD9385`) Live Verified (`0023a` + HAL v2.1)**: Opt-in `x1e-hp=1` delivers full headphone output, video playback, 4× clean hot-plug/unplug cycles (`bad=0`, `err=0`, `misses=0`, automatic CoreAudio switch between `Headphones + Headset Microphone` and `Built-in Audio`), and verified headset-mic hardware DMA capture (`peak=1215`).
- **100% Pure Jet-Black `-v` Verbose Boot (`0022b` + `0023b` + XNU `0053`)**: Defers native `2560×1600` VIG switch until first swap, clears residual UEFI boot blocks, and removes XNU secondary-CPU boot bars — clean jet-black verbose boot while preserving `-v vc-text=1`.
- **USB-C DP0 LTTPR Mirror + Warm-Reboot Recovery (`0022a` + `0023c` + `0024d/e/f`)**: Parade `PS8830` LTTPR transparent-mode link training (`HBR1 2.7G×4` and `HBR2 5.4G×4`) lights up external USB-C DisplayPort (`SKY 28U1`) in mirror mode; `0024d` live-clock `DP_SW_RESET` clears warm-reboot `MAINLINK_READY=0x8001` residuals, and `0024e` `parkD` teardown cleanly releases the port with zero AHB hangs.
- **Power & Efficiency Tier-A/B + PCIe ASPM Stage 0 (`0023d–g`, `0024a/b`, `0025a`)**: IOMFB YUV cleanup (`0023d`), NVMe incremental klog + APST (`0023e`), WCN7850 Wi-Fi station power-save (`0023f`), battery/load clock saver (`0024a`, `debug.x1e_saver` auto-toggling NVMe APST + Wi-Fi PS while respecting `0021` thermal caps), USB-C xHCI interrupt-driven mode (`0024b`, `usb-host1` INTID 387), and read-only PCIe ASPM telemetry (`0025a`, `wrCnt=0`).
- **Native 120 Hz + Zero-Copy `flip=2` + SoC 3-Profile Thermal Scheduler (`0018`–`0021`) + Metal `0020`**: BOE `0x0a92` `2560×1600 @ 120.00 Hz` (`x1e-dpu-90hz=2`), `flip=2` (`0` fallbacks / `0` underruns), `debug.x1e_power_profile` (`51–58.5°C` / `0 RPM` everyday fan), and `NativeAdrenoMetalV2.bundle` (`e2472811…`).
- **Independent Dual-Screen Working + Stability Fixes (`0026a`–`0026e`)**: USB-C DP0 independent extended mode (`x1e-ext=1`) now drives `SKY 28U1` at `2560×1440 @ 60 Hz` alongside the 120 Hz internal panel with **zero white cursor flash** (`0026d`: `debug.x1e_ext_cursor_park=1`, parked `DMA_1`, `CTL_1 fc=80002`), **UEFI left-top `640×366` black block removed** (`0026e`: `dpuClearStaleExternalCtls` cleared stale `CTL_4`, `stale=0x10`), and no GPU hang (`X1EExternalUnderrun=No`, `Skips=0`, `WindowServer` ~1.3% CPU). Also includes PS8830 `0x85` + swing error propagation + EDID panel-cap fix (`0026a`), power-profile cooling/AC fixes (`0026b`), and opt-in dual-head diagnostic rings (`0026c`, ordinary slots allocate nothing).
- **Real S2Idle Sleep + MHI M3 Deep Sleep Closed Loop (`0027a`–`0027d` + `xnu/0054`–`0056`, `0058`, `0059`)**: `0058` (adapted from Tinnci PR #92 `0cef8ab`) fixes `OSMemberFunctionCast` override detection under Linux clang `arm64e` (`fPCDFunctionOverride=true`), restoring `IOPMrootDomain::powerChangeDone()` and `IOCPUSleepKernel()`; `0054` adds SBSA GWDT v1 (`0x1C840000` control / `0x1C850000` refresh, `iidr=0x71010070`), `0055` the park state machine, `0056` sysctl hygiene and `0059` a bounded HPPIR1 wait for Stage 4. `0027a`–`0027c` (PR #95 / PR #113 / PR #93) mask WCN7850 `INTID 173`, make `kPower` idempotent and pass lid notification through sleep transitions on GPIO92; `0027d` adds the MHI M3 deep sleep (queued `nw_wifi_m3_request` on the Wi-Fi worker thread, `X1EWifiM3.h` ABI, in-memory `ath12k_mhi_m3.py` injection, soft latch 5/3 calls, `debug.x1e_wifi_m3_enable`). Live `macos-test-sleep`: 5 s timer (`5001 ms`), 30 s timer (`30010 ms`), real clamshell 15 s (`9603 ms`, `lid(3)`, `aborts=0`) and a 7.64 min real clamshell (`458.25 s`, `last_ms=458250`, `total_ms=493263`, `count 4→5`, `last_reason=lid(3)`, `last_irq=1023`, wake in `0.019 s`); WCN7850 MHI M3 5/5 entries/exits with zero failure/timeout/wakeflt (`PreSleep 75–97 ms`, `PostWake 10–12 ms`); `0059` Stage 4 exits at `tag=49` (Qualcomm GICv3 PPI 27 stays latched without IAR — hardware-acknowledge limitation) and Stage 5 PASS `tag=48→56→53` (Oryon `HWCAP2_WFXT=0`); `0058` normal restart and full power-off ACK PASS; 12 CPUs, `en0` active with 0% loss, zero `.ips`, `SleepDisabled=1` restored. **Power is not claimed**: the 11.6 min lid-close window (`458 s` asleep + `240 s` awake desktop/sampling) consumed `295 mAh` (`3.35 Wh`), averaging **~17.3 W**; deep-sleep power reduction is the `0028` P0 item.
- **Known Open Items (after `0027` final)**: default `macos` remains stable `0026` and `0027` stays on the test slots while deep-sleep standby power is still high; `x1e-gpu-slumber=0`, Wi-Fi `bme_sleep`/`d3_sleep=0` and secondary cores parked in `WFE` (no PSCI power-down of the secondary power domains) leave a measured **~17 W for the 11.6 min lid-close window** (`295 mAh / 3.35 Wh`, `458.25 s` asleep + `240 s` awake desktop/sampling) — deep-sleep power reduction (target 2–3 W class) is the `0028` P0 item, not claimed here. Also open for `0028`: USB-A `@03100000` boot enum retries (audit points to eUSB2 repeater `PTN3222` residual + `usbRx::lookup` bus3 address mismatch + U3 PORTSC W1C mask), dual-head `SID: 0x0` bursts, USB-C DP0 audio, USB-C hot-plug retrain. ESP menu stays the slim 5+2 set: `macos` (0026), `macos-0016-fallback`, `macos-safe`, `macos-test` (0027), `macos-test-sleep` (0027), `exit`, `reset`. Hardware notes: `GPIO71` is SPI17 CS; `INTID 173` is WCN7850 `msi0`.

---

## Hardware Support Matrix (`Acer Swift 14 AI` / `SFA14-11` Chinese SKU)

Physical external ports on this board: **`1× USB-C (0x0A600000)` + `2× USB-A (0x0A400000)` + `1× HDMI (DP2)` + `1× 3.5mm Audio Jack (WCD9385)`** (no second USB-C port).

| Feature / Subsystem | Hardware | Status | Notes / Tracking |
| :--- | :--- | :--- | :--- |
| **macOS Boot & CPU** | Snapdragon X Elite `X1E-78-100` (12-core Oryon, 32 GB) | **Working** | Native macOS 27.3 (`26C62`), `ArmCpu::start()` IRQ fix (`0002`), XNU `0014`/`0046`/`0047`/`0049`/`0050`/`0053`; pure jet-black `-v vc-text=1` boot (`0022b`/`0023b`/`0053`) |
| **SoC Thermal & Power Profiles** | X1E cpufreq + GMU DCVS + `x1e_tsens` + Acer EC (read-only) | **Working** | `0021` `debug.x1e_power_profile` (`0` Quiet `2.19 GHz`, `1` Balanced `3.21 GHz`, `2` Perf `3.42 GHz`; everyday `51–58.5°C` / `0 RPM`) + `0024a` `debug.x1e_saver` battery/load clock saver auto-linking NVMe APST & Wi-Fi PS (zero EC writes) |
| **GPU & Metal** | Adreno X1-85 (`3d00000.gpu`, Acer `qcdxkmsuc8380.mbn`) | **Working** | `NativeAdrenoMetalV2.bundle` (`0020`, exe SHA256 `e2472811…`: PR #106 + `287888c` fixes + `#123` bicubic + PR `#75` YCbCr + PR `#159` narrow-row copy) globally loaded by `WindowServer`; `MTLAssetUpgraderD` kept disabled |
| **Internal Display & Backlight** | BOE `0x0a92` (`NE140QDM-NX2`) `2560×1600 @ 120 Hz` 8-bit sRGB IPS LCD, PMIC LPG PWM ch3 (`gpio8`) | **Working (120 Hz + `flip=2`)** | Native 1:1 `2560×1600 @ 120.00 Hz` (`0018`–`0019`, `x1e-dpu-90hz=2`, hot-switch `60↔120 Hz`, `0` underruns) + DPU zero-copy `flip=2` (`0` fallbacks) + `0023d` IOMFB YUV cleanup. Note: 8-bit 300-nit panel (no internal HDR) |
| **NVMe Storage** | Kingston `OM8PGP4` (`2646:501b`, `pcie@1bf8000`) | **Working** | Native APFS + `iSC`; `0023e` incremental klog (`+20 KB`) + APST (`states=2`); `0025a` RO ASPM telemetry (`wrCnt=0`; EP `L1ExitLat=unlimited`, kept off by default) |
| **Keyboard & Trackpad** | `i2c@b80000` KB `0x3a` / Clickpad `0x2c` | **Working** | Clickpad button fix (`0001`) + accidental double-click pause fix (`0020` / PR `#146`) |
| **Wi-Fi** | Qualcomm WCN7850 (`pcie@1c08000`) | **Working** | `x1e-wpa_supplicant` (`en0`), 5 GHz 11ax; `0017`–`0020` (`#162`/`#176`/`#158`) + `0023f` station PS (`debug.x1e_wifi_ps`) + `0025a` RO ASPM telemetry (`L1ExitLat<=64us`) |
| **Bluetooth** | Qualcomm WCN7850 (`serial@a98000`) | **Working** | `x1e-bluetool` + `com.apple.bluetoothd`, persists across reboot, A2DP audio verified; `0023g` `__DATA` 512 B margin |
| **Internal Speakers & DMIC** | 4× WSA8845 (`swr0`/`swr2`) + VA DMIC0/1 | **Working** | Auto-started via `org.sfa14.audio.plist`; `os_workgroup_interval` fix (`xnu/0014`) eliminates `coreaudiod` workgroup errors (`st=70 err=0`) |
| **3.5mm Headphone Jack** | Qualcomm `WCD9385` (`swr1` RX `0x06AD0000` / `swr2` TX `0x06D30000`) | **Working (`0023a`, opt-in `x1e-hp=1`)** | Full AudioReach + SoundWire driver (`0023a`) + HAL v2.1 (`X1EAudio.driver`, `d628094a…`): playback, video, 4× hot-plug/unplug (`bad=0/err=0/misses=0`), automatic CoreAudio device switching, and headset-mic DMA capture verified ([notes](docs/wcd9385-jack-notes.md)) |
| **SMB / NFS Filesystems** | Kernel fileset (`smbfs`, `nfs`) | **Working** | Patch `0020` (PR `#152`): `nfs` loaded at boot, `smbfs` loads cleanly (`kmutil load`) |
| **SMC / Sensors** | PMIC + `x1e_tsens` + EC fan | **Working** | Patch `0015a`: `#KEY` + cmd 8 enumeration, temperature & fan RPM keys exposed to Stats |
| **Battery & Charge Limit** | PMIC GLINK battery + `debug.x1e_batt_limit` | **Working** | Signed rate decoding & stale-time invalidation (`0017`); runtime limit via `debug.x1e_batt_limit` / `SFA14 Control` |
| **USB-A Ports (×2)** | `usb_mp` (`0x0A400000`, Genesys `05e3:0610` + `05e3:0626` hubs) | **Working** | Bus map (`0004`), U3 suspend (`0005`), hub resume (`0006`), `0024b` cleanly auto-degrades 1-interrupter host2 to timed poll |
| **HDMI Output** | `mdss_dp2` → Acer DP2 HDMI, `GPIO126` HPD, RTD2171 bridge | **Working** | Patches `0007`/`0009`/`0010`: native HBR2 (`sfa14-hdmi on`, `2560×1440@75 Hz` aspect-fit mirror, `VIG_2+VIG_3` dual fetch) |
| **Internal Webcam** | Sunplus UVC `1bcf:28c4` on `usb_2` (`0x0A200000`, 1-interrupter) | **Working** | Patches `0008`–`0016` (virtual 3-interrupter xHCI + isoch workloop signal); Photo Booth 1080p MJPEG `~31.8 fps`, `0` decode drops |
| **USB-C Port (`DP0` External Display & USB 3.x)** | `usb_1_ss0` (`0x0A600000`) + Parade `PS8830` retimer (`i2c3@0x08`) | **Mirror + Extended Working** | USB: `0017` bulk-IN quirk + `0024b` interrupt mode (`INTID 387`, `waiting for interrupts`). DP0 Mirror: `0022a` LTTPR (`HBR1 2.7G×4` / `HBR2 5.4G×4`) + `0024d/e/f` live-clock `0x8001` reset & safe `parkD` release verified. **DP0 Extended (`0024c`+`0025b`+`0026d`+`0026e`, `x1e-ext=1`)**: live-verified `SKY 28U1` `2560×1440@60` (`vig=1`, `Mirror: Off`) — `0026d` cursor park removes white flash (`debug.x1e_ext_cursor_park=1`, parked `DMA_1`, `CTL_1 fc=80002`), `0026e` clears UEFI stale `CTL_4` (`stale=0x10`) removing the `640×366` black block; `X1EExternalUnderrun=No`, `Skips=0`, no GPU hang. Known: intermittent non-fatal `SID: 0x0` log bursts, no DP audio |
| **Fingerprint Reader** | Realtek USB 2.0 MoC (`3274:9003`) | **Prototype (CLI)** | Enumerates on macOS; userspace `libusb` Match-on-Chip CLI verified live slot 0 match (`rc=0`) and wrong-finger rejection (`rc=1`); diagnostic PAM module built. Native SEP Touch ID is impossible on Snapdragon |
| **Sleep / S2Idle** | `machdep.x1e_sleep` (`0038` + `xnu/0051`–`0056`, `0058`, `0059` + `0027a`–`0027d`) | **Real S2Idle + clamshell wake + MHI M3 deep sleep working (test slot; daily slots disabled; ~17 W window — 0028 P0)** | `0058` ptrauth override fix restored `powerChangeDone()`/`IOCPUSleepKernel()`; `0054` SBSA GWDT v1 (`0x1C840000` control / `0x1C850000` refresh, `iidr=0x71010070`), `0055` park state machine, `0056` sysctl hygiene. Live `macos-test-sleep`: 5 s timer `5001 ms`, 30 s timer `30010 ms`, real clamshell `9603 ms` `last_reason=lid(3)`, total `44614 ms`, `count=3`, `aborts=0`, `last_irq=1023`, `owner=3 gen=3 err=0`, Wi-Fi stays connected (`a80211: power set 1 (already on, state=6; skipped nw_wifi_power)`), 12 CPUs, zero `.ips`, `SleepDisabled=1` restored; Stage 1–3 PASS; `0059` Stage 4 `tag=49` (PPI 27 latched), Stage 5 `tag=48→56→53` PASS; `0027d` MHI M3 5/5 zero failures (`PreSleep 75–97 ms` / `PostWake 10–12 ms`), real 7.64 min clamshell `lid(3)` → `0.019 s` wake, `0058` restart + full power-off ACK PASS, zero `.ips`; 11.6 min lid-close window averaged ~17.3 W (deep-sleep power is `0028` P0); daily slots keep `x1e-sleep=1` off |
| **Hardware Virtualization** | EL2 / `kern.hv_support` | **Unsupported** | Gunyah hypervisor owns EL2; XNU runs at EL1 |

---

## Repository Layout

### Patch Series (`patches/`, applied in order onto `c0d3d98`)

- `0001`–`0016` — Board bring-up, `ArmCpu` IRQ PAC fix (`0002`), UniXNU GOP max mode (`0003`), USB-A/USB4 multiport (`0004`–`0006`), DP0 AUX/EDID & Acer native HDMI (`DP2`) aspect-fit mirror (`0007`/`0009`/`0010`), 1-interrupter xHCI virtualizer + UVC 1080p webcam (`0008`–`0016`), AppleSMC sensors (`0015a`), XNU `os_workgroup_interval` audio fix (`patches/xnu/0012`, `0014`)
- `0017`–`0021` — Upstream sync (`0017`), **native 120 Hz internal display** (`0018`–`0019`), DP0 PHY reset ordering + Wi-Fi `#162/#176/#158` + SMB/NFS `#152` + trackpad `#146` + XNU `0047/0049/0050` (`0020`), **SFA14-11 SoC 3-profile thermal scheduler** + DP0 QMP BCR reset & 1-byte AUX fallback (`0021`)
- `0022a`–`0022b` — **DP0 Parade `PS8830` LTTPR** link training (`0022a`) and `-v` boot-garble fix deferring native `2560×1600` switch until first swap (`0022b`)
- `0023a`–`0023g` — **Full `WCD9385` 3.5mm headphone & headset-mic driver** (`0023a`, compile errata folded in), UEFI boot-FB clean black `-v` background (`0023b`), DP0 warm-reboot teardown v2 (`0023c`), and Tier-A efficiency patches: IOMFB YUV (`0023d`), NVMe incremental klog + APST (`0023e`), WCN7850 Wi-Fi station PS (`0023f`, standalone reference in `patches/ath12k/0001-station-power-save-sfa14.patch`), BT `__DATA` 512 B margin (`0023g`)
- `0024a`–`0024f` — Tier-B battery/load clock saver (`0024a`, include-order fix folded in), USB IRQ line Phase 1 (`0024b`), experimental external extended display (`0024c`), DP0 live-clock `DP_SW_RESET` + diagnostics (`0024d`), park-read-before-gate AHB hang fix (`0024e`), and `ctrl=13` 250 ms underrun settle/verdict (`0024f`, compile errata folded in)
- `0025a`–`0025b` — **PCIe ASPM Stage 0 pure read-only telemetry** (`0025a`: `debug.x1e_nvme_aspm_ro` / `debug.x1e_wifi_aspm_ro`, zero MMIO writes) and single-`VIG_3` SKY 28U1 extended display foundation (`0025b`, extended desktop working after `0026d`/`0026e`)
- `0026a`–`0026e` — DP0 PS8830 `0x85` + swing error propagation + EDID panel cap `1600` (`0026a`), power-profile cooling/AC fixes (`0026b`), opt-in dual-head diagnostic rings (`0026c`), external cursor `DMA_1` park (`0026d`, `debug.x1e_ext_cursor_park`), and stale-CTL cleanup + full `ctl0..ctl5` dump (`0026e`, `stale=0x%x`)
- `0027a`–`0027c` — Wi-Fi S2Idle sleep mask for WCN7850 INTID 173 (`0027a`, adapted from Tinnci `sqlsec` PR #95), idempotent `kPower` classification (`0027b`, PR #113), and lid-open notification during sleep transitions on the existing GPIO92 path (`0027c`, PR #93)
- `0027d` — **WCN7850 MHI M3 deep sleep** (`0027d-wifi-mhi-m3-sleep.patch`): queued M3 platform sleep executed serially on the Wi-Fi worker thread, single-source `X1EWifiM3.h` ABI, in-memory `ath12k_mhi_m3.py` injection into `nw_wifi.c`, per-call skip/soft-latch (5/3 calls + `debug.x1e_wifi_m3_enable`), short `gWifiM3Lock` critical section, `NW_WIFI_M3_ERROR` on exit failure; `bme_sleep/d3_sleep` default 0
- `patches/xnu/0051`–`0056`, `0058`, `0059` — S2Idle bisection (`0051`–`0052`), pure-black secondary bars (`0053`), GWDT v1 base/ownership (`0054`), park state machine (`0055`), sysctl hygiene (`0056`), ptrauth PM override checks (`0058`, adapted from Tinnci PR #92 `0cef8ab`), and Stage 4 bounded HPPIR1 wait (`0059`). `0057` (temporary `[x1e-pm]` trace probe) is internal-only and not released

Full per-release verification logs and deployed KC/Metal SHA256s live in **[docs/PATCHES.md](docs/PATCHES.md)**; milestone tracking lives in **[TASKS.md](TASKS.md)**.

### Tools, Apps & Docs

- [scripts/apply-patches.sh](scripts/apply-patches.sh) — Clean, idempotent patch applier for all 45 KC patches (`0001`–`0027d`) + 10 XNU patches (`0012`/`0014`/`0051`–`0056`/`0058`/`0059`) + 2 ath12k reference patches (`0001`/`0002`), SHA256 patch-state manifest, `build/**/ArmCpu.cpp` scan, boot-args validation
- [apps/SFA14Control](apps/SFA14Control) — Native SwiftUI control app v1.2.0 (zh-CN; concurrent stdout/stderr drain, background serial snapshot refresh, CPU power profiles + `debug.x1e_saver` + runtime battery limit + `0021`–`0025a` sysctl panels, typed admin allowlist; `build.sh` preflight + `SFA14_SIGN_IDENTITY` support)
- [LICENSE](LICENSE) (MIT), [NOTICE](NOTICE), [.github/workflows/ci.yml](.github/workflows/ci.yml) — license/notice and shell/patch-series + clean-baseline apply CI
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
- **120 Hz + Zero-Copy DPU + 3.5mm Headphone**: Boot with `x1e-dpu-90hz=2 x1e-dpu-flip=2 x1e-dpu-pcc=0 x1e-hp=1` (keep `-v vc-text=1`; add `x1e-ext=1` for the verified independent extended desktop — `debug.x1e_ext_cursor_park=1` is the default and `=0` falls back to classic detach — and keep `x1e-sleep=1` off on daily slots), then select `120 Hz` once in **System Settings → Displays** so `WindowServer` persists `Hz=120`.
- **SoC Thermal Profile (`0021`) & Battery Saver (`0024a`)**: `sudo sysctl -w debug.x1e_power_profile=0` (Quiet `2.19 GHz`), `1` (Balanced `3.21 GHz`, default), or `2` (Performance `3.42 GHz`); `debug.x1e_saver` (`0` auto on battery, `1` force on, `2` force off).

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
