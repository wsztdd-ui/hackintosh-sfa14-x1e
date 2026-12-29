# SFA14-11 patch series & verification log

Base: `sqlsec/Snapdragon-Hackintosh` @ `c0d3d9870e02ab16f64d8cd9a497426002b2ec89` (2026-12-21).
All patches below were applied and verified on the Acer Swift 14 AI (`SFA14-11`, `X1E-78-100`, 32 GB) running native macOS 27.3 (`26C62`), `X1E_MACOS_BUILD=custom X1E_KC_PROFILE=26C60`.

Apply order: `scripts/apply-patches.sh <Snapdragon-Hackintosh checkout>` (tested from a clean `c0d3d98`: all 15 KC patches apply cleanly, idempotent re-run also verified).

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
| `0017-sfa14-11-upstream-sync-wifi-batt-dcvs-usb-rx.patch` | `compact_menubar.py` (+ test), `native-wifi/*` (+2 tests), `native-display/{X1EEthernet,X1EBattery,X1EBatteryPolicy,X1EGopDisplay}*`, `native-gpu/{X1EAdrenoGmu,X1EGpuDcvsPolicy,test_gpu_route2}`, `native-usb/{X1EUsbPoll.h,X1EUsbRx.h,X1EUsbXhci.cpp,test_usb_poll,test_usb_rx}`, `config/unixnu.toml` | Sync of upstream `33100d75` (compact menubar 26C62), `eaa3489d` (Wi-Fi scan-cache notify), `d5b284ad` (en0 link quality for apsd/Apple ID), `03c89d32`+`2a97348f` (battery signed rates / stale time), `36ca554c` (DCVS downCount clamp), `9c90cd18` (USB DWC3.1 bulk-IN `GRXTHRCFG.PKTCNTSEL` quirk + adaptive 250 µs IR1 polling; `X1EUsbXhci.cpp` hand-merged preserving 0008/0010/0016 cam-virt path), and `config/unixnu.toml` `k27-deny-exec` drops `/usr/libexec/dasd` (boot-args 964 → 946/1023). Upstream `docs/*` edits are intentionally omitted from the patch (not needed for build). | 9/9 host tests PASS; `debug.x1e_usb_rx` `state=8 post=f30000`; en0 LQM Good(100) |

XNU patches (`patches/xnu/*`) modify the XNU source tree (`build/xnu-x1e/xnu`), so building them requires a **full rebuild** (not `KC_ONLY=1`). The KC patches build with `KC_ONLY=1` (~28 s).

## Patch number → release mapping and deployed artifacts

Test slot only (`macos-test`) during 0007–0016 work; the default `macos` slot was untouched until 2026-12-29, when the user approved promoting the accepted 0016 to default (see below). All ESP writes were followed by read-only verification and unmount.

| Release | Patch set | KC `kc-x1e.macho` SHA256 | Result |
| :--- | :--- | :--- | :--- |
| 0010 | 0001–0010 | `df1ea2c1…` | no deadlock; photo still black |
| 0011 | + 0011 | `25b7fbd6…` | diagnosed sustained CC15 Ring Overrun after stream start |
| 0012 | + 0012 (KC + xnu diag) | `af39975a…` | `kern.uuid` changed (XNU rebuilt); no improvement, no callbacks |
| 0013 | + 0013 | `6c36d5f3…` | notify no effect; `changed=0` |
| 0014 | + xnu 0014 | `ec667881…` | audio workgroup fix verified (0 errors, `afplay` ok) |
| 0015 | + 0015a/0015b | `837b7b43…` | Stats sensors verified; camera trace confirmed zero UVC completions |
| 0016 | + 0016 | `5bec35f9…` | **webcam works** (see below) |
| 0017 | + 0017 | `92672fae73a469f262c6669646fa66c3e1494fc88e62a21bc658be42bc20014a` | **Wi-Fi/apple services, battery, DCVS, USB Rx + dasd iCloud Photos**; 9/9 host tests PASS; all 4A/4B checks PASS (see below) |

`kern.uuid` was `648357a6-47d0-3ab3-93fd-be8881e5198d` from 0014 through 0016 (XNU unchanged after 0014).

## 0016 webcam acceptance (2026-12-29, macOS 27.3 26C62, test slot)

Photo Booth opened once for ~15 s (no recording); `debug.x1e_usb_cam_limit=1`, `notify=0`:

- `debug.x1e_usb_cam_trace` after exit: `enq=479 scan=478 cb=212735 isoSig=476 isoSigFail=0 cc=1:87046 13:125687 15:1 26:1`
- `debug.x1e_usb_cam_virt`: `sw2=212735 preIso=479 callbacks=212735 scans=478 isoOk=87046 isoShort=125687 isoOver=2 isoOther=1 lastCC=26 drop=0`
- UVCAssistant stop stats: `FirstPacketTime 05:07:10.107`, `FirstFrameDispatchTime 05:07:10.340`, `TotalPackets 125664`, `TotalFrames 320`, `completeFrames 321`, MJPEG `DecodeCompleted 320`, `dropped 0`, 15,467 ms, avg decode 2 ms, `AverageFrameSize 52905`. No `re-read failure`, no `endpoint did not stop`, no panic.
- Second run with default `debug.x1e_usb_cam_limit=0`: 124 frames / ~6.1 s (~20 fps), `cc15` +0, also displays normally.
- Known residual: effective frame rate ~20 fps vs 30 fps nominal; UVC reports `packetsDropped ≈ 40%` (`packetDropInvalidDataPayloadCount`), frames decode cleanly. Non-blocking.

