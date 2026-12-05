import Foundation
import Combine

final class UsageService: ObservableObject {
    @Published var groups: [UsageGroup] = []
    @Published var overviewDescription: String?
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published var lastUpdated: Date?
    @Published var now: Date = Date()

    @Published var refreshIntervalMinutes: Int {
        didSet {
            UserDefaults.standard.set(refreshIntervalMinutes, forKey: "refreshIntervalMinutes")
            restartRefreshTimer()
        }
    }

    private var refreshTimer: Timer?
    private var clockTimer: Timer?
    private let queue = DispatchQueue(label: "com.antigravity.usage-fetch", qos: .userInitiated)

    init() {
        let saved = UserDefaults.standard.integer(forKey: "refreshIntervalMinutes")
        self.refreshIntervalMinutes = saved > 0 ? saved : 5
        startTimers()
        refresh()
    }

    deinit {
        refreshTimer?.invalidate()
        clockTimer?.invalidate()
    }

    private func startTimers() {
        restartRefreshTimer()
        clockTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            self?.now = Date()
        }
    }

    private func restartRefreshTimer() {
        refreshTimer?.invalidate()
        let interval = TimeInterval(max(1, refreshIntervalMinutes) * 60)
        refreshTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.refresh()
        }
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
        DispatchQueue.main.async {
            self.isLoading = true
            self.errorMessage = nil
        }

        queue.async { [weak self] in
            guard let self = self else { return }
            let result = self.runAgyUsage()
            DispatchQueue.main.async {
                self.isLoading = false
                self.now = Date()
                switch result {
                case .success(let data):
                    self.groups = data.groups
                    self.overviewDescription = data.description
                    self.lastUpdated = Date()
                    self.errorMessage = nil
                case .failure(let error):
                    self.errorMessage = error.localizedDescription
                }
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
        guard let str = String(data: data, encoding: .utf8) else { return nil }
        guard let start = str.firstIndex(of: "{"),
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

    var lastUpdatedText: String {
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
