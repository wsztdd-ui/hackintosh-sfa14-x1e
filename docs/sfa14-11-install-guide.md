# Acer Swift 14 AI (`SFA14-11`) — macOS 27.3 (`26C62`) Installation Guide

End-to-end steps and fixes for running native macOS 27.3 (`26C62`) via `sqlsec/Snapdragon-Hackintosh` + `Droid-VM/macOS-DroidVM` (`xnu-12377`) alongside Fedora on **Acer Swift 14 AI (`SFA14-11`, `QX326 gen4`, Snapdragon X Elite `X1E-78-100`, 32 GB RAM)**.

> **Secrets rule:** Never commit or share `X1E_SERIAL`, `X1E_MLB`, or `X1E_ECID` from `config/machine.env` (keep mode `600`).

---

## 1. Hardware & Disk Layout

- **Device:** Acer Swift 14 AI `SFA14-11 2.0` (`DT: acer,swift-sfa14-11, qcom,x1e78100, qcom,x1e80100`)
- **CPU:** 12 cores (3×4 clusters), `paca`/`pacg` enabled (`QARMA5`, EL0 PAC round-trip passed, no `arm64.nopauth`)
- **Storage:** Kingston `OM8PGP4` NVMe (`0x2646:0x501b` behind PCIe6 root port `0x01bf8000`)
- **Wi-Fi / BT:** Qualcomm WCN7850 (`0x17cb:0x1107` rev 01)
- **Display:** eDP panel `2560x1600` (Acer UEFI GOP reports `1360x779`, `DPU INTF_5`)
- **Fingerprint (Fedora):** Realtek USB2.0 Finger Print Bridge MoC (`3274:9003`), natively supported by `libfprint-1.94.100` / `fprintd-1.94.5` (`authselect` `with-fingerprint`)

### `/dev/nvme0n1` partition table

| Partition | LBA Range | Size | Type / Role |
| --- | --- | --- | --- |
| `nvme0n1p1` | `2048..1230847` | `600 MiB` | FAT32 ESP (`XXXX-XXXX`, `/boot/efi`) |
| `nvme0n1p2` | `1230848..5425151` | `2.00 GiB` | ext4 (`/boot`) |
| `nvme0n1p3` | `5425152..424855551` | `200.00 GiB` | Btrfs (`/`, `/home`) |
| `nvme0n1p4` | `424855552..1999382527` | `750.79 GiB` | Apple APFS `macOS` (`7C3457EF-0000-11AA-AA11-00306543ECAC`) |
| `nvme0n1p5` | `1999382528..2000408575` | `501 MiB` | Apple Silicon boot `iSC` (`69646961-6700-11AA-AA11-00306543ECAC`) |

Ring buffer / safe NVMe bounds for `config/machine.env`:
- `X1E_NVME_SAFE_FIRST=424855552`
- `X1E_NVME_SAFE_LAST=2000408575`
- `X1E_NVME_LOG_RING_LBA=2000406528`

---

## 2. Fedora Host Firmware Fixes (`sfa14`)

From the extracted Acer driver package (`probe/hackintosh/sfa14/SFA14-11_Drivers/`), install DSP/GPU firmware into `/lib/firmware/qcom/x1e80100/ACER/SFA14-11/` (`0644 root:root`, then `restorecon`):

- `qcadsp8380.mbn`, `adsp_dtbs.elf`, `adspr.jsn`, `adsps.jsn`, `adspua.jsn`, `battmgr.jsn`
- `qccdsp8380.mbn`, `cdsp_dtbs.elf`, `cdspr.jsn`, `qcvss8380.mbn`, `qcdxkmsuc8380.mbn`

Start `remoteproc0` (`adsp`) and `remoteproc1` (`cdsp`) to verify battery reporting (`UPower`/sysfs).

