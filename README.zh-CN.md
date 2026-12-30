# hackintosh-sfa14-x1e

[English](README.md) | **简体中文**

**Acer Swift 14 AI（非凡 Go Pro AI / `SFA14-11`，`QX326 gen4`）** 专属的 **原生裸机 macOS 27.3（`26C62`）** 移植仓库，搭载高通 **Snapdragon X Elite（`X1E-78-100`，32 GB）**。

本仓库作为干净、可复现的补丁集与工具层，构建在 **[sqlsec/Snapdragon-Hackintosh](https://github.com/sqlsec/Snapdragon-Hackintosh)** 之上（基于验证基线提交 `c0d3d9870e02ab16f64d8cd9a497426002b2ec89`）。

> [!WARNING]
> **实验性项目。** 切勿提交 `config/machine.env`、序列号/MLB/ECID、设备 MAC/UUID 或原厂固件二进制。部署时务必使用 `--no-bootnext`，保留 Linux/GRUB 救援环境，且**严禁在 macOS 内直接写 ESP 分区**。

> [!IMPORTANT]
> **关于启动参数 `-v vc-text=1` 的硬性要求：** 切勿在 `unixnu.toml` 中同时删除 `-v` 与 `vc-text=1`。上游 XNU `0003`/`0004` 补丁仅在文本控制台启用时才会将 `x1e_console_ready` 置为 `true`；若两者都去掉，`x1e_is_early_boot()` 会永久保持为真，导致内核首个正常页缺页被早期红屏（`0xE5...`）误拦截并触发重启。

---

## 核心进展亮点（截至补丁 `0027d` 与 Metal `0020`，2026-12-30）

- **3.5mm 耳机孔（`WCD9385`）实机验收通过（`0023a` + HAL v2.1）**：开启 `x1e-hp=1` 后支持耳机播音、视频播放、连续 4 次热插拔闭环（`bad=0`、`err=0`、`misses=0`，CoreAudio 在 `Headphones + Headset Microphone` 与 `Built-in Audio` 间自动切换），且耳麦硬件 DMA 采音实测有信号（`peak=1215`）。
- **100% 纯黑干净 `-v` 跑码开机（`0022b` + `0023b` + XNU `0053`）**：延迟原分辨率 VIG 切换至首帧 swap、清除 UEFI 残留显存色块，并去掉 XNU 副核黄橙色启动彩条——保留 `-v vc-text=1` 的同时彻底消除开机花屏。
- **USB-C DP0 LTTPR 镜像与暖重启自愈（`0022a` + `0023c` + `0024d/e/f`）**：打通 Parade `PS8830` LTTPR 透明模式链路训练（`HBR1 2.7G×4` / `HBR2 5.4G×4`），点亮 `SKY 28U1` 外屏镜像；`0024d` 活时钟 `DP_SW_RESET` 已真机验证可清掉暖重启 `MAINLINK_READY=0x8001` 残留，`0024e` `parkD` 安全释放零 AHB 挂起。
- **续航与低功耗 Tier-A/B + PCIe ASPM Stage 0（`0023d–g`、`0024a/b`、`0025a`）**：IOMFB 去 YUV（`0023d`）、NVMe 增量 klog + APST（`0023e`）、WCN7850 Wi-Fi 省电（`0023f`）、电池/负载时钟联动省电（`0024a`，`debug.x1e_saver` 自动联动 NVMe APST 与 Wi-Fi PS 并受 `0021` 温控封顶保护）、USB-C xHCI 真中断驱动（`0024b`，`usb-host1` INTID 387），以及只读 PCIe ASPM 能力采集（`0025a`，`wrCnt=0`）。
- **内屏原生 120 Hz + DPU 零拷贝 `flip=2` + SoC 三档温控（`0018`–`0021`）+ Metal `0020`**：BOE `0x0a92` 原生 `2560×1600 @ 120.00 Hz`（`x1e-dpu-90hz=2`）、`flip=2`（`0` 回退 / `0` 欠载）、`debug.x1e_power_profile`（日常 `51–58.5°C` / `0 RPM` 停转）及 `NativeAdrenoMetalV2.bundle`（`e2472811…`）。
- **独立双屏扩展实机通过 + 双屏稳定性修复（`0026a`–`0026e`）**：USB-C DP0 独立扩展（`x1e-ext=1`）已与内屏 120 Hz 共存点亮 `SKY 28U1` `2560×1440 @ 60 Hz`，**外屏鼠标零白闪**（`0026d`：`debug.x1e_ext_cursor_park=1`，`DMA_1` 停泊 + `CTL_1 fc=80002`），**UEFI 左上 `640×366` 黑块彻底消失**（`0026e`：`dpuClearStaleExternalCtls` 清掉残留 `CTL_4`，`stale=0x10`），无 GPU Hang（`X1EExternalUnderrun=No`、`Skips=0`、`WindowServer` ~1.3% CPU）。同时合入 PS8830 `0x85` + swing 错误传播 + EDID 面板上限 `1600`（`0026a`）、功耗档冷却/AC 修复（`0026b`）与按需双屏诊断环（`0026c`，普通槽不分配）。
- **真实 S2Idle 休眠 + WCN7850 MHI M3 深睡闭环（`0027a`–`0027d` + `xnu/0054`–`0056`、`0058`、`0059`）**：`0058`（改编自 Tinnci PR #92 `0cef8ab`）修复 Linux clang `arm64e` 下 `OSMemberFunctionCast` 覆盖检测（`fPCDFunctionOverride=true`），恢复 `IOPMrootDomain::powerChangeDone()` 与 `IOCPUSleepKernel()`；`0054` SBSA GWDT v1（`0x1C840000` control / `0x1C850000` refresh，`iidr=0x71010070`）、`0055` park 状态机、`0056` sysctl 卫生、`0059` Stage 4 有界 HPPIR1 等待。`0027a`–`0027c`（PR #95 / #113 / #93）屏蔽 WCN7850 `INTID 173`、`kPower` 幂等、GPIO92 睡眠过渡期开盖通知；`0027d` 完成 MHI M3 深睡（wifi worker 线程串行排队 `nw_wifi_m3_request`、`X1EWifiM3.h` ABI、内存注入 `ath12k_mhi_m3.py`、5/3 次软闩锁、`debug.x1e_wifi_m3_enable`）。`macos-test-sleep` 实机：5 秒 `5001 ms`、30 秒 `30010 ms`、真实合盖 15 秒（`9603 ms`、`lid(3)`、`aborts=0`）与真实合盖 **7.64 分钟**（`458.25 s`、`last_ms=458250`、`total_ms=493263`、`count 4→5`、`last_reason=lid(3)`、`last_irq=1023`、开盖 **0.019 s** 瞬醒）；WCN7850 MHI M3 累计 5/5 零失败/零超时/零误唤醒（`PreSleep 75–97 ms`、`PostWake 10–12 ms`）；`0059` Stage 4 仍在 `tag=49` 退出（高通 GICv3 PPI 27 未读 IAR 锁存，记为硬件确认限制）、Stage 5 `tag=48→56→53` PASS（Oryon `HWCAP2_WFXT=0`）；`0058` 普通重启与完全关机 ACK 均 PASS；12 核、`en0` active 0% 丢包、零新增 `.ips`、`SleepDisabled=1` 已恢复。**不夸大功耗**：11.6 分钟合盖窗口（`458 s` 实睡 + `240 s` 醒后桌面/采样）耗电 `295 mAh`（`3.35 Wh`），窗口均 **~17.3 W**；深睡降功耗列为 `0028` P0。
- **已知未完项（`0027` 终版后）**：默认 `macos` 保持稳态 `0026`，`0027` 留在测试槽（因为深睡待机功耗仍然偏高）；`x1e-gpu-slumber=0`、Wi-Fi `bme_sleep`/`d3_sleep=0`、副核停在 `WFE`（未做副核电源域 PSCI 断电）导致实测 **11.6 分钟合盖窗口均约 17 W**（`295 mAh / 3.35 Wh`，其中 `458.25 s` 实睡 + `240 s` 醒后桌面/采样），**深睡降功耗（目标 2–3 W 级）是 `0028` 的 P0 项，本版不夸大**。`0028` 其余待办：USB-A `@03100000` 开机枚举重试（指向 eUSB2 repeater `PTN3222` 残留 + `usbRx::lookup` bus3 地址不一致 + U3 PORTSC W1C 掩码）、双屏 `SID: 0x0` 突发、USB-C DP0 音频、USB-C 热插拔重训。ESP 菜单维持 5+2：`macos`（0026）、`macos-0016-fallback`、`macos-safe`、`macos-test`（0027）、`macos-test-sleep`（0027）、`exit`、`reset`。硬件备忘：`GPIO71` 为 SPI17 CS；`INTID 173` 为 WCN7850 `msi0`。

---

## 硬件支持矩阵（`Acer Swift 14 AI` / `SFA14-11` 国行版）

本机实测外部接口布局：**`1× USB-C (0x0A600000)` + `2× USB-A (0x0A400000)` + `1× HDMI (DP2)` + `1× 3.5mm 音频口 (WCD9385)`**（无第二个 USB-C 口）。

| 功能 / 子系统 | 硬件规格 | 当前状态 | 说明 / 追踪 |
| :--- | :--- | :--- | :--- |
| **macOS 启动与 CPU** | Snapdragon X Elite `X1E-78-100`（12 核 Oryon，32 GB） | **正常工作** | 原生 macOS 27.3（`26C62`），`ArmCpu::start()` 中断顺序修复（`0002`），XNU `0014`/`0046`/`0047`/`0049`/`0050`/`0053`；纯黑 `-v vc-text=1` 跑码（`0022b`/`0023b`/`0053`） |
| **SoC 温控与功耗档位** | X1E 调频 + GMU DCVS + `x1e_tsens` + Acer EC（只读） | **正常工作** | `0021` `debug.x1e_power_profile`（`0` 静音 `2.19 GHz`、`1` 均衡 `3.21 GHz`、`2` 性能 `3.42 GHz`，日常 `51–58.5°C` / `0 RPM`）+ `0024a` `debug.x1e_saver` 电池/负载省电自动联动 NVMe APST 与 Wi-Fi PS（零 EC 写入） |
| **GPU 与 Metal** | Adreno X1-85（`3d00000.gpu`，Acer `qcdxkmsuc8380.mbn`） | **正常工作** | `NativeAdrenoMetalV2.bundle`（`0020`，可执行文件 SHA256 `e2472811…`：PR #106 + `287888c` 修复 + `#123` bicubic + PR `#75` YCbCr + PR `#159` 窄行拷贝），`WindowServer` 全局加载；`MTLAssetUpgraderD` 保持禁用 |
| **内屏显示与背光** | BOE `0x0a92`（`NE140QDM-NX2`）`2560×1600 @ 120 Hz` 8-bit sRGB IPS LCD，PMIC LPG PWM ch3（`gpio8`） | **正常工作（120 Hz + `flip=2`）** | 原生 1:1 `2560×1600 @ 120.00 Hz`（`0018`–`0019`，`x1e-dpu-90hz=2`，`60↔120 Hz` 热切 `0` 欠载）+ DPU 零拷贝 `flip=2`（`0` 回退）+ `0023d` IOMFB 去 YUV。注：面板为 8-bit 300 nit，无原生内屏 HDR |
| **NVMe 固态存储** | Kingston `OM8PGP4`（`2646:501b`，`pcie@1bf8000`） | **正常工作** | 原生 APFS + `iSC`；`0023e` 增量 klog（`+20 KB`）+ APST（`states=2`）；`0025a` 只读 ASPM 遥测（`wrCnt=0`；端点 `L1ExitLat=unlimited`，默认保持关闭） |
| **键盘与触控板** | `i2c@b80000` 键盘 `0x3a` / 触控板 `0x2c` | **正常工作** | 按压键修复（`0001`）+ 触控板防误双击停顿修复（`0020` / PR `#146`） |
| **Wi-Fi** | Qualcomm WCN7850（`pcie@1c08000`） | **正常工作** | `x1e-wpa_supplicant`（`en0`），5 GHz 11ax；`0017`–`0020`（`#162`/`#176`/`#158`）+ `0023f` station 省电（`debug.x1e_wifi_ps`）+ `0025a` 只读 ASPM 遥测（`L1ExitLat<=64us`） |
| **蓝牙** | Qualcomm WCN7850（`serial@a98000`） | **正常工作** | `x1e-bluetool` + `com.apple.bluetoothd`，重启后保持可用，A2DP 音频已验；`0023g` `__DATA` 512 B 余量 |
| **扬声器与内置麦克风** | 4× WSA8845（`swr0`/`swr2`）+ VA DMIC0/1 | **正常工作** | 通过 `org.sfa14.audio.plist` 开机自启；`xnu/0014` 修复 `os_workgroup_interval`，消除 `coreaudiod` workgroup 报错（`st=70 err=0`） |
| **3.5mm 耳机孔** | Qualcomm `WCD9385`（`swr1` RX `0x06AD0000` / `swr2` TX `0x06D30000`） | **正常工作（`0023a`，需 `x1e-hp=1`）** | 完整 AudioReach + SoundWire 驱动（`0023a`）+ HAL v2.1（`X1EAudio.driver`，`d628094a…`）：播音、视频、4 次热插拔闭环（`bad=0/err=0/misses=0`）、CoreAudio 自动切换及耳麦硬件 DMA 采音均已真机验证（[笔记](docs/wcd9385-jack-notes.md)） |
| **SMB / NFS 文件共享** | 内核文件系统驱动（`smbfs`、`nfs`） | **正常工作** | 补丁 `0020`（PR `#152`）：`nfs` 开机已加载，`smbfs` 可正常按需加载 |
| **SMC 与传感器** | PMIC + `x1e_tsens` + EC 风扇 | **正常工作** | 补丁 `0015a`：`#KEY` + cmd 8 枚举，CPU/GPU 温度与风扇转速已接入 Stats |
| **电池与充电阈值** | PMIC GLINK 电池 + `debug.x1e_batt_limit` | **正常工作** | 有符号充放电速率解码与断连过期处理（`0017`）；支持通过 `debug.x1e_batt_limit` 或 `SFA14 Control` 运行时限充 |
| **USB-A 接口（×2）** | `usb_mp`（`0x0A400000`，Genesys `05e3:0610` + `05e3:0626` 集线器） | **正常工作** | 总线映射（`0004`）、多口 U3 挂起（`0005`）、集线器唤醒（`0006`）；`0024b` 单中断 host2 自动安全降级定时轮询 |
| **HDMI 视频输出** | `mdss_dp2` → Acer 主板 DP2 HDMI，`GPIO126` HPD，RTD2171 桥接 | **正常工作** | 补丁 `0007`/`0009`/`0010`：原生 HBR2（`sfa14-hdmi on`，`2560×1440@75 Hz` 等比居中镜像，`VIG_2+VIG_3` 双拉取） |
| **内置摄像头** | Sunplus UVC `1bcf:28c4` 挂于 `usb_2`（`0x0A200000`，单中断控制器） | **正常工作** | 补丁 `0008`–`0016`（虚拟 3 中断 xHCI + 等时工作循环唤醒）；Photo Booth 1080p MJPEG 实测 `~31.8 fps`，`0` 解码丢帧 |
| **USB-C 接口（`DP0` 外接显示 & USB 3.x）** | `usb_1_ss0`（`0x0A600000`）+ Parade `PS8830` 重定时器（`i2c3@0x08`） | **镜像 + 独立扩展可用** | USB：`0017` bulk-IN 修复 + `0024b` 真中断驱动（`INTID 387`，`waiting for interrupts`）。DP0 镜像：`0022a` LTTPR（`HBR1 2.7G×4` / `HBR2 5.4G×4`）+ `0024d/e/f` 活时钟清 `0x8001` 与安全 `parkD` 释放已验。**DP0 独立扩展（`0024c`+`0025b`+`0026d`+`0026e`，`x1e-ext=1`）**：实机已验证 `SKY 28U1` `2560×1440@60`（`vig=1`、`Mirror: Off`）——`0026d` 光标停泊消除白闪（`debug.x1e_ext_cursor_park=1`、`DMA_1` 停泊、`CTL_1 fc=80002`），`0026e` 清 UEFI 残留 `CTL_4`（`stale=0x10`）消除 `640×366` 黑块；`X1EExternalUnderrun=No`、`Skips=0`、无 GPU Hang。已知：间歇性非致命 `SID: 0x0` 日志突发、无 DP 音频 |
| **指纹识别** | Realtek USB 2.0 片上匹配（`3274:9003`） | **原型可用（CLI）** | macOS 正常枚举；用户态 `libusb` CLI 已在真机通过 0 号指纹槽匹配（`rc=0`）与错手指拦截（`rc=1`）；诊断版 PAM 原型已编好。骁龙平台无原生 SEP，无法实现原生 Touch ID |
| **睡眠 / S2Idle** | `machdep.x1e_sleep`（`0038` + `xnu/0051`–`0056`、`0058`、`0059` + `0027a`–`0027d`） | **真实 S2Idle 与合盖唤醒 + MHI M3 深睡可用（测试槽；日常槽禁用；窗口均约 17 W，`0028` P0）** | `0058` ptrauth 覆盖修复恢复 `powerChangeDone()`/`IOCPUSleepKernel()`；`0054` SBSA GWDT v1（`0x1C840000` control / `0x1C850000` refresh，`iidr=0x71010070`）、`0055` park 状态机、`0056` sysctl 卫生。`macos-test-sleep` 实机：5 秒定时 `5001 ms`、30 秒定时 `30010 ms`、真实合盖 `9603 ms` `last_reason=lid(3)`，累计 `44614 ms`、`count=3`、`aborts=0`、`last_irq=1023`、`owner=3 gen=3 err=0`，Wi-Fi 不断链（`a80211: power set 1 (already on, state=6; skipped nw_wifi_power)`），12 核、零 `.ips`、`SleepDisabled=1` 已恢复；Stage 1–3 PASS；`0059` Stage 4 `tag=49`（PPI 27 锁存），Stage 5 `tag=48→56→53` PASS；`0027d` MHI M3 5/5 零失败（`PreSleep 75–97 ms` / `PostWake 10–12 ms`）、真实 7.64 分钟合盖 `lid(3)` → `0.019 s` 唤醒、`0058` 重启 + 完全关机 ACK PASS、零新增 `.ips`；11.6 分钟合盖窗口均约 17.3 W（深睡降功耗为 `0028` P0）；日常槽保持关闭 `x1e-sleep=1` |
| **硬件虚拟化** | EL2 / `kern.hv_support` | **不支持** | Gunyah Hypervisor 占用 EL2，XNU 运行于 EL1 |

---

## 仓库目录结构

### 补丁序列（`patches/`，按顺序应用于 `c0d3d98`）

- `0001`–`0016` — 主板基础适配、`ArmCpu` 中断 PAC 修复（`0002`）、UniXNU GOP 最大分辨率（`0003`）、USB-A/USB4 多口修复（`0004`–`0006`）、DP0 AUX/EDID 与 Acer 原生 HDMI（`DP2`）等比居中镜像（`0007`/`0009`/`0010`）、单中断 xHCI 虚拟化与 UVC 1080p 摄像头（`0008`–`0016`）、AppleSMC 传感器（`0015a`）、XNU `os_workgroup_interval` 音频修复（`patches/xnu/0012`、`0014`）
- `0017`–`0021` — 上游同步（`0017`）、**内屏原生 120 Hz**（`0018`–`0019`）、DP0 PHY 复位顺序 + Wi-Fi `#162/#176/#158` + SMB/NFS `#152` + 触控板 `#146` + XNU `0047/0049/0050`（`0020`）、**SFA14-11 专属 SoC 三档温控** + DP0 QMP BCR 复位与逐字节 AUX 回退（`0021`）
- `0022a`–`0022b` — **DP0 Parade `PS8830` LTTPR** 链路训练（`0022a`）与 `-v` 延迟原分辨率切换修复开机花屏（`0022b`）
- `0023a`–`0023g` — **完整 `WCD9385` 3.5mm 耳机与耳麦驱动**（`0023a`，已合入编译勘误）、清除 UEFI 显存残留实现纯黑 `-v` 背景（`0023b`）、DP0 暖重启安全清理 v2（`0023c`），以及 Tier-A 低功耗包：IOMFB 去 YUV（`0023d`）、NVMe 增量 klog + APST（`0023e`）、WCN7850 Wi-Fi 省电（`0023f`，独立参考 diff 见 `patches/ath12k/0001-station-power-save-sfa14.patch`）、蓝牙 `__DATA` 512 B 余量（`0023g`）
- `0024a`–`0024f` — Tier-B 电池/负载时钟省电联动（`0024a`，已合入头文件顺序勘误）、USB 真中断 Phase 1（`0024b`）、实验性外屏独立扩展（`0024c`）、DP0 活时钟 `DP_SW_RESET` 与全指纹诊断（`0024d`）、`park` 门控前读回修复 AHB 挂起（`0024e`）与 `ctrl=13` 250 ms 沉定/复验窗（`0024f`，已合入编译勘误）
- `0025a`–`0025b` — **PCIe ASPM Stage 0 纯只读能力诊断**（`0025a`：`debug.x1e_nvme_aspm_ro` / `debug.x1e_wifi_aspm_ro`，零 MMIO 写入）与单管 `VIG_3` SKY 28U1 独立扩展基础（`0025b`，经 `0026d`/`0026e` 修复后独立双屏可用）
- `0026a`–`0026e` — DP0 PS8830 `0x85` + swing 错误传播 + EDID 面板上限 `1600`（`0026a`）、功耗档冷却/AC 修复（`0026b`）、按需双屏诊断环（`0026c`）、外屏光标 `DMA_1` 停泊（`0026d`，`debug.x1e_ext_cursor_park`）、残留 CTL 清理与全量 `ctl0..ctl5` dump（`0026e`，`stale=0x%x`）
- `0027a`–`0027c` — WCN7850 INTID 173 休眠屏蔽（`0027a`，改编自 Tinnci `sqlsec` PR #95）、`kPower` 幂等分类（`0027b`，PR #113）与现有 GPIO92 路径下的睡眠过渡期开盖通知（`0027c`，PR #93）
- `0027d` — **WCN7850 MHI M3 深睡**（`0027d-wifi-mhi-m3-sleep.patch`）：在 wifi worker 线程串行执行排队的 M3 平台睡眠、单一真源 `X1EWifiM3.h` ABI、内存注入 `ath12k_mhi_m3.py` 到 `nw_wifi.c`、按次跳过/软闩锁（5/3 次 + `debug.x1e_wifi_m3_enable`）、短临界区 `gWifiM3Lock`、退出失败写 `NW_WIFI_M3_ERROR`；`bme_sleep/d3_sleep` 默认 0
- `patches/xnu/0051`–`0056`、`0058` — S2Idle 二分（`0051`–`0052`）、纯黑副核启动条去除（`0053`）、GWDT v1 基址/所有权（`0054`）、park 状态机（`0055`）、sysctl 卫生（`0056`）与 ptrauth PM 覆盖检查（`0058`，改编自 Tinnci PR #92 `0cef8ab`）。`0057`（临时 `[x1e-pm]` 探针）仅内部使用，未发版

各版本完整验证数据与已部署 KC/Metal 哈希见 **[docs/PATCHES.md](docs/PATCHES.md)**；任务清单与路线图见 **[TASKS.md](TASKS.md)**。

### 工具、应用与文档

- [scripts/apply-patches.sh](scripts/apply-patches.sh) — 一键幂等应用全部 45 个 KC 补丁（`0001`–`0027d`）+ 10 个 XNU 补丁（`0012`/`0014`/`0051`–`0056`/`0058`/`0059`）+ 2 个 ath12k 参考补丁（`0001`/`0002`），SHA256 补丁状态清单、`build/**/ArmCpu.cpp` 扫描与启动参数校验
- [apps/SFA14Control](apps/SFA14Control) — 原生 SwiftUI 控制面板 v1.2.0（简体中文；并发读写 stdout/stderr、后台串行快照刷新、CPU 功耗档位 + `debug.x1e_saver` + 运行时电池限充 + `0021`–`0025a` sysctl 面板、管理员参数白名单；`build.sh` 预检 + `SFA14_SIGN_IDENTITY`）
- [LICENSE](LICENSE)（MIT）、[NOTICE](NOTICE)、[.github/workflows/ci.yml](.github/workflows/ci.yml) — 许可/声明与 shell/补丁序列 + 干净基线应用 CI
- [scripts/patch-mac-img-data.sh](scripts/patch-mac-img-data.sh) / [scripts/install-metal-bundles.sh](scripts/install-metal-bundles.sh) / [scripts/post-install-macos.sh](scripts/post-install-macos.sh) — 离线 `mac.img` 修补、Metal 驱动安装与 macOS 初始化脚本
- [scripts/probe_bk_a14.sh](scripts/probe_bk_a14.sh) — 只读硬件信息采集脚本
- [docs/sfa14-11-install-guide.md](docs/sfa14-11-install-guide.md) — 端到端编译、安装与排错指南
- [docs/wcd9385-jack-notes.md](docs/wcd9385-jack-notes.md) — WCD9385 3.5mm 耳机孔拓扑与移植笔记
- [docs/hardware-inventory.md](docs/hardware-inventory.md) / [docs/feasibility-and-alternatives.md](docs/feasibility-and-alternatives.md) — 硬件清点与架构分析

---

## 快速上手流程

### 1. 在 Linux（Ubuntu 26.04 / Fedora ARM64）应用补丁并编译 KC
```bash
./scripts/apply-patches.sh ~/Snapdragon-Hackintosh
cd ~/Snapdragon-Hackintosh

# 首次编译（或 XNU 补丁有变动时必须全量编译）：
KC_NATIVE_PLACEMENT=best-fit X1E_MACOS_BUILD=custom X1E_KC_PROFILE=26C60 \
  bash tools/stage1-kc/build-kc-x1e.sh

# 仅改 kext 时的增量快编（约 30 秒，XNU 源码未变时使用）：
KC_ONLY=1 KC_NATIVE_PLACEMENT=best-fit X1E_MACOS_BUILD=custom X1E_KC_PROFILE=26C60 \
  bash tools/stage1-kc/build-kc-x1e.sh

sudo bash tools/deploy-esp.sh --kc-profile 26C60 --no-bootnext
```
*（如需编译实验性 `debug.x1e_dp0_dpcd` 调试接口，额外加 `X1E_DP_DEBUG=1`。）*

### 2. 推荐日用配置
- **120 Hz + DPU 零拷贝 + 3.5mm 耳机**：启动参数带 `x1e-dpu-90hz=2 x1e-dpu-flip=2 x1e-dpu-pcc=0 x1e-hp=1`（**保留 `-v vc-text=1`**；需要独立扩展双屏时加 `x1e-ext=1`——`debug.x1e_ext_cursor_park=1` 为默认，`=0` 回退传统 detach；日常槽保持关闭 `x1e-sleep=1`），进桌面后在 **系统设置 → 显示器** 选一次 `120 Hz`，`WindowServer` 即可持久化记忆。
- **SoC 三档温控（`0021`）与电池省电（`0024a`）**：`sudo sysctl -w debug.x1e_power_profile=0`（静音 `2.19 GHz`）、`1`（均衡 `3.21 GHz`，默认）或 `2`（性能 `3.42 GHz`）；`debug.x1e_saver`（`0` 电池自动、`1` 强制开、`2` 强制关）。

### 3. 离线修补 `mac.img` 数据卷并刷写
```bash
./scripts/patch-mac-img-data.sh /path/to/mac.img
rsync -av --inplace --progress /path/to/mac.img linux-host:~/mac.img
```
随后在 Linux 救援系统中写入 APFS 分区：
```bash
LOOP=$(sudo losetup -Pf --show ~/mac.img)
sudo dd if="${LOOP}p2" of=/dev/nvme0n1p4 bs=4M conv=fsync status=progress
sudo losetup -d "$LOOP"
```
