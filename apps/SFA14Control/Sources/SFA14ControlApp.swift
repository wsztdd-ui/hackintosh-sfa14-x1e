import AppKit
import Foundation
import SwiftUI

struct Snapshot {
    var info: [String: String]
    var brightness: Double
    var limit: Double
    var inputBoostOn: Bool
    var audioAutoStartOn: Bool
    var smcEnabled: Bool
    var powerProfileAvailable: Bool
    var saverAvailable: Bool
}

final class Model: ObservableObject {
    @Published var info = [String: String]()
    @Published var brightness = 28.0
    @Published var limit = 100.0
    @Published var inputBoostOn = true
    @Published var audioAutoStartOn = false
    @Published var smcEnabled = false
    @Published var powerProfileAvailable = false
    @Published var saverAvailable = false
    @Published var message = ""
    @Published var tab = 0

    static let audioPlistLabel = "org.sfa14.audio"
    static let audioPlistPath = "/Library/LaunchDaemons/org.sfa14.audio.plist"
    static let powerPlistPath = "/Library/LaunchDaemons/org.sfa14.powerprofile.plist"
    static let smcPlistLabel = "com.x1e.smc-enable"
    static let vtPlistLabel = "com.x1e.vt-encoderd"

    private let refreshQueue = DispatchQueue(label: "org.sfa14.control.refresh", qos: .userInitiated)
    private let refreshLock = NSLock()
    private var refreshing = false