Decompress Fedora `.xz` firmware needed by the kernel-collection build (`make-wifi-addon.py` and GPU blobs):
- `/lib/firmware/qcom/gen70500_{gmu.bin,sqe.fw}`
- `/lib/firmware/ath12k/WCN7850/hw2.0/*.bin` (`amss.bin`, `m3.bin`, `board-2.bin`)
- `/lib/firmware/qca/{hmt,hpbt,msbt,nvm_hmt}*`

*(Optional: run `sudo dracut --force` later to bake `adsp`/`cdsp` firmware into the Fedora initramfs.)*

---

## 3. macOS 27.3 (`26C62`) Disk Image & Trustcache (on Mac)

1. Download the restore IPSW (`26C60` is no longer served by `ipsw.me`, so use `26C62`):
   - `~/Downloads/ipsw/UniversalMac_27.3_26C62_Restore.ipsw`
2. Create the VM disk via `tart`:
   - `tart create x1e-mac --from-ipsw ~/Downloads/ipsw/UniversalMac_27.3_26C62_Restore.ipsw`
3. Clone `AFK-surf/xnulinux` to `~/Workspace/probe/hackintosh/hackintosh-sfa14-x1e/upstream/xnulinux`.
4. Build the disk image & metadata:
   - Run `scripts/mk-macvm-disk.sh` → produces `~/Workspace/probe/hackintosh/macvm-26C62/{mac.img, mac.conf, trustcache.bin}`.
5. Record APFS UUIDs from `mac.conf` into `config/machine.env` on `sfa14`:
   - `X1E_ROOT_UUID` (`Macintosh HD`)
   - `X1E_BOOT_UUID` (`Data` Volume Group)
   - `X1E_APFS_CONTAINER_UUID`
6. Extract `kernelcache.release.VirtualMac2,1` from the `26C62` IPSW and upload to `sfa14`:
   - `~/Documents/Github/xnulinux-dvm/out/kc/kc27.bin`
   - `~/Snapdragon-Hackintosh/build/26C60/kc-26C60-vma2.bin`
7. Build and copy the matching `26C62` trustcache (`451480` bytes, 3 v2 modules, `18805` CDHashes) to:
   - `sfa14:~/Snapdragon-Hackintosh/build/efi/kc-x1e.macho.trustcache`
   - `sfa14:~/Snapdragon-Hackintosh/build/xnu-x1e/26C60/efi/kc-x1e.macho.trustcache`

---

## 4. Fedora Build Environment & Kernel Collection (`sfa14`)

### 4.1 Packages & Repositories
Install Fedora Rawhide build tools (`clang`, `lld`, `llvm`, `llvm-devel`, `gcc-c++`, `patch`, `gdisk`, `libuuid-devel`, `ninja-build`, `cmake`, `meson`, `nasm`, `openssl-devel`, `zlib-ng-compat-devel`, `autoconf`, `automake`, `libtool`, `glslang`, `unifdef`, `tcsh`, `pax`, `libbsd-devel`, `ccache`, `apfs-fuse`).

Symlink LLVM for hardcoded Debian paths:
```bash
sudo ln -sfn /usr/bin /usr/lib/llvm-21/bin
```

If using a local HTTP proxy (`http://127.0.0.1:12321`), set `http_proxy`/`https_proxy` for `dnf`/downloads (do not use `127.0.0.1` inside bridged containers without `--network=host`).

### 4.2 `macOS-DroidVM` & `Snapdragon-Hackintosh` Setup
1. Clone `Droid-VM/macOS-DroidVM` to `~/Documents/Github/xnulinux-dvm` and sync `~/Snapdragon-Hackintosh/`.
2. Run `./tools/fetch-refs.sh` and `./tools/build-unixnu-efi.sh` (produces `UniXNU.efi`, `DarwinBoot.efi`, `HelloPayload.efi`).
3. In `macOS-DroidVM` `scripts/setup-env.py` (`gunyah_mk()`), apply Fedora `aarch64` fixes:
   - Replace `/usr/lib/x86_64-linux-gnu/libbsd.a /usr/lib/x86_64-linux-gnu/libmd.a` with `-lbsd -lmd`
   - Add `-D__arm64__=1`
   - Add `-fsigned-char` to `LINUX_HOST_CFLAGS` (fixes `SETUP/decomment` infinite loop on `aarch64`)
