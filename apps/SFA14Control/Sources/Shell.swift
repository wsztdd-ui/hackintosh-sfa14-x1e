import Foundation

enum Shell {
    /// Thread-safe box for the two pipe-reader closures (no shared mutable state).
    private final class Box<T>: @unchecked Sendable {
        private var value: T
        private let lock = NSLock()

        init(_ value: T) { self.value = value }

        func set(_ newValue: T) {
            lock.lock()
            value = newValue
            lock.unlock()
        }

        func get() -> T {
            lock.lock()
            defer { lock.unlock() }
            return value
        }
    }

    /// Runs a command and returns (exit status, combined trimmed stdout/stderr).
    /// stdout and stderr go to separate pipes that are drained concurrently on global
    /// queues before waitUntilExit(), so a child writing more than the 64 KiB pipe
    /// buffer to either stream cannot deadlock.
    @discardableResult
    static func run(_ executable: String, _ args: [String]) -> (Int32, String) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: executable)
        proc.arguments = args
        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe
        do {
            try proc.run()
        } catch {
            return (1, error.localizedDescription)
        }
        let outHandle = outPipe.fileHandleForReading
        let errHandle = errPipe.fileHandleForReading
        let outBox = Box(Data())
        let errBox = Box(Data())
        let group = DispatchGroup()
        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            outBox.set(outHandle.readDataToEndOfFile())
            group.leave()
        }
        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            errBox.set(errHandle.readDataToEndOfFile())
            group.leave()
        }
        group.wait()
        proc.waitUntilExit()
        let out = String(decoding: outBox.get(), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        let err = String(decoding: errBox.get(), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        let combined: String
        if out.isEmpty {
            combined = err
        } else if err.isEmpty {
            combined = out
        } else {
            combined = out + "\n" + err
        }
        return (proc.terminationStatus, combined)
    }

    // MARK: - Privileged commands (osascript) with a strict allowlist

    private static let adminSysctlKeys: Set<String> = [
        "debug.x1e_brightness",
        "debug.x1e_batt_limit",
        "debug.x1e_smc",
        "debug.x1e_typec_pan",
        "debug.x1e_power_profile",
        "debug.x1e_saver",
        "debug.x1e_input_boost",
        "debug.x1e_cpufreq_gov",
        "debug.x1e_cpufreq_khz",
        "debug.x1e_adsp_pas",
        "debug.x1e_audio_ctrl",
    ]

    private static let adminPlistPaths: Set<String> = [
        "/Library/LaunchDaemons/org.sfa14.audio.plist",
        "/Library/LaunchDaemons/org.sfa14.powerprofile.plist",
    ]

    private static let adminLaunchLabels: Set<String> = [
        "com.apple.audio.coreaudiod",
        "org.sfa14.audio",
    ]

    private static func shellQuote(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private static func runAdminScript(_ script: String) -> (Int32, String) {
        let escaped = script
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return run("/usr/bin/osascript", ["-e", "do shell script \"\(escaped)\" with administrator privileges"])
    }

    /// Writes `key=value` sysctl assignments. Every key must be in the allowlist and
    /// every value must be a plain integer (optional leading '-').
    static func runAdminSysctl(_ assignments: [String]) -> (Int32, String) {
        guard !assignments.isEmpty else {
            return (2, "未指定 sysctl 参数")
        }
        for assignment in assignments {
            let parts = assignment
                .split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
                .map(String.init)
            guard parts.count == 2,
                  adminSysctlKeys.contains(parts[0]),
                  !parts[1].isEmpty,
                  parts[1].allSatisfy({ $0.isASCII && ($0.isNumber || $0 == "-") }) else {
                return (2, "拒绝执行未授权的管理员 sysctl 参数：\(assignment)")
            }
        }
        return runAdminScript("/usr/sbin/sysctl -w " + assignments.joined(separator: " "))
    }

    /// Fixed two-step audio bring-up (ADSP PAS=2, then audio_ctrl=50); no caller-supplied text.
    static func runAdminAudioStart() -> (Int32, String) {
        runAdminScript("/usr/sbin/sysctl -w debug.x1e_adsp_pas=2 && sleep 2 && /usr/sbin/sysctl -w debug.x1e_audio_ctrl=50")
    }

    static func runAdminKickstart(label: String) -> (Int32, String) {
        guard adminLaunchLabels.contains(label) else {
            return (2, "拒绝操作未授权的服务：\(label)")
        }
        return runAdminScript("/bin/launchctl kickstart -k system/\(label)")
    }

    static func runAdminInstallPlist(path: String, content: String) -> (Int32, String) {
        guard adminPlistPaths.contains(path) else {
            return (2, "拒绝写入未授权的 LaunchDaemon 路径：\(path)")
        }
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("sfa14-" + UUID().uuidString + ".plist")
        do {
            try content.write(to: tmp, atomically: true, encoding: .utf8)
        } catch {
            return (1, "写入临时配置失败：\(error.localizedDescription)")
        }
        defer { try? FileManager.default.removeItem(at: tmp) }
        return runAdminScript("/usr/bin/install -o root -g wheel -m 644 \(shellQuote(tmp.path)) \(shellQuote(path))")
    }

    static func runAdminRemovePlist(path: String) -> (Int32, String) {
        guard adminPlistPaths.contains(path) else {
            return (2, "拒绝删除未授权的 LaunchDaemon 路径：\(path)")
        }
        return runAdminScript("/bin/rm -f \(shellQuote(path))")
    }

    static func runAdminBootout(label: String) -> (Int32, String) {
        guard adminLaunchLabels.contains(label) else {
            return (2, "拒绝操作未授权的服务：\(label)")
        }
        return runAdminScript("/bin/launchctl bootout system/\(label) 2>/dev/null || true")
    }

    static func runAdminBootstrap(label: String, path: String) -> (Int32, String) {
        guard adminLaunchLabels.contains(label), adminPlistPaths.contains(path) else {
            return (2, "拒绝加载未授权的 LaunchDaemon")
        }
        return runAdminScript("/bin/launchctl bootstrap system \(shellQuote(path))")
    }

    // MARK: - Read-only helpers

    static func sysctlRead(_ key: String) -> String {
        let (rc, out) = run("/usr/sbin/sysctl", ["-n", key])
        return rc == 0 ? out : "不可用"
    }

    static func isLaunchDaemonLoaded(_ label: String) -> Bool {
        let (rc, _) = run("/bin/launchctl", ["print", "system/\(label)"])
        return rc == 0
    }

    static func isProcessRunning(_ name: String) -> Bool {
        let (rc, _) = run("/usr/bin/pgrep", ["-x", name])
        return rc == 0
    }

    static func defaultsRead(_ path: String, _ key: String) -> String {
        let (rc, out) = run("/usr/bin/defaults", ["read", path, key])
        return rc == 0 ? out : "未设置"
    }
}
