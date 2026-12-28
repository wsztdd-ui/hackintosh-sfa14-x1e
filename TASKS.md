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
- [x] `scripts/apply-patches.sh` applies the full series cleanly from `c0d3d98` (verified)

## In progress / next

- [ ] Promote the 0016 test KC to the default `macos` slot (user decision; needs Ubuntu/ESP write)
- [ ] Restore Ubuntu temporary sleep masks (`unmask sleep.target suspend.target hibernate.target hybrid-sleep.target`, `idle-delay 300`)
- [ ] Webcam frame rate: ~20 fps vs 30 fps nominal (`packetDropInvalidDataPayloadCount` ≈ 40%); diagnose
- [ ] USB-C DP0 external display: merge upstream PR #60 / 2-lane docks + link-training fix
- [ ] USB4 / Thunderbolt 3: port upstream USB4 commits (`f8f8f0b3`, etc.) + PRs #132/#133
- [ ] Pick upstream commits after `c0d3d98` (76 commits to 2026-12-28): compact menu bar for 26C62, Wi-Fi/apsd/iCloud Photos, battery, USB throughput, Metal fixes (#136/#147/#123/#125/#103)
- [ ] 3.5mm WCD9385 headphone jack (macOS driver) — [notes](docs/wcd9385-jack-notes.md)
- [ ] macOS fingerprint reader (no driver), sleep/wake, 80% charge-limit LaunchDaemon (not installed)
- [ ] Metal remaining gaps: `mtlFmt=543` YCbCr video surfaces (PR #75), ASTC unmapped, `MTLBinaryArchive` (`targetDeviceArchitecture`, PR #56)
- [ ] Ubuntu side tests still open: speaker listening, internal mic recording, 3.5mm plug, `fprintd-verify`