4. Skip Darling/AppleClang (`darling-mldr` is x86_64-only) and use `toolchains/linux/bin26/` directly.
5. Pin `~/Documents/Github/xnulinux-dvm/out/k27/xnu` to commit `2681bf7`.
6. Run `prepare-ath12k.sh` and `prepare-tree.sh` (all 44 XNU patches `0001`–`0044`).

### 4.3 `SFA14-11` & `26C62` Patches
1. Replace `LENOVO/83ED` → `ACER/SFA14-11` in:
   - `tools/stage1-kc/build-kc-x1e.sh`
   - `tools/stage1-kc/native-video/X1EVpu33Engine.h`
   - `tools/stage1-kc/native-cdsp/X1ECdspService.cpp`
   - `tools/stage1-kc/native-cdsp/X1ECdspPas.h`
2. In `build-kc-x1e.sh`, skip the strict `26C60` SHA-256 check when `X1E_MACOS_BUILD=custom`.
3. **Critical `ArmCpu::start()` boot panic fix** in `~/Snapdragon-Hackintosh/build/xnu-x1e/platform/ArmCpu/ArmCpu.cpp`:
   - Move `setCPUNumber(info.log_id);`, `controller->enableCPUInterrupt(this);`, and `controller->registerInterrupt(...)` **before** `ml_processor_register(...)`.
   - **Why:** In XNU `k27` (`osfmk/arm64/machine_routines.c:1789`), `ml_processor_register()` calls `processor_boot()` → `ArmCpu::initCPU(true)` → `enableGic()` / `enableCPUTimeBase(true)`. Without installing `cdp->interrupt_handler` first, CPU 0 hits `PAC failure from kernel with IA key while branching to x8 at pc _sleh_irq+0x38` (`x8 = 0`, `x17 = 0xd36`).
4. Ensure `ArmCpu-x1e-16cpus.patch` changes are applied (especially `(mpidr & 0xffffff) != (affinity & 0xffffff)` and `ARMCPU_SMP_SLOTS 16`).

### 4.4 Build & Deploy Kernel Collection
```bash
cd ~/Snapdragon-Hackintosh
X1E_KC_PROFILE=26C60 X1E_MACOS_BUILD=custom ./tools/stage1-kc/build-kc-x1e.sh
sudo ./tools/deploy-esp.sh --kc-profile 26C60 --no-bootnext
```

---

## 5. GRUB Boot Entry (`sfa14`)

Because `efibootmgr` reports `EFI variables are not supported on this system` on `sfa14`, add a GRUB chainload entry in `/etc/grub.d/40_custom`:

```text
menuentry "macOS (UniXNU / Snapdragon X Elite)" --class macosx {
    insmod part_gpt
    insmod fat
    search --no-floppy --fs-uuid --set=root XXXX-XXXX   # replace with your ESP UUID (blkid)
    chainloader /EFI/UniXNU/UniXNU.efi
}
```

Then regenerate GRUB config:
```bash
sudo grub2-mkconfig -o /boot/grub2/grub.cfg
```

> **Boot default policy:** Keep **Fedora** as the persistent GRUB default (do **not** configure GRUB to follow/save the last booted OS via `grub2-set-default`), because macOS cannot toggle `grubenv` back to Fedora. Use one-shot `sudo grub2-reboot "macOS (UniXNU / Snapdragon X Elite)" && sudo reboot` from Fedora when booting into macOS.

---

## 6. Build & Install Metal GPU Bundles (on Mac)

On macOS 27.3, `WindowServer` (`SkyLight`: `__WSSystemCanCompositeWithMetal_block_invoke`) calls `abort()` if `/Library/GPUBundles/` is empty. Both `macos-safe` and `macos` require a Metal bundle installed on the **Data** volume.

