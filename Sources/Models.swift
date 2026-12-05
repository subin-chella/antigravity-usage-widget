import AppKit
import Foundation

struct AgyUsageResponse: Decodable {
    let status: String
    let command: AgyUsageCommand?
}

struct AgyUsageCommand: Decodable {
    let name: String
    let data: AgyUsageData
}

struct AgyUsageData: Decodable {
    let description: String?
    let groups: [UsageGroup]
}

struct UsageGroup: Decodable {
    let name: String
    let description: String?
    let buckets: [UsageBucket]

    var shortName: String {
        let lower = name.lowercased()
        if lower.contains("gemini") { return "Gemini" }
        if lower.contains("claude") || lower.contains("gpt") { return "Claude / GPT" }
        return name
    }

    var accentColor: NSColor {
        let lower = name.lowercased()
        if lower.contains("gemini") { return NSColor(red: 0.26, green: 0.52, blue: 0.96, alpha: 1) }
        if lower.contains("claude") || lower.contains("gpt") { return NSColor(red: 0.85, green: 0.47, blue: 0.34, alpha: 1) }
        return .controlAccentColor
    }

    var weeklyBucket: UsageBucket? {
        buckets.first { $0.window == "weekly" }
    }

    var fiveHourBucket: UsageBucket? {
        buckets.first { $0.window == "5h" }
    }

    var sortedBuckets: [UsageBucket] {
        buckets.sorted { a, b in
            if a.window == "5h" && b.window != "5h" { return true }
            if a.window != "5h" && b.window == "5h" { return false }
            return a.name < b.name
        }
    }
}

struct UsageBucket: Decodable {
    let id: String
    let name: String
    let description: String?
    let window: String
    let remainingFraction: Double
    let resetTime: String?

    enum CodingKeys: String, CodingKey {
        case id, name, description, window
        case remainingFraction = "remaining_fraction"
        case resetTime = "reset_time"
    }

    var clampedFraction: Double {
        max(0, min(1, remainingFraction))
    }

    var percentInt: Int {
        Int((clampedFraction * 100).rounded())
    }

    var windowLabel: String {
        switch window {
        case "5h": return "5-Hour"
        case "weekly": return "Weekly"
        default: return name
        }
    }

    var statusColor: NSColor {
        if remainingFraction > 0.50 {
            return NSColor(red: 0.20, green: 0.78, blue: 0.45, alpha: 1)
        } else if remainingFraction > 0.20 {
            return NSColor(red: 0.96, green: 0.65, blue: 0.14, alpha: 1)
        } else {
            return NSColor(red: 0.95, green: 0.30, blue: 0.30, alpha: 1)
        }
    }

    private static let isoFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let isoStandard: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    var parsedResetDate: Date? {
        guard let resetTime = resetTime else { return nil }
        if let date = Self.isoFractional.date(from: resetTime), date.timeIntervalSince1970 > 86400 {
            return date
        }
        if let date = Self.isoStandard.date(from: resetTime), date.timeIntervalSince1970 > 86400 {
            return date
        }
        return nil
    }

    func resetCountdownText(now: Date = Date()) -> String {
        guard let date = parsedResetDate else {
            return percentInt >= 100 ? "Full" : "—"
        }
        let interval = date.timeIntervalSince(now)
        if interval <= 0 {
            return "Refreshing soon"
        }
        let totalMinutes = Int(interval / 60)
        let days = totalMinutes / (60 * 24)
        let hours = (totalMinutes % (60 * 24)) / 60
        let minutes = totalMinutes % 60

        if days > 0 {
            return "Resets in \(days)d \(hours)h"
        } else if hours > 0 {
            return "Resets in \(hours)h \(minutes)m"
        } else {
            return "Resets in \(max(1, minutes))m"
        }
    }
}

enum WidgetPinMode: String {
    case desktop = "desktop"
    case floating = "floating"
}
