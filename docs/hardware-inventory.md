# Hardware Inventory — `BK-A14` (Acer `SFA14-11`)

Captured via read-only SSH (`PowerShell` / CIM) from `BK-A14` on 2026-12-22.

## System & Firmware

| Field | Value |
| --- | --- |
| Manufacturer | `Acer` |
| Model | `SFA14-11` |
| System Type | `ARM64-based PC` |
| Baseboard | `Acer` / `QX326 gen4` / `V1.3` |
| BIOS Manufacturer | `Acer` |
| BIOS Version | `1.00` (2024-05-27) |
| Secure Boot | `False` (disabled) |
| Installed OS | Fedora 46 (`7.4.0-59.fc46.aarch64`, Windows removed) |
| Physical Memory | `33,626,537,984` bytes (32 GB) |
| DMI Product / DT | `SFA14-11 2.0` / `Acer Swift SFA14-11` (`acer,swift-sfa14-11`, `qcom,x1e78100`, `qcom,x1e80100`) |
| Gunyah EL2 PAC | **PASS** (`paca`/`pacg` on 12/12 CPUs, `QARMA5`, EL0 round-trip verified) |

## CPU

| Field | Value |
| --- | --- |
| Name | `Snapdragon(R) X Elite - X1E78100 - Qualcomm(R) Oryon(TM) CPU` |
| Architecture | ARM64 (CIM code `12`) |
| Cores / Logical | `12` / `12` |
| Max Clock Speed | `3417` MHz |

## Display & GPU

| Field | Value |
| --- | --- |
| Adapter | `Snapdragon(R) X Elite - X1E78100 - Qualcomm(R) Adreno(TM) GPU` |
| Driver Version | `31.0.57.0` |
| Resolution | `2560 x 1600` |
| Refresh Rate | `120 Hz` |

## Storage & Partitions

- **Disk 0**: `KINGSTON OM8PGP41024Q-A0` (1 TB NVMe, reported size `1,024,203,640,320` bytes)

| Partition | Type | Mount | Label | Filesystem | Size | Free |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | EFI System | `/boot/efi` | — | FAT32 | `600 MiB` | `492 MiB` |
| 2 | Linux filesystem | `/boot` | — | ext4 | `2 GiB` | `1.3 GiB` |
| 3 | Linux filesystem | `/`, `/home` | `fedora` | btrfs | `200 GiB` (shrunk from `951.3 GiB`) | ~`194 GiB` |
| 4 | Apple APFS | — | `macOS` | — | ~`750.8 GiB` | unformatted |
| 5 | Apple iSC | — | `iSC` | — | `501 MiB` | unformatted |

PCI IDs (from live `lspci -nn`):
- NVMe controller: `2646:501b` (Kingston OM8PGP4, DRAM-less)
- Wi-Fi controller: `17cb:1107` rev `01` (Qualcomm FastConnect 7800 / WCN7850)

## Networking, Audio & Peripherals

| Subsystem | Device | Details |
| --- | --- | --- |
| Wi-Fi | Qualcomm FastConnect 7800 Wi-Fi 7 HBS | MAC `XX:XX:XX:XX:XX:01` (redacted), interface `WLAN` |
| Bluetooth | Qualcomm FastConnect 7800 Dual Bluetooth Adapter | PAN MAC `XX:XX:XX:XX:XX:02` (redacted) |
| Audio | Qualcomm Aqstic Audio Adapter Device | `ACPI\QCOM0D04\0` (BT ACX transport) |
| Camera | PC Camera | `USB\VID_1BCF&PID_28C4&MI_00` |
| Biometric | Realtek Moc Fingerprint | `USB\VID_3274&PID_9003` |

## Notable Qualcomm Platform ACPI Devices

- USB4 Host Router: `ACPI\QCOM0C6D`
- IOMMU / SMMU: `ACPI\QCOM068F`, `ACPI\VEN_QCOM&DEV_0C09` (`SUBSYS_CRD08380`)
- PMIC / SPMI / GPIO: `ACPI\QCOM0C2B`, `ACPI\QCOM0C0B`, `ACPI\QCOM0C0C`, `ACPI\QCOM0C2D`, `ACPI\QCOM0C8E`
- Peripheral Image Loader / PD Service Registry: `ACPI\VEN_QCOM&DEV_06E0`, `ACPI\VEN_QCOM&DEV_06DF`
- Secure Processor / FastRPC: `ACPI\QCOM0C8D`, `ACPI\QCOM0C5C`
- Fan EC Interface: `ACPI\QCOM0D05`
- I2C Buses: `ACPI\QCOM0C10` (instances 1, 2, 4, 5, 6, 8, 9)
- Thermal / DCVS / Core Parking Policies: `ACPI\QCOM0CF2`–`QCOM0CFC`

## Host Tooling Detected on `BK-A14`

- `wsl.exe` (`C:\WINDOWS\system32\wsl.exe`)
- `git.exe` (`C:\Program Files\Git\cmd\git.exe`)
- Not currently installed on PATH: `qemu-system-x86_64`, `qemu-system-aarch64`, `docker`