### 6.1 Install Mac Build Tools
```bash
brew install meson ninja pkgconf bison flex glslang zstd python3 rustup llvm@22
brew unlink spirv-tools
rustup toolchain install nightly --profile minimal --component rust-src
rustup toolchain install 1.100.0 --profile minimal
rustup default nightly
rustup toolchain install nightly-2026-11-03-aarch64-apple-darwin --profile minimal --component rust-src
```

### 6.2 Build `NativeAdrenoMetalV2.bundle` (Adreno X1-85, 90 Hz)
Clones `UniXNU/NativeMetal` (`f884d7e` + `v59` + `compat` patches) and `Mesa` (`85fda3b` + `ir3` patch) into `~/x1e-native-metal/`, builds the `arm64e` static Mesa archives, compiles Rust FFI + `air-to-nir` + `pm4-a740` + `NativeAdrenoMetalV2.mm`, runs `rust-pac-rewrite.py`, and signs `~/x1e-native-metal/build-bundle/NativeAdrenoMetalV2.bundle` (`~14M`, zero Vulkan/LLVM deps).

### 6.3 Build `XnuCpuMetal.bundle` (CPU Metal, `macos-safe`)
From `~/Workspace/probe/hackintosh/hackintosh-sfa14-x1e/upstream/xnulinux/gpu/xnu-cpu-metal`:
```bash
bash scripts/fetch-sources.sh
bash scripts/setup-deps.sh
bash scripts/build-vkloader-arm64e.sh
bash scripts/build-lavapipe.sh && bash scripts/build-m2v.sh
bash scripts/build-llvm-arm64e.sh
bash scripts/build-lavapipe-arm64e.sh && bash scripts/build-m2v-arm64e.sh
bash scripts/build-bundle-universal.sh
```
Output: `dist/XnuCpuMetal.bundle` (universal `arm64` + `arm64e`).

### 6.4 Install Both Bundles into `mac.img`
Run on the Mac (uses `sudo` for APFS ownership):
```bash
bash ./scripts/install-metal-bundles.sh
```
This installs into the `Data` volume (`<Data-Volume-UUID>`, redacted):
- `/Library/GPUBundles/XnuCpuMetal.bundle` (`root:wheel`)
- `/Library/GPUBundles/NativeAdrenoMetalV2.bundle` (`root:wheel`, strictly codesigned)
- `/Library/GPUBundles/NativeAdrenoMetal.publish` (`0644 root:wheel`)

Then copy/flash the updated `mac.img` back to `/dev/nvme0n1p4` (and `iSC` if recreated) on `sfa14`.

---

## 7. Diagnostics & Known Open Items

- **Fetch XNU kernel log from Fedora:**
  ```bash
  cd ~/Snapdragon-Hackintosh && sudo ./tools/fetch-xnu-log.sh
  ```
- **Read macOS crash reports from Fedora (read-only):**
  ```bash
  sudo mkdir -p /mnt/macos-data
  sudo apfs-fuse -v 4 /dev/nvme0n1p4 /mnt/macos-data
  sudo ls -lt /mnt/macos-data/root/Library/Logs/DiagnosticReports/
  sudo umount /mnt/macos-data
  ```
- **Known harmless messages:** `acm_fastsim = 0xffffffff not found`, `insecure_hpr = 0x0 not found`.
- **Open secondary issue:** `locationd` crashes with `EXC_ARM_PAC_FAIL at 0x00000000dac11a30` in `_dispatch_lane_serial_drain + 212` (`PAC_EXCEPTION`, code `261`) — investigate after reaching the desktop.


---

## 10. SFA14-11 Hardware Audit & Board Patchset

All board-specific modifications are tracked cleanly in this repository under `patches/` and `scripts/`:

