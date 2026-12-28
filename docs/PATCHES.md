# SFA14-11 patch series & verification log

Base: `sqlsec/Snapdragon-Hackintosh` @ `c0d3d9870e02ab16f64d8cd9a497426002b2ec89` (2026-12-21).
All patches below were applied and verified on the Acer Swift 14 AI (`SFA14-11`, `X1E-78-100`, 32 GB) running native macOS 27.3 (`26C62`), `X1E_MACOS_BUILD=custom X1E_KC_PROFILE=26C60`.

Apply order: `scripts/apply-patches.sh <Snapdragon-Hackintosh checkout>` (tested from a clean `c0d3d98`: all 14 KC patches apply cleanly, idempotent re-run also verified).

## Patch table

| Patch | Target | What it does | First verified |
| :--- | :--- | :--- | :--- |
| `0001-sfa14-11-snapdragon-hackintosh.patch` | Snapdragon-Hackintosh (KC + `config/unixnu.toml`) | SFA14-11 board support: Acer firmware paths, native 2560×1600 sRGB scanout, PMIC LPG PWM backlight, clickpad fix, `unixnu.toml` | booted desktop |
| `0002-armcpu-irq-init-order.patch` | generated `build/xnu-x1e/platform/ArmCpu/ArmCpu.cpp` (not the repo) | Fix `ArmCpu::start()` IA-key PAC panic (`_sleh_irq+0x38`) by registering CPU interrupts before `ml_processor_register()` | booted |
| `0003-unixnu-gop-max-mode.patch` | UniXNU repo (`package/UniXNUPkg/Library/UniXNULib/Ui.c`) | Pick highest-resolution UEFI GOP mode in the UniXNU menu | native 2560×1600 |
| `0004-sfa14-11-usb-usb4-bus-mapping.patch` | `native-usb/X1EUsbXhci.cpp` | SFA14 bus map (`usb-host1`=`0x0A600000`/bus 2, `usb-host2`=`0x0A400000`/bus 3) | USB-A working |
| `0005-sfa14-11-usb-multiport-u3-fix.patch` | `native-usb/X1EUsbXhci.cpp` | U3-suspend block + guardian on root ports 1..8 for 4-port `0x0A400000` hub | USB-A 4 ports |
| `0006-sfa14-11-usb-hub-resume-multiport.patch` | `native-usb/X1EHubResume.hpp` | Allow `X1EHubResume::child()` on root ports 1..8 (Genesys hub resume) | external USB 3.0 disk |
| `0007-sfa14-11-dp0-aux-edid-and-hdmi-dp2.patch` | `native-display/X1EGopDisplay.cpp`, `X1ETypecDp.h`, tests | DP0 AUX/EDID fixes (`AUX_DEFER` 7→32, `selectBestFitEdidMode`, `failAddr` diagnostics); Acer native HDMI on DP2 (`ctrl=22/23/19`, `GPIO126` HPD, skip PS8830); 16:9/16:10 mirror crop fixes | DP0 EDID `SKY 28U1`; HDMI lit |
| `0008-sfa14-11-usb-webcam-1intr-virtualizer.patch` | `native-usb/X1EUsbVirtualIr.hpp` (new), `X1EUsbXhci.cpp`, test | Virtual `MaxIntrs=3`, `RUNTIMEOFF=0x1000` for the 1-interrupter `0x0A200000` camera controller; dynamic transfer ring sanitize; PORTSC filter no longer hits doorbells | `usb-host0` enumerates, `ioreg -p IOUSB` shows `SunplusIT PC Camera` |
| `0009-sfa14-11-uvc-webcam-and-hdmi-aspect-fit.patch` | `kc-keep-x1e.txt`, `native-bt/X1EBtTty.*`, `X1EBluetooth.cpp`, `X1EGopDisplay.cpp`, `X1ETypecDp.h` | Keep `com.apple.UVCService`; BT FIFOs moved to `IOMallocData` (frees 32 KiB `__DATA`); HDMI aspect-fit mirror `dpuMirrorFitBox()` (2560×1600→2304×1440 centred) + `kMirOptDualFetch` | UVC bound; HDMI aspect fit |
| `0010-sfa14-11-usb-isoch-pre-enqueue-and-rtd2171-wake.patch` | `build-kc-x1e.sh` gates, `X1EUsbTransferRingABI.h` (new), `X1EUsbVirtualIr.hpp`, `X1EUsbXhci.cpp`, `X1ETypecDp.h`, tests | Sanitize request TDs **before** `super::enqueueRequest()` (vtable slots 409/410/412, strict PAC diversity gate), 2048-TRB hardware ring, 512 link hops, tail link-TRB sanitize, keep `epTypeKnown`; RTD2171 wake `DPCD 0x600=1` + `sink=` diag; `debug.x1e_usb_cam_virt` | no controller deadlock; HDMI ok |
| `0011-sfa14-11-camera-completion-diag.patch` | `X1EUsbVirtualIr.hpp`, `X1EUsbXhci.cpp`, test | Classify isoch completion codes (`isoOk/isoShort/isoUnder/isoOver/isoMiss/isoTxn/isoOther/isoEd`) | showed CC15 Ring Overrun flood |
| `0012-sfa14-11-camera-enqueue-diag-and-dp-aux-retry.patch` | `X1ETypecDp.h`, `X1EUsbVirtualIr.hpp`, `X1EUsbXhci.cpp`, tests | `callbacks/cbErr/scans/enqErr` counters, `debug.x1e_usb_cam_limit/notify`; DP AUX 0x202 retry spacing 400 µs + `failAddr`; `sfa14-display` helper | limit=1 throttles CC15 loop |
| `patches/xnu/0012-xnu-work-interval-diag.patch` | XNU `bsd/kern/sys_work_interval.c` | `[sfa14-wi]` diagnostic prints for unknown ops | found `unsupported op=6 len=96` |
| `0013-sfa14-11-camera-completion-notify.patch` | `X1EUsbVirtualIr.hpp`, `X1EUsbXhci.cpp`, test | opt-in `debug.x1e_usb_cam_notify=1` sets IOC on final isoch TRB | no effect measured (kept default 0) |
| `patches/xnu/0014-xnu-work-interval-instance.patch` | XNU `bsd/kern/sys_work_interval.c` | Implement `os_workgroup_interval` ops 6/7/8 (validate args, succeed) | coreaudiod `Failed to start the workgroup` → 0 |
| `0015a-sfa14-11-stats-smc-sensors.patch` | `X1EAppleSmcProto.h`, `X1EAppleSmc.h`, `X1EGopDisplay.cpp`, test | `#KEY` enumeration + cmd 8, temperature keys `Tp01..Tp0e/Te05..Te0H/Tg0G..Tg0k`, fan keys `FNum/F0Ac/F0Mn/F0Mx/F0Tg/F0md/F0Md` | Stats → Sensors shows temps/RPM |
| `0015b-sfa14-11-camera-trace.patch` | `X1EUsbXhci.cpp` | `debug.x1e_usb_cam_trace`: enq/enqTds/enqTrbs, cc buckets, rc buckets, 16-event ring | pinpointed "no callbacks at all" |
| `0016-sfa14-11-isoch-workloop-signal.patch` | `X1EUsbXhci.cpp` | **Webcam fix**: after `pollLoop()` runs interrupt sources, if an isoch `transferEvent()` returned 0, call `OSDynamicCast(IOFilterInterruptEventSource, fIrq[2].target)->signalInterrupt()`. Adds `isoSig/isoSigFail` | Photo Booth shows the picture |