    static var appVersion: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "—"
    }

    static func parseMaxTemp(_ tsens: String) -> String {
        for part in tsens.split(separator: " ") {
            if part.hasPrefix("max=") {
                return String(part.dropFirst(4))
            }
        }
        return "—"
    }

    static func decodeBatteryLimit(_ raw: String) -> String {
        guard let val = Int(raw), val >= 100 else {
            return raw == "0" ? "未限制 (0)" : raw
        }
        let stop = val / 100
        let resume = val % 100
        guard (50...100).contains(stop), (0...100).contains(resume) else {
            return raw
        }
        return "\(stop)% 停充 / \(resume)% 恢复 (\(val))"
    }

    static func xmlEscape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }

    static func saverModeLabel(_ mode: Int) -> String {
        switch mode {
        case 0: return "关闭 (0)"
        case 1: return "始终开启 (1)"
        case 2: return "仅电池 (2)"
        default: return "未知 (\(mode))"
        }
    }

    private static func countFiles(at path: String, suffix: String? = nil) -> Int {
        guard let enumerator = FileManager.default.enumerator(atPath: path) else { return 0 }
        var count = 0
        for case let item as String in enumerator {
            let full = (path as NSString).appendingPathComponent(item)
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: full, isDirectory: &isDir), !isDir.boolValue else {
                continue
            }
            if let suffix = suffix {
                if item.hasSuffix(suffix) { count += 1 }
            } else {
                count += 1
            }
        }
        return count
    }

    private func beginRefresh() -> Bool {
        refreshLock.lock()
        defer { refreshLock.unlock() }
        if refreshing { return false }
        refreshing = true
        return true
    }

    private func endRefresh() {
        refreshLock.lock()
        refreshing = false
        refreshLock.unlock()
    }

    /// Kick a background refresh; all sysctl/process/disk probes run on a serial
    /// queue and the @Published state is updated once on the main thread.
    func refresh() {
        guard beginRefresh() else { return }
        refreshQueue.async { [weak self] in
            let snapshot = Self.collectSnapshot()
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.apply(snapshot)
                self.endRefresh()
            }
        }
    }

    private func apply(_ snapshot: Snapshot) {
        info = snapshot.info
        brightness = snapshot.brightness
        limit = snapshot.limit
        inputBoostOn = snapshot.inputBoostOn
        audioAutoStartOn = snapshot.audioAutoStartOn
        smcEnabled = snapshot.smcEnabled
        powerProfileAvailable = snapshot.powerProfileAvailable
        saverAvailable = snapshot.saverAvailable
    }

    private static func collectSnapshot() -> Snapshot {
        var info = [String: String]()
        let keys = [
            "batt", "batt_limit", "brightness",
            "cpufreq_clusters", "cpufreq_gov", "cpufreq_khz", "input_boost",
            "power_profile", "saver",
            "tsens", "ec_fan",
            "adsp_pas_status", "audio_status", "hp_jack",
            "vpu_status", "vtpv_status",
            "smc", "typec_status", "typec_pan", "dp0_status",
            "nvme_aspm_ro", "wifi_aspm_ro",
        ]
        for k in keys {
            info[k] = Shell.sysctlRead("debug.x1e_" + k)
        }

        let powerProfileAvailable = info["power_profile"] != "不可用"
        let saverAvailable = info["saver"] != "不可用"

        var brightness = 28.0
        if let b = Double(info["brightness"] ?? "") {
            brightness = min(max(b, 5), 100)
        }
        var limit = 100.0
        if let rawLimit = Int(info["batt_limit"] ?? "") {
            if rawLimit == 0 {
                limit = 100.0 // 0 = no charge limit; keep the slider consistent with the readback
            } else if rawLimit >= 100 {
                limit = Double(min(max(rawLimit / 100, 55), 100))
            }
        }
        let inputBoostOn = (info["input_boost"] == "1")
        let smcEnabled = (info["smc"] == "1")
        info["max_temp"] = parseMaxTemp(info["tsens"] ?? "")
        info["batt_limit_desc"] = decodeBatteryLimit(info["batt_limit"] ?? "")
        info["wifi"] = Shell.run("/sbin/ifconfig", ["en0"]).1.contains("status: active") ? "已连接" : "未连接"

        // Boot power profile
        if FileManager.default.fileExists(atPath: powerPlistPath) {
            let comment = Shell.defaultsRead(powerPlistPath, "Comment")
            info["boot_power"] = comment == "未设置" ? "已启用" : comment
        } else {
            info["boot_power"] = "未配置（默认均衡）"
        }

        // Audio & Video daemon states
        let audioDriver = FileManager.default.fileExists(atPath: "/Library/Audio/Plug-Ins/HAL/X1EAudio.driver")
        info["audio_driver"] = audioDriver ? "已安装" : "缺失"
        info["coreaudiod"] = Shell.isProcessRunning("coreaudiod") ? "运行中" : "未运行"
        let audioInstalled = FileManager.default.fileExists(atPath: audioPlistPath)
        let audioLoaded = audioInstalled && Shell.isLaunchDaemonLoaded(audioPlistLabel)
        info["audio_daemon"] = audioInstalled ? (audioLoaded ? "已安装（已加载）" : "已安装（未加载）") : "未安装"
        info["vt_daemon"] = Shell.isLaunchDaemonLoaded(vtPlistLabel) ? "已加载" : "未加载"

        // SMC & protection & cache
        info["smc_daemon"] = Shell.isLaunchDaemonLoaded(smcPlistLabel) ? "已加载" : "未加载"
        let cacheRoot = "/Library/GPUBundles/NativeAdrenoMetal.cache"
        let fm = FileManager.default
        var pcmDirs = [String]()
        if let entries = try? fm.contentsOfDirectory(atPath: cacheRoot) {
            pcmDirs = entries.filter { $0.hasPrefix("msl-modules-") }.sorted()
        }
        let pcmCount = pcmDirs.reduce(0) { $0 + countFiles(at: "\(cacheRoot)/\($1)", suffix: ".pcm") }
        let airCount = countFiles(at: "\(cacheRoot)/air-v3")
        info["metal_cache"] = pcmDirs.isEmpty
            ? "未创建（air-v3: \(airCount) 个文件）"
            : "\(pcmDirs.joined(separator: ", ")): \(pcmCount) 个 .pcm · air-v3: \(airCount) 个文件"
        info["ca_fbc"] = Shell.defaultsRead("/Library/Preferences/com.apple.windowserver", "CAEnableFramebufferCompression")
        info["sw_auto_dl"] = Shell.defaultsRead("/Library/Preferences/com.apple.SoftwareUpdate", "AutomaticDownload")

        // USB
        info["usb"] = Shell.run("/usr/sbin/ioreg", ["-p", "IOUSB", "-w0"]).1
            .components(separatedBy: "\n")
            .compactMap { line in
                line.components(separatedBy: "+-o ").dropFirst().first?.components(separatedBy: "@").first
            }
            .filter { !$0.hasPrefix("Root") }
            .joined(separator: "\n")

        // Read-only system & disk
        info["sw_vers"] = Shell.run("/usr/bin/sw_vers", []).1
        info["timezone"] = TimeZone.current.identifier
        info["user"] = NSUserName()
        let (arc, autoUser) = Shell.run("/usr/bin/defaults", ["read", "/Library/Preferences/com.apple.loginwindow", "autoLoginUser"])
        info["autologin"] = (arc == 0 && !autoUser.isEmpty) ? "已开启（\(autoUser)）" : "未开启"
        info["disk"] = Shell.run("/usr/sbin/diskutil", ["list", "disk0"]).1
        info["df"] = Shell.run("/bin/df", ["-h", "/", "/System/Volumes/Data"]).1

        return Snapshot(
            info: info,
            brightness: brightness,
            limit: limit,
            inputBoostOn: inputBoostOn,
            audioAutoStartOn: audioInstalled,
            smcEnabled: smcEnabled,
            powerProfileAvailable: powerProfileAvailable,
            saverAvailable: saverAvailable
        )
    }

    func value(_ k: String) -> String { info[k] ?? "读取中" }

    func valueWithUnit(_ k: String, _ unit: String) -> String {
        let v = value(k)
        if v.isEmpty || v == "不可用" || v == "读取中" { return v }
        return v + unit
    }

    var powerProfileName: String {
        switch Int(value("power_profile")) {
        case 0: return "静音 (2.19 GHz)"
        case 1: return "均衡 (3.21 GHz)"
        case 2: return "性能 (3.42 GHz)"
        default: return "未知（\(value("power_profile"))）"
        }
    }

    var saverDescription: String {
        if !saverAvailable { return "不可用" }
        if let mode = Int(value("saver")) {
            return Self.saverModeLabel(mode)
        }
        return "未知（\(value("saver"))）"
    }

    func write(_ args: [String], admin: Bool = false, okText: String = "设置已应用") {
        let pair = admin
            ? Shell.runAdminSysctl(args)
            : Shell.run("/usr/sbin/sysctl", ["-w"] + args)
        message = pair.0 == 0 ? okText : pair.1
        refresh()
    }

    func applyBrightness(_ pct: Int) {
        let clamped = max(5, min(100, pct))
        brightness = Double(clamped)
        write(["debug.x1e_brightness=\(clamped)"], okText: "亮度已设为 \(clamped)%")
    }

    func applyPowerProfile(_ mode: Int, name: String) {
        write(["debug.x1e_power_profile=\(mode)"], admin: true, okText: "已切换档位：\(name)")
    }

    func setSaverMode(_ mode: Int) {
        write(["debug.x1e_saver=\(mode)"], admin: true, okText: "已设置电池省电：\(Self.saverModeLabel(mode))")
    }

    func applyPowerPreset(name: String, gov: Int, boost: Int, khz: Int? = nil) {
        var args = ["debug.x1e_input_boost=\(boost)", "debug.x1e_cpufreq_gov=\(gov)"]
        if let khz = khz {
            args.append("debug.x1e_cpufreq_khz=\(khz)")
        }
        write(args, okText: "已切换档位：\(name)")
    }

    func saveBootPowerProfile(profile: Int, name: String) {
        let assignments = ["debug.x1e_power_profile=\(profile)"]
        if installBootPowerProfile(name: name, sysctlAssignments: assignments) {
            write(assignments, admin: true, okText: "已切换档位：\(name)（已设为开机保持）")
        }
    }

    func saveBootPowerProfile(name: String, gov: Int, boost: Int, khz: Int? = nil) {
        var sysctlArgs = ["debug.x1e_input_boost=\(boost)", "debug.x1e_cpufreq_gov=\(gov)"]
        if let khz = khz {
            sysctlArgs.append("debug.x1e_cpufreq_khz=\(khz)")
        }
        if installBootPowerProfile(name: name, sysctlAssignments: sysctlArgs) {
            applyPowerPreset(name: "\(name)（已设为开机保持）", gov: gov, boost: boost, khz: khz)
        }
    }

    private func installBootPowerProfile(name: String, sysctlAssignments: [String]) -> Bool {
        let progItems = (["/usr/sbin/sysctl", "-w"] + sysctlAssignments)
            .map { "        <string>\(Self.xmlEscape($0))</string>" }
            .joined(separator: "\n")
        let plist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>Label</key>
            <string>org.sfa14.powerprofile</string>
            <key>Comment</key>
            <string>\(Self.xmlEscape(name))</string>
            <key>ProgramArguments</key>
            <array>
        \(progItems)
            </array>
            <key>RunAtLoad</key>
            <true/>
        </dict>
        </plist>
        """
        let (rc, out) = Shell.runAdminInstallPlist(path: Self.powerPlistPath, content: plist)
        if rc != 0 {
            message = "保存开机档位失败：\(out)"
            refresh()
            return false
        }
        return true
    }

    func clearBootPowerProfile() {
        let (rc, out) = Shell.runAdminRemovePlist(path: Self.powerPlistPath)
        message = rc == 0 ? "已清除开机性能档位" : "清除失败：\(out)"
        refresh()
    }

    func applyTempBatteryLimit(_ stopPct: Int) {
        let stop = max(55, min(100, stopPct))
        let resume = max(50, stop - 5)
        let encoded = stop * 100 + resume
        limit = Double(stop)
        write(
            ["debug.x1e_batt_limit=\(encoded)"],
            admin: true,
            okText: "已临时设为 \(stop)% 停充 / \(resume)% 恢复（不持久化）"
        )
    }

    func startFullAudio() {
        let (rc, out) = Shell.runAdminAudioStart()
        message = rc == 0 ? "已触发音频拉起（PAS=2 + ctrl=50）" : "拉起音频失败：\(out)"
        refresh()
    }

    func restartCoreAudio() {
        let (rc, out) = Shell.runAdminKickstart(label: "com.apple.audio.coreaudiod")
        message = rc == 0 ? "已重启 coreaudiod" : "重启失败：\(out)"
        refresh()
    }

    func setAudioAutoStart(_ enabled: Bool) {
        if !enabled {
            _ = Shell.runAdminBootout(label: Self.audioPlistLabel)
            let (rc, out) = Shell.runAdminRemovePlist(path: Self.audioPlistPath)
            message = rc == 0 ? "已关闭音频开机自启（org.sfa14.audio）" : "关闭失败：\(out)"
            refresh()
            return
        }
        let plist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>Label</key>
            <string>\(Self.audioPlistLabel)</string>
            <key>ProgramArguments</key>
            <array>
                <string>/bin/sh</string>
                <string>-c</string>
                <string>/usr/sbin/sysctl -w debug.x1e_adsp_pas=2 &amp;&amp; sleep 2 &amp;&amp; /usr/sbin/sysctl -w debug.x1e_audio_ctrl=50</string>
            </array>
            <key>RunAtLoad</key>
            <true/>
        </dict>
        </plist>
        """
        let (installRC, installOut) = Shell.runAdminInstallPlist(path: Self.audioPlistPath, content: plist)
        if installRC != 0 {
            message = "安装失败：\(installOut)"
            refresh()
            return
        }
        _ = Shell.runAdminBootout(label: Self.audioPlistLabel)
        let (rc, out) = Shell.runAdminBootstrap(label: Self.audioPlistLabel, path: Self.audioPlistPath)
        message = rc == 0 ? "已安装并加载音频开机自启（org.sfa14.audio）" : "安装失败：\(out)"
        refresh()
    }

    func toggleSmc() {
        let next = smcEnabled ? 0 : 1
        write(
            ["debug.x1e_smc=\(next)"],
            admin: true,
            okText: next == 1 ? "已启用 AppleSMC 兼容层" : "已关闭 AppleSMC 兼容层"
        )
    }
}