- **`patches/0001-sfa14-11-snapdragon-hackintosh.patch`** (against `sqlsec/Snapdragon-Hackintosh` `c0d3d987`):
  - **Display (`BOE 0x0a92`, `2560x1600` 8-bit IPS LCD, GOP `1360x779 @ 60 Hz`):** sets `--display-gamut sRGB` in `build-kc-x1e.sh`, `ideal-screen-colorspace="sRGB"` in `build_x1e_adt.py`, and `DefaultColorSpaceIsSRGB=kOSBooleanTrue` in `X1EGopDisplay.cpp` (prevents `WindowServer` `mtlFmt=550` `'b3a8'` abort).
  - **USB controllers (`X1EUsbXhci.cpp`):** switches probed DWC3 controllers from Yoga 83ED (`0x0A000000`, `0x0A600000`, `0x0A800000`) to SFA14-11's actual active controllers (`0x0A200000` SID `0x14E0`, `0x0A400000` SID `0x1400`, `0x0A600000` SID `0x1420`), enabling both USB-C ports, USB-A ports, and the internal USB UVC camera (`1bcf:28c4`).
  - **Acer firmware paths:** updates `build-kc-x1e.sh` (ZAP), `X1EAdspPas.h`, `X1EFastRpcCore.c`, `X1EFastRpcStd.h`, `X1ECdspPas.h`, `X1ECdspService.cpp`, and `X1EVpu33Engine.h` from `LENOVO/83ED` to `ACER/SFA14-11`.
  - **Boot config (`config/unixnu.toml`):** 60 Hz entries with `-v vc-text=1`, `x1e-dpu-10bit=0`, `x1e-dpu-flip=0` (Entry 0 GOP scanout) and `x1e-dpu-flip=2` (Entry 1 zero-copy flip), `x1e-touch-native=2` removed (no touchscreen).
- **`patches/0002-armcpu-irq-init-order.patch`:** fixes `ArmCpu::start()` early `_sleh_irq+0x38` IA-key PAC panic on XNU `k27` by registering CPU interrupts before `ml_processor_register()`.
- **Offline Data-volume setup (`scripts/patch-mac-img-data.sh`):**
  - Writes `CAEnableFramebufferCompression=0`, `CAEnableIOSurfaceCompression=0`, and `CAEnableDeepFramebuffer=0` to both `/Library/Preferences/com.apple.windowserver.plist` and `/Library/Preferences/.GlobalPreferences.plist` (required to avoid black screen on native GPU and `XcmTexture syncToIOSurface` `SIGSEGV` on CPU Metal).
  - Installs ad-hoc signed `x1e-absentd` to `/usr/local/libexec/x1e-absentd`.
  - Copies `/lib/firmware/qcom/x1e80100/ACER/SFA14-11/*` into `/private/var/firmware/qcom/x1e80100/ACER/SFA14-11/`.

---

## 11. Current Status & Open Issues (2026-12-26)

### Working & Verified Persistent on `sfa14-mac`
- **macOS 27.3 (`26C62`)**, 12 cores, `2560x1600 @ 60 Hz`, `NativeAdrenoMetalV2`, `X1EBacklight`, Wi-Fi (`en0` via `x1e-wpa_supplicant`).
- **USB-A Ports & External USB 3.0 Storage (`0x0A400000`, `usb_mp`):** Fixed with patches `0004` (align `kControllers[]` so `usb-host1` = `0x0A600000` / `bus 2` and `usb-host2` = `0x0A400000` / `bus 3`), `0005` (multi-port `regWrite32` U3-suspend block & `usbU3GuardianThread` for 4-port `usb_mp`), and `0006` (`X1EHubResume::child()` root ports `1..8`). Both internal Genesys hubs (`05e3:0610` USB 2.1 + `05e3:0626` USB 3.1) and external USB 3.0 disks (`/dev/disk3`) enumerate and mount cleanly.
- **Audio Auto-Start (`org.sfa14.audio.plist`):** Installed on `sfa14-mac`; 4× WSA8845 speakers + VA DMIC auto-start at boot (`st=70 err=0 gpr(st=0x0)`).
- **Bluetooth (WCN7850):** `org.x1e.bluetool` (`x1e-bluetool`) + `com.apple.bluetoothd` enabled (`com.apple.BlueTool` disabled); controller `On` (`XX:XX:XX:XX:XX:03`, redacted), persists across reboot, pairs/connects A2DP headphones.
- **Battery Charge Limit (80%):** `/Library/LaunchDaemons/org.sfa14.batterylimit.plist` sets `debug.x1e_batt_limit=8075`, persists across reboot.
- **Power Profile & Control App:** `/Library/LaunchDaemons/org.sfa14.powerprofile.plist` and `SFA14 Control` v1.1.0 (`/Applications/SFA14 Control.app`).