XNU patches (`patches/xnu/*`) modify the XNU source tree (`build/xnu-x1e/xnu`), so building them requires a **full rebuild** (not `KC_ONLY=1`). The KC patches build with `KC_ONLY=1` (~28 s).

## Patch number → release mapping and deployed artifacts

Test slot only (`macos-test`); the default `macos` slot was never touched during 0007–0016 work. All ESP writes were followed by read-only verification and unmount.

| Release | Patch set | KC `kc-x1e.macho` SHA256 | Result |
| :--- | :--- | :--- | :--- |
| 0010 | 0001–0010 | `df1ea2c1…` | no deadlock; photo still black |
| 0011 | + 0011 | `25b7fbd6…` | diagnosed sustained CC15 Ring Overrun after stream start |
| 0012 | + 0012 (KC + xnu diag) | `af39975a…` | `kern.uuid` changed (XNU rebuilt); no improvement, no callbacks |
| 0013 | + 0013 | `6c36d5f3…` | notify no effect; `changed=0` |
| 0014 | + xnu 0014 | `ec667881…` | audio workgroup fix verified (0 errors, `afplay` ok) |
| 0015 | + 0015a/0015b | `837b7b43…` | Stats sensors verified; camera trace confirmed zero UVC completions |
| 0016 | + 0016 | `5bec35f9…` | **webcam works** (see below) |