## 0016 promotion to default `macos` + 0017 acceptance (2026-12-29 14:50 CST)

- **0016 promoted to default `macos` slot** (user approved): default `Payloads/kc-x1e.macho*` now equals 0016 (`5bec35f9…` / `857b2d17…` / `36f22260…` / `dc770018…`); `unixnu.toml` unchanged (default entry boot-args still contain `/usr/libexec/dasd` and `/usr/sbin/spindump`); backup of the previous default slot at `/root/sfa14-backup/pre-promote0016/` (`restore.py` included).
- **0017 deployed to `macos-test`**: title `macOS 27 TEST (Patch 0017: WiFi + Batt + DCVS + USB Rx)`; its args drop `,/usr/libexec/dasd` only (964 → 946/1023); backup of the 0016 test slot at `/root/sfa14-backup/pre0017/` (`restore.py` included). Tracked `config/unixnu.toml` also drops `,/usr/libexec/dasd` (3 entries, 964 → 946/1023).
- 0017 artifacts: `kc-x1e.macho` SHA256 `92672fae73a469f262c6669646fa66c3e1494fc88e62a21bc658be42bc20014a` (85.19 MiB); `.adt` `a15fd3c833a8b6f968aeb30a6b953f7eacc266a26937fbb3394c938e06bf38d2`; `.trustcache` `36f22260…` and `.gpuaddon` `dc770018…` unchanged. `verify_26c60.py` all `[OK]` (108 fileset entries, 95 Apple kext UUIDs, 444 segments, TrustCache 18805 CDHashes), PAC gates OK (`remapped 167 ... vtable symbols`), strings contain `x1e_usb_rx` / `x1e_usb_cam_trace` / `isoSig` / `isoSigFail`. `kern.uuid` stays `648357a6-47d0-3ab3-93fd-be8881e5198d`.
- Host tests on the build tree: `test_wifi_scan_cache_notify` ALL_PASSED, `test_wifi_quality` PASS 2048 combos, `test_battery_policy` ok, `test_gpu_route2` ALL_PASSED, `test_apple_smc` PASS, `test_usb_virtual_ir` ALL_PASSED, `test_usb_poll` PASS, `test_usb_rx` PASS, `test_compact_menubar.py` PASS (26C62).
- **0017 macOS acceptance (test slot, macOS 27.3 26C62)**:
  - `kern.bootargs` `k27-deny-exec=/usr/libexec/mobileactivationd,/usr/libexec/ospredictiond,/usr/sbin/spindump` (no `dasd`); `dasd` PID running, `launchctl state=running`.
  - `sysctl debug.x1e_usb_rx`: `b2 state=8 snps=33313130 cmd=0 sts=1 p1=20002a0 p2=20002a0 pre=4f30000 post=f30000 live=0 ... ctl=81601808/0 cold=0 guard=0 active_us=250` (quirk applied to `0x0A600000`; `live` readback not yet triggered).
  - Wi-Fi: `en0` active (DHCP); `networkserviceproxy` log `Interface en0, link quality changed to Good (100)`; `apsd` `Connected on 1 interfaces`; `X1EWifi` `stage=4 sta=6 freq=5180 sig=-44 fails=0 dropped=0`.
  - Battery: `pmset` AC 100% charged; `AppleSmartBattery` `InstantAmperage=0 Amperage=0 TimeRemaining=0 AvgTimeToEmpty=65535 AvgTimeToFull=0`; `debug.x1e_batt=100`, `batt_limit=10095`.
  - DCVS/thermal: `cur_mhz=390..1250`, `dcvs_target=50`; `x1e_tsens max 65.7–68.2C thr=0`; fan 3575–3667 RPM; `x1e_smc=1`.
  - Audio: `afplay Glass.aiff` rc=0, `audio_status st=70 err=0`, `coreaudiod` workgroup errors 0 in 60 s window.
  - Camera regression (Photo Booth 7 s, no recording): trace `enq=183 enqTds=6039 enqTrbs=96624 scan=182 cb=75794 isoSig=180 isoSigFail=0`; virt `sw2=75794 preIso=183 isoOk=28024 isoShort=47769 isoOver=0 drop=0 lastCC=26`; UVCAssistant `TotalPackets 47520 TotalFrames 182 NoOfFramesDecodeCompleted=182 decoded 182 dropped 0 duration 5730 ms` (≈31.8 fps), no `re-read failure`, no new `.ips`.
