import Foundation
import SwiftUI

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

struct UsageGroup: Decodable, Identifiable {
    let name: String
    let description: String?
    let buckets: [UsageBucket]

    var id: String { name }

    var shortName: String {
        let lower = name.lowercased()
        if lower.contains("gemini") { return "Gemini" }
        if lower.contains("claude") || lower.contains("gpt") { return "Claude / GPT" }
        return name
    }

    var menuBarLabel: String {
        let lower = name.lowercased()
        if lower.contains("gemini") { return "G" }
        if lower.contains("claude") || lower.contains("gpt") { return "C" }
        return String(name.prefix(1)).uppercased()
    }

    var accentColor: Color {
        let lower = name.lowercased()
        if lower.contains("gemini") { return Color(red: 0.26, green: 0.52, blue: 0.96) }
        if lower.contains("claude") || lower.contains("gpt") { return Color(red: 0.85, green: 0.47, blue: 0.34) }
        return .accentColor
    }

    var weeklyBucket: UsageBucket? {
        buckets.first { $0.window == "weekly" }
    }

    var fiveHourBucket: UsageBucket? {
        buckets.first { $0.window == "5h" }
    }

    var effectiveMinPercent: Int {
        let minFraction = buckets.map(\.remainingFraction).min() ?? 1.0
        return Int((minFraction * 100).rounded())
    }
}

struct UsageBucket: Decodable, Identifiable {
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

    var percentInt: Int {
        Int((max(0, min(1, remainingFraction)) * 100).rounded())
    }

    var windowLabel: String {
        switch window {
        case "5h": return "5-Hour"
        case "weekly": return "Weekly"
        default: return name
        }
    }

    var statusColor: Color {
        if remainingFraction > 0.50 {
            return Color(red: 0.20, green: 0.78, blue: 0.45)
        } else if remainingFraction > 0.20 {
            return Color(red: 0.96, green: 0.65, blue: 0.14)
        } else {
            return Color(red: 0.95, green: 0.30, blue: 0.30)
        }
    }

    var parsedResetDate: Date? {
        guard let resetTime = resetTime else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: resetTime), date.timeIntervalSince1970 > 86400 {
            return date
        }
        formatter.formatOptions = [.withInternetDateTime]
        if let date = formatter.date(from: resetTime), date.timeIntervalSince1970 > 86400 {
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

enum WidgetPinMode: String, CaseIterable {
    case desktop = "desktop"
    case floating = "floating"

    var label: String {
        switch self {
        case .desktop: return "On Desktop"
        case .floating: return "Always on Top"
        }
    }

    var icon: String {
        switch self {
        case .desktop: return "menubar.dock.rectangle"
        case .floating: return "pin.fill"
        }
    }
}
