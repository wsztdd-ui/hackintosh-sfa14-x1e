# hackintosh-sfa14-x1e

[English](README.md) | **简体中文**

**Acer Swift 14 AI（非凡 Go Pro AI / `SFA14-11`，`QX326 gen4`）** 专属的 **原生裸机 macOS 27.3（`26C62`）** 移植仓库，搭载高通 **Snapdragon X Elite（`X1E-78-100`，32 GB）**。

本仓库作为干净、可复现的补丁集与工具层，构建在 **[sqlsec/Snapdragon-Hackintosh](https://github.com/sqlsec/Snapdragon-Hackintosh)** 之上（基于验证基线提交 `c0d3d9870e02ab16f64d8cd9a497426002b2ec89`）。

> [!WARNING]
> **实验性项目。** 切勿提交 `config/machine.env`、序列号/MLB/ECID、设备 MAC/UUID 或原厂固件二进制。部署时务必使用 `--no-bootnext`，保留 Linux/GRUB 救援环境，且**严禁在 macOS 内直接写 ESP 分区**。

> [!IMPORTANT]
> **关于启动参数 `-v vc-text=1` 的硬性要求：** 切勿在 `unixnu.toml` 中同时删除 `-v` 与 `vc-text=1`。上游 XNU `0003`/`0004` 补丁仅在文本控制台启用时才会将 `x1e_console_ready` 置为 `true`；若两者都去掉，`x1e_is_early_boot()` 会永久保持为真，导致内核首个正常页缺页被早期红屏（`0xE5...`）误拦截并触发重启。

---

## 核心进展亮点（截至补丁 `0021b` 与 Metal `0020`，2026-12-29）

- **内屏原生 120 Hz 高刷（`0018`–`0019`）**：从 Acer BOE `0x0a92`（`NE140QDM-NX2`）面板实机采集真值时序（`2560×1600 @ 120.00 Hz`，像素时钟 `538.56 MHz`），配合 `x1e-dpu-90hz=2` 开机直出并持久化 120 Hz，支持 `60↔120 Hz` 无缝热切换且 `0` 欠载（underrun）。
- **DPU 零拷贝 `flip=2` 全通过（`0021`）**：原生 `2560×1600 @ 120 Hz` 硬件零拷贝扫描实测通过（`1317` 次翻页、`0` 次回退、`0` 欠载，硬件光标跨双 VIG 屏幕中缝顺滑无撕裂）。
- **SFA14-11 专属 SoC 三档温控调度（`0021`）**：新增 `debug.x1e_power_profile`（`0` 静音 `2.19 GHz` / `1` 均衡 `3.21 GHz` / `2` 性能 `3.42 GHz`，支持 AC/电池感知与 `75/82/88°C` 渐进限温，零 EC 写入）—— 日常温度从 `67–80°C` 降至 **`51–58.5°C`，风扇直接停转（`0 RPM`）**。
- **Metal `0020` 驱动包（`e2472811…`）**：在 PR #106 + 上游 `287888c` 修复 + `#123` bicubic 基础上，合入 **PR #75 YCbCr 动态壁纸/视频格式（`mtlFmt=543`）** 与 **PR #159 X1-85 窄行拷贝修复**，`WindowServer` 全局加载零崩溃，全部探针 PASS。
- **主力日常功能基本齐备**：5 GHz Wi-Fi 6/7（`#162`/`#176`/`#158`）、蓝牙 A2DP、4× WSA8845 外放扬声器与内麦（修复 `os_workgroup_interval`）、1080p 内置摄像头（`~31.8 fps`）、原生 HDMI（`DP2`）、SMB/NFS（`#152`）、触控板防误双击（`#146`）、AppleSMC 传感器接入 Stats，以及实机验证通过的 macOS 用户态指纹匹配 CLI 原型（`Realtek 3274:9003`）。

---

## 硬件支持矩阵（`Acer Swift 14 AI` / `SFA14-11` 国行版）

本机实测外部接口布局：**`1× USB-C (0x0A600000)` + `2× USB-A (0x0A400000)` + `1× HDMI (DP2)` + `1× 3.5mm 音频口 (WCD9385)`**（无第二个 USB-C 口）。

| 功能 / 子系统 | 硬件规格 | 当前状态 | 说明 / 追踪 |
| :--- | :--- | :--- | :--- |
| **macOS 启动与 CPU** | Snapdragon X Elite `X1E-78-100`（12 核 Oryon，32 GB） | **正常工作** | 原生 macOS 27.3（`26C62`），`ArmCpu::start()` 中断顺序修复（`0002`），XNU `0014`/`0046`/`0047`/`0049`/`0050` |
| **SoC 温控与功耗档位** | X1E 调频 + GMU DCVS + `x1e_tsens` + Acer EC（只读） | **正常工作** | 补丁 `0021`：`debug.x1e_power_profile`（`0` 静音 `2.19 GHz`、`1` 均衡 `3.21 GHz`、`2` 性能 `3.42 GHz`），日常 `51–58.5°C` / `0 RPM`。Acer EC 协议（`I2C6 @ 0x76`：`FC20/FC23/FC24/FC28`）已通过 DSDT 与 Ghidra 反编译 `qcpep8380.sys` 解码，为安全暂保持风扇只读 |
| **GPU 与 Metal** | Adreno X1-85（`3d00000.gpu`，Acer `qcdxkmsuc8380.mbn`） | **正常工作** | `NativeAdrenoMetalV2.bundle`（`0020`，可执行文件 SHA256 `e2472811…`：PR #106 + `287888c` 修复 + `#123` bicubic + PR `#75` YCbCr + PR `#159` 窄行拷贝），`WindowServer` 全局加载；天气、HEIC/预览与探针全过；`MTLAssetUpgraderD` 保持禁用 |
| **内屏显示与背光** | BOE `0x0a92`（`NE140QDM-NX2`）`2560×1600 @ 120 Hz` 8-bit sRGB IPS LCD，PMIC LPG PWM ch3（`gpio8`） | **正常工作（120 Hz + `flip=2`）** | 原生 1:1 `2560×1600 @ 120.00 Hz`（`0018`–`0019`，`x1e-dpu-90hz=2`，`com.apple.windowserver.displays.plist` 持久化，`60↔120 Hz` 热切换 `0` 欠载）+ DPU 零拷贝 `flip=2`（`1317` 次翻页 / `0` 回退）。注：面板为 8-bit 300 nit，无原生内屏 HDR |
| **NVMe 固态存储** | Kingston `OM8PGP4`（`2646:501b`，`pcie@1bf8000`） | **正常工作** | 原生 APFS 容器 + `iSC`；内置盘 Ubuntu 26.04（编译/救援）+ macOS 27.3（`26C62`）双系统 |
| **键盘与触控板** | `i2c@b80000` 键盘 `0x3a` / 触控板 `0x2c` | **正常工作** | 按压键修复（`0001`）+ 触控板防误双击停顿修复（`0020` / PR `#146`） |
| **Wi-Fi** | Qualcomm WCN7850（`pcie@1c08000`） | **正常工作** | `x1e-wpa_supplicant`（`en0`），5 GHz 11ax；`0017`–`0020` 补齐扫描缓存通知、`en0` 链路质量（供 `apsd`）、自动连网（`#162`）、26C62 IOCTL 白名单（`#176`，`strict-set=1`）与 5 GHz 扫描补查（`#158`） |
| **蓝牙** | Qualcomm WCN7850（`serial@a98000`） | **正常工作** | `x1e-bluetool` + `com.apple.bluetoothd`，重启后保持可用，A2DP 音频已验 |
| **扬声器与内置麦克风** | 4× WSA8845（`swr0`/`swr2`）+ VA DMIC0/1 | **正常工作** | 通过 `org.sfa14.audio.plist` 开机自启；`xnu/0014` 修复 `os_workgroup_interval`，消除 `coreaudiod` workgroup 报错（`st=70 err=0`） |
| **SMB / NFS 文件共享** | 内核文件系统驱动（`smbfs`、`nfs`） | **正常工作** | 补丁 `0020`（PR `#152`）：`nfs` 开机已加载，`smbfs` 可正常按需加载 |
| **SMC 与传感器** | PMIC + `x1e_tsens` + EC 风扇 | **正常工作** | 补丁 `0015a`：`#KEY` + cmd 8 枚举，CPU/GPU 温度与风扇转速已接入 Stats |
| **电池与充电阈值** | PMIC GLINK 电池 + `debug.x1e_batt_limit` | **正常工作** | 有符号充放电速率解码与断连过期处理（`0017`）；支持通过 `debug.x1e_batt_limit` 或 `SFA14 Control` 运行时限充 |
| **USB-A 接口（×2）** | `usb_mp`（`0x0A400000`，Genesys `05e3:0610` + `05e3:0626` 集线器） | **正常工作** | 总线映射（`0004`）、多口 U3 挂起（`0005`）、集线器唤醒（`0006`），`0020` 只读实测确认 `PKTCNTSEL` 已为 `0` |
| **HDMI 视频输出** | `mdss_dp2` → Acer 主板 DP2 HDMI，`GPIO126` HPD，RTD2171 桥接 | **正常工作** | 补丁 `0007`/`0009`/`0010`：原生 HBR2（`sfa14-hdmi on`，`2560×1440@75 Hz` 等比居中镜像，`VIG_2+VIG_3` 双拉取） |
| **内置摄像头** | Sunplus UVC `1bcf:28c4` 挂于 `usb_2`（`0x0A200000`，单中断控制器） | **正常工作** | 补丁 `0008`–`0016`（虚拟 3 中断 xHCI + 等时工作循环唤醒）；Photo Booth 1080p MJPEG 实测 `~31.8 fps`，`0` 解码丢帧 |
| **USB-C 接口（`DP0` 外接显示 & USB 3.x）** | `usb_1_ss0`（`0x0A600000`）+ Parade `PS8830` 重定时器（`i2c3@0x08`） | **攻坚中** | `0017` 合入 USB bulk-IN 修复（`debug.x1e_usb_rx`）。DP0：`0019` 加入 `auxReady` 防看门狗重启门禁，`0020` 修正 `DP_PHY_CTRL` 复位顺序恢复 DPCD/EDID（`SKY 28U1 4K`）；`0021` 的 QMP PHY0 BCR 复位打破 `MAINLINK_READY=0x8001` 死锁（TPS1 ready 首次置位）；`0021b` 证实 TPS1 期间单字节 `0x202` 亦遇 `NACK_DEFER`，正进行在线二分定位 |
| **指纹识别** | Realtek USB 2.0 片上匹配（`3274:9003`） | **原型可用（CLI）** | macOS 正常枚举；用户态 `libusb` CLI 已在真机通过 0 号指纹槽匹配（`rc=0`）与错手指拦截（`rc=1`）；诊断版 PAM 原型已编好（暂保留密码认证待审完错误码）。骁龙平台无原生 SEP，无法实现原生 Touch ID |
| **3.5mm 耳机孔** | Qualcomm `WCD9385`（`swr1` RX `0x06AD0000` / `swr2` TX `0x06D30000`） | **开发中（`0022` 就绪）** | 已解码 AudioReach 拓扑（`MM1 SG 0x4001 → RX_CODEC_DMA_RX_0 SG 0x4007`）与播放态寄存器差分（WCD9385 21 处 + RX-Macro 15 处）；`0020` 已合并只读 `debug.x1e_hp_jack`；`0022` Stage 1 真机插拔检测与 Stage 2 播放状态机已离线完成单测（[笔记](docs/wcd9385-jack-notes.md)） |
| **睡眠 / S2Idle** | `machdep.x1e_sleep`（`0038`） | **排查中（默认禁用）** | 已测明全部硬件唤醒源（合盖 GPIO92、键盘 GPIO67、触控板 GPIO3、PMIC 电源键）；首轮 5 秒 S2Idle 测试在内核态黑屏挂起（首要嫌疑：主核虚拟定时器 PPI 27 未唤起 `WFI`）；四阶段二分诊断补丁（`0051`）已备好待 `0022` 验证；日常槽位保持 `SleepDisabled=1` |
| **硬件虚拟化** | EL2 / `kern.hv_support` | **不支持** | Gunyah Hypervisor 占用 EL2，XNU 运行于 EL1 |

---

## 仓库目录结构

### 补丁序列（`patches/`，按顺序应用于 `c0d3d98`）

- `0001`–`0006` — 主板基础适配、`ArmCpu` 中断 PAC 修复（`0002`）、UniXNU GOP 最大分辨率（`0003`）、USB-A/USB4 总线映射与多口 U3 唤醒（`0004`–`0006`）
- `0007`–`0016` — DP0 AUX/EDID 与 Acer 原生 HDMI（`DP2`）等比居中镜像（`0007`/`0009`/`0010`）、单中断 xHCI 虚拟化与 UVC 1080p 摄像头打通（`0008`–`0016`）、Stats 用 AppleSMC 传感器（`0015a`）、XNU `os_workgroup_interval` 音频修复（`patches/xnu/0012`、`0014`）
- `0017` — 上游同步：26C62 菜单栏紧凑脚本、Wi-Fi 扫描缓存通知与 `en0` 链路质量、电池有符号速率与过期清零、DCVS 下限钳制、解除 `dasd` 拦截、USB DWC3.1 bulk-IN 补丁与 250 µs 轮询（`debug.x1e_usb_rx`）
- `0018` — **内屏原生 120 Hz**（`BOE0a92` 实测时序、`X1EDpuTiming.h` 面板配置化与 60↔120 Hz 热切单测）、CDSP MXC 修复（`8fc4b0a`）、Wi-Fi `a8c95a6`、XNU `0046` 重启看门狗意图（`429ac5e`）、AUX/underrun/显示同步（`9007373`/`049a950`/`d26a3e9`）、实验性 `debug.x1e_dp0_dpcd`（`X1E_DP_DEBUG=1`）
- `0019` — DP0 `DP_PHY_CTRL` 软复位、DP0 10-bpc `CONFIGURATION_CTRL`（`0x4277`）、训练前后寄存器诊断与 `debug.x1e_dp0_dpcd` **`auxReady` 防看门狗门禁**
- `0020` — `0019b` 调整 DP0 PHY 复位到 QMP 初始化之前（恢复 DP0 EDID/DPCD）、只读 `debug.x1e_hp_jack`（`0020A`）、USB-A `0x0A400000` `mp_ro` 只读核验、Wi-Fi PR `#162` + `#176` + `#158`、触控板 PR `#146`、SMB/NFS PR `#152`、XNU PR `#150`/`#151`/`#155`（`0047`/`0049`/`0050`）
- `0021` — **SFA14-11 专属 SoC 三档温控调度**（`debug.x1e_power_profile`）、DP0 QMP PHY0 BCR 复位脉冲 + GDSC 核查 + COM 重初始化（解锁 TPS1 ready），以及 `0021b` DP0 逐字节 AUX 回退（`fb=`）与 Linux 拆写对齐

各版本完整验证数据与已部署 KC/Metal 哈希见 **[docs/PATCHES.md](docs/PATCHES.md)**；任务清单与路线图见 **[TASKS.md](TASKS.md)**。

### 工具、应用与文档

- [scripts/apply-patches.sh](scripts/apply-patches.sh) — 一键幂等应用 `0001`–`0021`（含 XNU 补丁与启动参数长度校验）
- [apps/SFA14Control](apps/SFA14Control) — 原生 SwiftUI 控制面板 v1.2.0（简体中文；CPU 功耗档位、运行时电池限充、音频/SMC/DP0 面板）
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
- **120 Hz + DPU 零拷贝**：启动参数带 `x1e-dpu-90hz=2 x1e-dpu-flip=2 x1e-dpu-pcc=0`（**保留 `-v vc-text=1`**），进桌面后在 **系统设置 → 显示器** 选一次 `120 Hz`，`WindowServer` 即可持久化记忆。
- **SoC 三档温控（`0021`）**：`sudo sysctl -w debug.x1e_power_profile=0`（静音 `2.19 GHz`）、`1`（均衡 `3.21 GHz`，默认）或 `2`（性能 `3.42 GHz`）。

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