### Open / WIP Hardware Issues
- **3.5mm Headphone Jack (`WCD9385`, High Priority):**
  - Not implemented in `X1EAudioEngine.h` (`swr0`/`swr2` speakers only). Topology IDs extracted from `/lib/firmware/qcom/x1e80100/X1E80100-ACER-SWIFT-14-tplg.bin.xz`: `RX_CODEC_DMA_RX_0` (`0x4007`), `TX_CODEC_DMA_TX_3` (`0x4019`). Full porting notes in [wcd9385-jack-notes.md](wcd9385-jack-notes.md).
- **USB4 / Thunderbolt (`X1E_USB4=1`, Medium Priority):**
  - Chinese SKU has **1 USB-C / USB4 port** (`connector@0`, `usb_1_ss0` / `0x0A600000`, `SID 0x1420`) behind a **Parade `PS8830` retimer @ `i2c3:0x08`**.
  - With patch `0004`, `X1EUsbManager` reports `X1EUsb4XhciReserved = Yes` and PMIC GLINK Type-C PAN (`debug.x1e_typec_pan=1`) detects TB3 dock attach/detach (`p0: o=0,m=1` ↔ `o=2,m=0`). However, `X1EUsb4` does not yet program `PS8830` into USB4/TBT3 mode (`hp=0/0`, `conn=0`), and mainline Linux DTS does not enable X1E80100 USB4 NHI yet either. Boot without `x1e-usb4=1` for normal USB-C 3.x host mode.
- **HDMI (`card1-HDMI-A-1`, Low Priority):**
  - `mdss_dp2` + `usb_1_ss2_qmpphy` → autonomous `asl-tek,cs5263` DP-to-HDMI bridge (HPD `gpio126`). Requires `mdss_dp2` wiring in macOS.
- **Internal Webcam (`usb_2` @ `0x0A200000`, `1bcf:28c4`, Low Priority):**
  - Publishes `usb-host0` nub (`ports=1`, `snpsid=0x5533330a`, `CCS=1`), but `AppleUSBXHCI` leaves `cmd=0 dcbaap=0` and detaches on the 1-port USB2-only controller.
- **Wi-Fi Auto-Connect Note:**
  - With `x1e-wifi-aj=0` and an empty `/usr/local/etc/x1e-wifi/wpa_supplicant.conf`, Wi-Fi waits for manual join via System Settings (99-channel scans take ~3s). Adding a `network={ ssid=... psk=... }` block to `wpa_supplicant.conf` (`chmod 600`) enables instant boot-time auto-connect.
- **Known Architectural / Toolchain Limits:**
  - **No hardware virtualization** (`kern.hv_support` absent; Gunyah holds EL2, XNU runs at EL1).
  - **No safe in-place macOS OTA** (static trustcache + KC tied to IPSW).
  - **Initial install / full OS upgrade requires an Apple Silicon Mac** (`tart`, `hdiutil`/`diskutil`, `xcrun`/`codesign`); daily kernel/kext/ESP updates run on Fedora.
  - **GRUB policy:** Keep Fedora as persistent default; set `default` + `timeout = 3` in `unixnu.toml` and use one-shot `sudo grub2-reboot "macOS (UniXNU / Snapdragon X Elite)" && sudo reboot` for hands-free Fedora → macOS boots.
  - **Other:** Sleep disabled (`machdep.x1e_sleep: enable=0`), Realtek fingerprint (`3274:9003`) unsupported in macOS.