struct Panel: View {
    @StateObject var m = Model()

    func details(_ k: String) -> some View {
        Text(m.value(k))
            .font(.system(.caption, design: .monospaced))
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "laptopcomputer")
                    .font(.title)
                    .foregroundStyle(.blue)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Acer Swift 14 AI").font(.title2.bold())
                    Text("SFA14-11 · Snapdragon X Elite · v\(Model.appVersion)").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                HStack(spacing: 10) {
                    Label(m.value("wifi"), systemImage: "wifi")
                    Label(m.valueWithUnit("batt", "%"), systemImage: "battery.75percent")
                    Label(m.value("max_temp"), systemImage: "thermometer.medium")
                    Label(m.valueWithUnit("ec_fan", " RPM"), systemImage: "fan")
                }
                .font(.caption.monospacedDigit())
                Button("刷新") { m.refresh() }.keyboardShortcut("r")
            }

            Picker("", selection: $m.tab) {
                Text("显示与性能").tag(0)
                Text("音频与视频").tag(1)
                Text("系统与硬件").tag(2)
                Text("磁盘与系统").tag(3)
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    switch m.tab {
                    case 0:
                        displayAndPerformanceTab
                    case 1:
                        audioAndVideoTab
                    case 2:
                        systemAndHardwareTab
                    default:
                        diskAndSystemTab
                    }
                }
                .padding(8)
            }

            Divider()
            Text(m.message.isEmpty ? "就绪" : m.message)
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .textSelection(.enabled)
        }
        .padding(20)
        .frame(minWidth: 780, minHeight: 590)
        .onAppear { m.refresh() }
        .onChange(of: m.tab) {
            m.refresh()
            m.message = ""
        }
    }

    private var displayAndPerformanceTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("内置屏幕 • 2560 × 1600").font(.headline)
            HStack {
                Slider(value: $m.brightness, in: 5...100, step: 1)
                Text("\(Int(m.brightness))%").monospacedDigit().frame(width: 44, alignment: .trailing)
                Button("应用亮度") { m.applyBrightness(Int(m.brightness)) }
            }
            HStack(spacing: 8) {
                ForEach([25, 50, 75, 100], id: \.self) { pct in
                    Button("\(pct)%") { m.applyBrightness(pct) }
                }
            }

            Divider()
            Text("CPU 性能档位（X1E SCMI）").font(.headline)
            HStack(spacing: 16) {
                LabeledContent("调度器", value: m.value("cpufreq_gov"))
                LabeledContent("温度", value: m.value("max_temp"))
                LabeledContent("风扇", value: m.valueWithUnit("ec_fan", " RPM"))
            }
            .font(.callout)
            details("cpufreq_clusters")
            details("tsens")

            if m.powerProfileAvailable {
                LabeledContent("当前档位", value: m.powerProfileName)
                    .font(.callout)
                HStack(spacing: 8) {
                    Button("静音 (2.19 GHz)") { m.applyPowerProfile(0, name: "静音") }
                    Button("均衡 (3.21 GHz)") { m.applyPowerProfile(1, name: "均衡") }
                    Button("性能 (3.42 GHz)") { m.applyPowerProfile(2, name: "性能") }
                }
            } else {
                HStack(spacing: 8) {
                    Button("性能") { m.applyPowerPreset(name: "性能", gov: 3, boost: 1) }
                    Button("均衡") { m.applyPowerPreset(name: "均衡", gov: 3, boost: 0) }
                    Button("静音降温") { m.applyPowerPreset(name: "静音降温", gov: 0, boost: 0, khz: 1920000) }
                    Button("省电 (1.19 GHz)") { m.applyPowerPreset(name: "省电", gov: 0, boost: 0, khz: 1190400) }
                }
                Text("未检测到 debug.x1e_power_profile，回退旧 cpufreq_gov 档位。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Toggle("输入加速（250 ms HID 响应）", isOn: Binding(
                get: { m.inputBoostOn },
                set: { on in
                    m.write(["debug.x1e_input_boost=\(on ? 1 : 0)"], okText: on ? "已开启输入加速" : "已关闭输入加速")
                }
            ))

            if m.powerProfileAvailable {
                HStack(spacing: 8) {
                    Button("开机均衡") { m.saveBootPowerProfile(profile: 1, name: "均衡（power_profile=1）") }
                    Button("开机静音") { m.saveBootPowerProfile(profile: 0, name: "静音（power_profile=0）") }
                    Button("清除开机档位") { m.clearBootPowerProfile() }
                }
            } else {
                HStack(spacing: 8) {
                    Button("开机均衡") { m.saveBootPowerProfile(name: "均衡（DVFS 无加速）", gov: 3, boost: 0) }
                    Button("开机静音") { m.saveBootPowerProfile(name: "静音降温", gov: 0, boost: 0, khz: 1920000) }
                    Button("清除开机档位") { m.clearBootPowerProfile() }
                }
            }
            LabeledContent("开机保持", value: m.value("boot_power"))
                .font(.callout)

            Divider()
            Text("电池省电（debug.x1e_saver）").font(.headline)
            if m.saverAvailable {
                LabeledContent("当前模式", value: m.saverDescription)
                    .font(.callout)
                Picker("电池省电模式", selection: Binding(
                    get: { Int(m.value("saver")) ?? 2 },
                    set: { m.setSaverMode($0) }
                )) {
                    Text("关闭 (0)").tag(0)
                    Text("始终开启 (1)").tag(1)
                    Text("仅电池 (2)").tag(2)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                Text("0=关闭；1=始终省电；2=仅电池（默认）。省电时 CPU 跟随负载，GPU/NVMe APST/Wi-Fi PS 自动联动。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("不可用（内核未提供 debug.x1e_saver）")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Divider()
            Text("电池与供电（临时调节，无持久化）").font(.headline)
            HStack(spacing: 16) {
                LabeledContent("当前电量", value: m.valueWithUnit("batt", "%"))
                LabeledContent("当前上限", value: m.value("batt_limit_desc"))
            }
            .font(.callout)
            HStack {
                Slider(value: $m.limit, in: 55...100, step: 1)
                Text("\(Int(m.limit))% 停充 / \(max(50, Int(m.limit) - 5))% 恢复")
                    .monospacedDigit()
                    .frame(width: 170, alignment: .trailing)
                Button("临时应用") { m.applyTempBatteryLimit(Int(m.limit)) }
            }
            HStack(spacing: 8) {
                Button("临时 80%") { m.applyTempBatteryLimit(80) }
                Button("临时 100%") { m.applyTempBatteryLimit(100) }
            }
            Text("仅对当前运行的系统生效，不安装开机限充服务（需管理员授权）。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var audioAndVideoTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("内置音频").font(.headline)
            HStack(spacing: 16) {
                LabeledContent("X1EAudio.driver", value: m.value("audio_driver"))
                LabeledContent("coreaudiod", value: m.value("coreaudiod"))
                LabeledContent("org.sfa14.audio", value: m.value("audio_daemon"))
            }
            .font(.callout)
            HStack(spacing: 16) {
                Text(m.value("audio_status").contains("spk(ok=1") ? "扬声器：已就绪" : "扬声器：未就绪")
                Text(m.value("audio_status").contains("mic(ok=1") ? "麦克风：已就绪" : "麦克风：未就绪")
                Spacer()
                Button("播放测试音") { NSSound(named: "Glass")?.play() }
                Button("拉起音频") { m.startFullAudio() }
                Button("重启 coreaudiod") { m.restartCoreAudio() }
            }
            Toggle("开机自启音频（org.sfa14.audio）", isOn: Binding(
                get: { m.audioAutoStartOn },
                set: { m.setAudioAutoStart($0) }
            ))
            Text("ADSP PAS 状态").font(.subheadline).bold()
            details("adsp_pas_status")
            Text("音频引擎状态").font(.subheadline).bold()
            details("audio_status")
            Text("3.5mm 耳机插孔（debug.x1e_hp_jack，只读）").font(.subheadline).bold()
            details("hp_jack")

            Divider()
            Text("视频处理器（Iris VPU33）").font(.headline)
            LabeledContent("com.x1e.vt-encoderd", value: m.value("vt_daemon"))
                .font(.callout)
            details("vpu_status")
            details("vtpv_status")
        }
    }

    private var systemAndHardwareTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("AppleSMC 兼容层").font(.headline)
            HStack(spacing: 16) {
                LabeledContent("debug.x1e_smc", value: m.smcEnabled ? "已启用 (1)" : "未启用 (0)")
                LabeledContent("com.x1e.smc-enable", value: m.value("smc_daemon"))
                Spacer()
                Button(m.smcEnabled ? "关闭 SMC" : "启用 SMC") { m.toggleSmc() }
            }
            .font(.callout)

            Divider()
            Text("图形缓存与系统保护").font(.headline)
            LabeledContent("Metal 共享缓存", value: m.value("metal_cache"))
                .font(.callout)
            HStack(spacing: 16) {
                LabeledContent("CA 帧缓冲压缩", value: m.value("ca_fbc"))
                LabeledContent("自动下载系统更新", value: m.value("sw_auto_dl"))
            }
            .font(.callout)

            Divider()
            Text("PCIe ASPM 只读诊断（零写入）").font(.headline)
            Text("NVMe").font(.subheadline).bold()
            details("nvme_aspm_ro")
            Text("Wi-Fi").font(.subheadline).bold()
            details("wifi_aspm_ro")

            Divider()
            Text("USB 设备").font(.headline)
            details("usb")

            Divider()
            HStack {
                Text("USB-C 端口检测（PAN）").font(.headline)
                Spacer()
                Button(m.value("typec_pan") == "0" ? "开启检测" : "关闭检测") {
                    m.write(
                        ["debug.x1e_typec_pan=" + (m.value("typec_pan") == "0" ? "1" : "0")],
                        admin: true,
                        okText: "已更新 USB-C 检测状态"
                    )
                }
            }
            details("typec_status")
            Text("DisplayPort（DP0）").font(.subheadline).bold()
            details("dp0_status")
        }
    }

    private var diskAndSystemTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("系统信息（只读）").font(.headline)
            details("sw_vers")
            HStack(spacing: 16) {
                LabeledContent("时区", value: m.value("timezone"))
                LabeledContent("当前用户", value: m.value("user"))
                LabeledContent("自动登录", value: m.value("autologin"))
            }
            .font(.callout)

            Divider()
            Text("内置硬盘与容量（只读）").font(.headline)
            details("df")
            details("disk")
        }
    }
}

@main
struct SFA14ControlApp: App {
    var body: some Scene {
        WindowGroup("SFA14 Control") {
            Panel()
        }
    }
}