- **P1 Metal bundle sync (new bundle installed)**: built on the PR #106 tree (AIR `349bfcf`) + upstream `NativeMetal-x1e-fix-*` fixes (`cache-tracking`, `compile-budget` excluding the redundant `air_to_nir.hpp` hunk because AIR already has 64 MiB, `gl-depth-range`, `linear-row-copy`, `lrz-stale-depth`, `resource-completion`) + `#123` bicubic (`429f7cd`); `32db91e` Bitcode v1 skipped because AIR `349bfcf` already includes `BLK_VALUE_SYMTAB`. New bundle exe SHA256 `72244fea56807dfb2d83066d12617fc38ea15d418c6f0d66fff73df1b6c96b5e` (15,634,832 B), tar.gz `574e5271…`; installed at `/Library/GPUBundles/NativeAdrenoMetalV2.bundle`; backups `.bak-pr106-20261229` (PR #106 `7ae34c88…`) and `.bak-20261229` (older). `codesign --verify --strict --deep` OK, PAC rewrite PASS (`568 blr, 71 br, 43 jt skipped, 0 x30 left`), no Vulkan/LLVM deps; `com.apple.MTLAssetUpgraderD` remains disabled.
- **New bundle probes (all PASS)**: `depth_stencil_mips.mm` PASS D32S8 (8 combos), `depth_mips_shader_read.mm` 6/6 PASS, `buffer_texture_rows.mm` 0 of 200 wrong (170 unaligned pitch, slowest 3.32 ms), `depth_reuse.mm` 0 cases wrong (16), `resource_completion.mm` PASS (0 of 20 complete per texture/buffer/view), `gl_depth_steps.m` PASS (1024/1024 per depth24/depth32f/depth24_stencil8, GL error 0). Weather new process alive >17 s, no crash/no `nmv2-err`; 1600×1600 HEIC `qlmanage` thumbnail + Preview open OK with no budget/VTMTS errors.
- **4C read-only debug audit (15 min window)**: no panic / no new `.ips`; zero-count items: `coreaudiod workgroup`, Weather crash, `MTLAssetUpgraderD`, `nmv2-err`, `CB complete error`, `submit rc=-4`, `MTLBinaryArchive`, `re-read failure`, `mtlFmt=543`, `mtlFmt=212`. P1 findings: `endpointsecurityd` retry loop (no ES kext, 30 s interval), Apple ID/iCloud (`akd` BAA XPC 4097, `cloudd` no backing account), `mobileassetd` `CSSMERR_CSP_VERIFY_FAILED`, `dasd` PerfPowerTelemetry missing-DB startup log burst (~10k lines in 8 s; harmless), `networksetup -getairportnetwork en0` returns not-associated (airport compat ioctl gap; link works), `debug.x1e_memlat_status fail=2/18 (rc=-6)`, camera `packetDropInvalidDataPayloadCount=4316/47520` (≈9.1 %, decode still 182/182), `networkserviceproxy` sqlite misuse + PvD timeouts, `locationd` last exit -9. Noise: `audiomxd` 56k (pre-login 3 s), `cfprefsd` 32k, XProtectRemediator 12k, `dasd` 10k, `mobileassetd`/UAF, `CommCenter`, sandbox denies.
- Rollback: 0017 → 0016 test slot `cd /root/sfa14-backup/pre0017 && sudo python3 restore.py`; Metal → PR #106 `sudo rm -rf /Library/GPUBundles/NativeAdrenoMetalV2.bundle && sudo mv /Library/GPUBundles/NativeAdrenoMetalV2.bundle.bak-pr106-20261229 /Library/GPUBundles/NativeAdrenoMetalV2.bundle` (or `.bak-20261229` for older).
- Ubuntu build host: sleep/suspend/hibernate/hybrid-sleep unmasked back to `static`, `idle-delay=300`.

## Other runtime components not in this patch series

- **Metal bundle (PR #106 + upstream `287888c` fixes + #123 bicubic)**: `NativeAdrenoMetalV2.bundle` at `/Library/GPUBundles/NativeAdrenoMetalV2.bundle`, exe SHA256 `72244fea56807dfb2d83066d12617fc38ea15d418c6f0d66fff73df1b6c96b5e`; previous PR #106 build (`7ae34c88…`) kept at `NativeAdrenoMetalV2.bundle.bak-pr106-20261229`, older bundle at `NativeAdrenoMetalV2.bundle.bak-20261229`. Verified with the probes listed above; Weather and HEIC/Preview work. `com.apple.MTLAssetUpgraderD` remains disabled in the user GUI domain (bundle lacks `targetDeviceArchitecture`, upstream PR #56).
- **`/usr/local/bin/sfa14-hdmi`** (`on|off|tpg|status`) and **`/usr/local/bin/sfa14-display`** (candidate DP0 tool) helper scripts.
- **`org.sfa14.audio.plist`** auto-starts the audio graph on boot; `com.x1e.vt-encoderd`, `org.x1e.bluetool`, `org.x1e.wifi.supplicant`, `com.x1e.smc-enable` are the standard upstream LaunchDaemons from 0001/0004–0006.
- **Ubuntu side (not macOS)**: sleep/suspend/hibernate/hybrid-sleep restored to `static`, `idle-delay=300` (was temporarily masked during overnight work).
