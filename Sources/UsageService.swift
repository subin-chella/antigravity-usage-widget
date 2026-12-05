import AppKit
import Foundation
import IOKit.ps

final class UsageService {
    private(set) var groups: [UsageGroup] = []
    private(set) var isLoading: Bool = false
    private(set) var errorMessage: String?
    private(set) var lastUpdated: Date?

    var onChange: (() -> Void)?

    /// Base refresh interval in minutes (0 = manual only). Default: 15 min.
    /// Automatically doubled when running on battery to save energy.
    var refreshIntervalMinutes: Int {
        didSet {
            UserDefaults.standard.set(refreshIntervalMinutes, forKey: "refreshIntervalMinutes")
            scheduleNextRefresh()
            onChange?()
        }
    }

    private var refreshTimer: Timer?
    private var isPausedForSleep: Bool = false
    private let queue = DispatchQueue(label: "com.antigravity.usage-fetch", qos: .utility)

    init() {
        if UserDefaults.standard.object(forKey: "refreshIntervalMinutes") != nil {
            self.refreshIntervalMinutes = UserDefaults.standard.integer(forKey: "refreshIntervalMinutes")
        } else {
            self.refreshIntervalMinutes = 15
        }
        observeSystemSleep()
        scheduleNextRefresh()
        refresh()
    }

    deinit {
        refreshTimer?.invalidate()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    static var isOnBatteryPower: Bool {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let type = IOPSGetProvidingPowerSourceType(snapshot)?.takeRetainedValue() as? String else {
            return false
        }
        return type == kIOPSBatteryPowerValue
    }

    var effectiveIntervalMinutes: Int {
        guard refreshIntervalMinutes > 0 else { return 0 }
        return Self.isOnBatteryPower ? refreshIntervalMinutes * 2 : refreshIntervalMinutes
    }

    private func observeSystemSleep() {
        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(self, selector: #selector(handlePause), name: NSWorkspace.screensDidSleepNotification, object: nil)
        nc.addObserver(self, selector: #selector(handlePause), name: NSWorkspace.willSleepNotification, object: nil)
        nc.addObserver(self, selector: #selector(handlePause), name: NSWorkspace.sessionDidResignActiveNotification, object: nil)

        nc.addObserver(self, selector: #selector(handleResume), name: NSWorkspace.screensDidWakeNotification, object: nil)
        nc.addObserver(self, selector: #selector(handleResume), name: NSWorkspace.didWakeNotification, object: nil)
        nc.addObserver(self, selector: #selector(handleResume), name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
    }

    @objc private func handlePause() {
        isPausedForSleep = true
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    @objc private func handleResume() {
        guard isPausedForSleep else { return }
        isPausedForSleep = false
        let mins = effectiveIntervalMinutes
        if mins > 0 {
            let staleThreshold = TimeInterval(mins * 60)
            if lastUpdated == nil || Date().timeIntervalSince(lastUpdated!) >= staleThreshold {
                refresh()
            }
        }
        scheduleNextRefresh()
    }

    private func scheduleNextRefresh() {
        refreshTimer?.invalidate()
        refreshTimer = nil
        guard !isPausedForSleep else { return }

        let mins = effectiveIntervalMinutes
        guard mins > 0 else { return }

        let interval = TimeInterval(mins * 60)
        let timer = Timer(timeInterval: interval, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            self.refresh()
            self.scheduleNextRefresh()
        }
        // Coalesce wakeups with system timers so macOS App Nap stays active
        timer.tolerance = interval * 0.25
        RunLoop.main.add(timer, forMode: .common)
        refreshTimer = timer
    }

    static func resolveAgyPath() -> String? {
        let home = NSHomeDirectory()
        let candidates = [
            "\(home)/.local/bin/agy",
            "/opt/homebrew/bin/agy",
            "/usr/local/bin/agy",
            "/usr/bin/agy"
        ]
        let fm = FileManager.default
        for path in candidates where fm.isExecutableFile(atPath: path) {
            return path
        }
        return nil
    }

    func refresh() {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        onChange?()

        queue.async { [weak self] in
            guard let self = self else { return }
            let result = self.runAgyUsage()
            DispatchQueue.main.async {
                self.isLoading = false
                switch result {
                case .success(let data):
                    self.groups = data.groups
                    self.lastUpdated = Date()
                    self.errorMessage = nil
                case .failure(let error):
                    self.errorMessage = error.localizedDescription
                }
                self.onChange?()
            }
        }
    }

    private func runAgyUsage() -> Result<AgyUsageData, Error> {
        let process = Process()
        if let agyPath = Self.resolveAgyPath() {
            process.executableURL = URL(fileURLWithPath: agyPath)
            process.arguments = ["usage", "--json"]
        } else {
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = ["agy", "usage", "--json"]
        }

        var env = ProcessInfo.processInfo.environment
        let home = NSHomeDirectory()
        let extraPaths = "\(home)/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
        env["PATH"] = extraPaths + (env["PATH"].map { ":\($0)" } ?? "")
        process.environment = env

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        do {
            try process.run()
        } catch {
            return .failure(NSError(
                domain: "UsageService",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Could not launch `agy`: \(error.localizedDescription)"]
            ))
        }

        let stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
        let stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            let errText = String(data: stderrData, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let msg = errText.isEmpty ? "agy exited with status \(process.terminationStatus)" : errText
            return .failure(NSError(
                domain: "UsageService",
                code: Int(process.terminationStatus),
                userInfo: [NSLocalizedDescriptionKey: msg]
            ))
        }

        guard let jsonData = extractJSONObject(from: stdoutData) else {
            return .failure(NSError(
                domain: "UsageService",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Unexpected output from `agy usage --json`"]
            ))
        }

        do {
            let decoded = try JSONDecoder().decode(AgyUsageResponse.self, from: jsonData)
            if let data = decoded.command?.data {
                return .success(data)
            } else {
                return .failure(NSError(
                    domain: "UsageService",
                    code: 3,
                    userInfo: [NSLocalizedDescriptionKey: "No usage data returned (status: \(decoded.status))"]
                ))
            }
        } catch {
            return .failure(NSError(
                domain: "UsageService",
                code: 4,
                userInfo: [NSLocalizedDescriptionKey: "Failed to parse usage JSON: \(error.localizedDescription)"]
            ))
        }
    }

    private func extractJSONObject(from data: Data) -> Data? {
        guard let str = String(data: data, encoding: .utf8),
              let start = str.firstIndex(of: "{"),
              let end = str.lastIndex(of: "}") else {
            return nil
        }
        return String(str[start...end]).data(using: .utf8)
    }

    var menuBarSummary: String {
        if groups.isEmpty {
            return isLoading ? "…" : "—"
        }
        guard let gemini = groups.first(where: { $0.name.lowercased().contains("gemini") }) ?? groups.first else {
            return "—"
        }
        var parts: [String] = []
        if let weekly = gemini.weeklyBucket {
            parts.append("W \(weekly.percentInt)%")
        }
        if let fiveHour = gemini.fiveHourBucket {
            parts.append("5h \(fiveHour.percentInt)%")
        }
        return parts.isEmpty ? "—" : parts.joined(separator: " · ")
    }

    func lastUpdatedText(now: Date = Date()) -> String {
        guard let updated = lastUpdated else {
            return isLoading ? "Fetching…" : "Not yet updated"
        }
        let elapsed = Int(now.timeIntervalSince(updated))
        if elapsed < 45 {
            return "Updated just now"
        } else if elapsed < 3600 {
            return "Updated \(elapsed / 60)m ago"
        } else {
            return "Updated \(elapsed / 3600)h ago"
        }
    }
}
