# Tasks — Acer `SFA14-11` (`BK-A14`)

Based on [sqlsec/Snapdragon-Hackintosh](https://github.com/sqlsec/Snapdragon-Hackintosh) (`c0d3d98`).
Status as of **2026-12-29**; patch details and evidence: [docs/PATCHES.md](docs/PATCHES.md).

## Completed

- [x] Hardware / ACPI inventory; GPT, ESP and boot-menu backups (Ubuntu `/root/sfa14-backup/`, `work/…` archives)
- [x] Dual-boot: Ubuntu 26.04 (rescue + build) + macOS 27.3 (26C62) on internal NVMe; GRUB menu with 5 entries
- [x] Build chain on Ubuntu (`llvm-21`, KDK 25F84, XNU 12377.121.6 + patches, `KC_ONLY=1` ~28 s)
- [x] Native 2560×1600 sRGB display + PMIC LPG PWM backlight (`0001`, `0003`)
- [x] Keyboard / clickpad (`0001`), NVMe APFS + iSC, Wi-Fi (`x1e-wpa_supplicant`), Bluetooth (`x1e-bluetool`)
- [x] Speakers + DMIC auto-start (`org.sfa14.audio.plist`), coreaudiod workgroup fix (`xnu/0014`)
- [x] USB-A multiport (bus map `0004`, U3 suspend `0005`, hub resume `0006`)
- [x] HDMI output on Acer's DP2 path (`0007`, `0009`, `0010`; `sfa14-hdmi on`, 2560×1440@75 Hz mirror)
- [x] USB-C DP0 to EDID/DPCD (`0007`, `0012`); link training still fails (needs upstream PR #60)
- [x] Internal webcam `1bcf:28c4` in Photo Booth (`0008`–`0016`; verified 2026-12-29)
- [x] Stats → Sensors via AppleSMC keys (`0015a`)
- [x] Metal bundle PR #106 installed (Weather fixed, mip probes PASS); `MTLAssetUpgraderD` disabled
- [x] SFA14Control v1.2.0 (zh-CN) installed; source synced to `apps/SFA14Control`
- [x] `scripts/apply-patches.sh` applies the full series cleanly from `c0d3d98` (verified, including 0017; idempotent)
- [x] 2026-12-29 14:50: 0016 promoted to default `macos` slot (user approved; backup `/root/sfa14-backup/pre-promote0016`)
- [x] 2026-12-29: Ubuntu sleep masks restored (`static` ×4, `idle-delay=300`)
- [x] 0017 upstream sync (`0017`: compact menubar 26C62, Wi-Fi scan-cache notify + en0 LQM, battery signed rates/stale time, DCVS clamp, `dasd` un-deny, USB `9c90cd18` Rx quirk + 250 µs IR1 polling) built, deployed to `macos-test`, accepted (9/9 host tests, PAC/verify OK, KC `92672fae…`)
- [x] P1 Metal bundle sync: PR #106 + upstream `287888c` x1e-fixes + `#123` bicubic (`72244fea…`) built and installed; 6 probes PASS; Weather/HEIC/Preview OK; old PR #106 bundle kept as `.bak-pr106-20261229`
- [x] 4C read-only macOS debug audit (no P0; 9 P1 items catalogued in `docs/PATCHES.md`)
- [x] Upstream commits after `c0d3d98` partially picked: P0 sync + USB throughput + Metal fixes (`287888c`); remaining scope tracked below

## In progress / next

- [ ] Reboot once into `macos-test` (0017) so WindowServer/all GUI processes load the new Metal bundle globally
- [ ] Investigate `debug.x1e_memlat_status` (`fail=2/18 rc=-6`, boot-arg `x1e-memlat=1`)
- [ ] `endpointsecurityd` 30 s retry loop (no ES kext; runs=22/exit 35) — evaluate disabling or accept
- [ ] Apple ID / iCloud path (`akd` BAA XPC 4097, `cloudd` no backing account) and `mobileassetd` `CSSMERR_CSP_VERIFY_FAILED` (hackintosh root-of-trust limitations)
- [ ] `networksetup -getairportnetwork en0` airport compat ioctl gap; `dasd` PerfPowerTelemetry startup noise (~10k lines/8 s)
- [ ] Webcam remaining ~9.1% `packetDropInvalidDataPayloadCount` (frame decode 182/182, ~31.8 fps OK)
- [ ] USB-C DP0 external display: merge upstream PR #60 / 2-lane docks + link-training fix
- [ ] USB4 / Thunderbolt 3: port upstream USB4 commits (`f8f8f0b3`, etc.) + PRs #132/#133
- [ ] 3.5mm WCD9385 headphone jack (macOS driver) — [notes](docs/wcd9385-jack-notes.md)
- [ ] macOS fingerprint reader (no driver), sleep/wake, 80% charge-limit LaunchDaemon (not installed)
- [ ] Metal remaining gaps: `mtlFmt=543` YCbCr video surfaces (PR #75), ASTC unmapped, `MTLBinaryArchive` (`targetDeviceArchitecture`, PR #56)
- [ ] Ubuntu side tests still open: speaker listening, internal mic recording, 3.5mm plug, `fprintd-verify`