`kern.uuid` was `648357a6-47d0-3ab3-93fd-be8881e5198d` from 0014 through 0016 (XNU unchanged after 0014).

## 0016 webcam acceptance (2026-12-29, macOS 27.3 26C62, test slot)

Photo Booth opened once for ~15 s (no recording); `debug.x1e_usb_cam_limit=1`, `notify=0`:

- `debug.x1e_usb_cam_trace` after exit: `enq=479 scan=478 cb=212735 isoSig=476 isoSigFail=0 cc=1:87046 13:125687 15:1 26:1`
- `debug.x1e_usb_cam_virt`: `sw2=212735 preIso=479 callbacks=212735 scans=478 isoOk=87046 isoShort=125687 isoOver=2 isoOther=1 lastCC=26 drop=0`
- UVCAssistant stop stats: `FirstPacketTime 05:07:10.107`, `FirstFrameDispatchTime 05:07:10.340`, `TotalPackets 125664`, `TotalFrames 320`, `completeFrames 321`, MJPEG `DecodeCompleted 320`, `dropped 0`, 15,467 ms, avg decode 2 ms, `AverageFrameSize 52905`. No `re-read failure`, no `endpoint did not stop`, no panic.
- Second run with default `debug.x1e_usb_cam_limit=0`: 124 frames / ~6.1 s (~20 fps), `cc15` +0, also displays normally.
- Known residual: effective frame rate ~20 fps vs 30 fps nominal; UVC reports `packetsDropped ≈ 40%` (`packetDropInvalidDataPayloadCount`), frames decode cleanly. Non-blocking.

## Other runtime components not in this patch series

- **Metal bundle from upstream PR #106**: `NativeAdrenoMetalV2.bundle` built from upstream `d503a34` + PR #106 (`stage4-native-metal`), exe SHA256 `7ae34c88411e1788c02bcfeb739ca4d6b2b3bbb5673e011e520ab006bd6947f3`, installed at `/Library/GPUBundles/NativeAdrenoMetalV2.bundle` (backup `.bak-20261229`). Fixes the Weather crash; `depth_stencil_mips` / `depth_mips_shader_read` probes PASS. `com.apple.MTLAssetUpgraderD` remains disabled in the user GUI domain (bundle lacks `targetDeviceArchitecture`, upstream PR #56).
- **`/usr/local/bin/sfa14-hdmi`** (`on|off|tpg|status`) and **`/usr/local/bin/sfa14-display`** (candidate DP0 tool) helper scripts.
- **`org.sfa14.audio.plist`** auto-starts the audio graph on boot; `com.x1e.vt-encoderd`, `org.x1e.bluetool`, `org.x1e.wifi.supplicant`, `com.x1e.smc-enable` are the standard upstream LaunchDaemons from 0001/0004–0006.
- **Ubuntu side (not macOS)**: sleep/suspend/hibernate masked temporarily for overnight work (restore with `sudo systemctl unmask ...`), `idle-delay=5` (restore to 300).
