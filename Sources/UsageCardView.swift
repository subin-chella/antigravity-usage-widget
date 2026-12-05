import SwiftUI

struct UsageCardView: View {
    @ObservedObject var service: UsageService
    let isDesktopWidget: Bool
    let isDesktopWidgetVisible: Bool
    let pinMode: WidgetPinMode
    let launchAtLogin: Bool
    let onToggleDesktopWidget: () -> Void
    let onCyclePinMode: () -> Void
    let onToggleLaunchAtLogin: () -> Void
    let onQuit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            headerView

            if let error = service.errorMessage, service.groups.isEmpty {
                errorView(message: error)
            } else if service.groups.isEmpty {
                loadingPlaceholder
            } else {
                VStack(spacing: 10) {
                    ForEach(service.groups) { group in
                        GroupUsageCard(group: group, now: service.now)
                    }
                }
            }

            if let error = service.errorMessage, !service.groups.isEmpty {
                HStack(spacing: 5) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 10))
                        .foregroundColor(.orange)
                    Text(error)
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }

            footerView
        }
        .padding(14)
        .frame(width: isDesktopWidget ? 304 : 320)
    }

    private var headerView: some View {
        HStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.25, green: 0.52, blue: 0.98),
                                Color(red: 0.58, green: 0.36, blue: 0.96)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 24, height: 24)
                Image(systemName: "sparkles")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text("Antigravity Usage")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.primary)
                Text(service.lastUpdatedText)
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
            }

            Spacer()

            if isDesktopWidget {
                HStack(spacing: 4) {
                    Button(action: onCyclePinMode) {
                        Image(systemName: pinMode.icon)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(pinMode == .floating ? .accentColor : .secondary)
                            .frame(width: 22, height: 22)
                            .background(Color.primary.opacity(0.06))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help(pinMode == .floating ? "Pinned: Always on Top (click for Desktop)" : "Pinned: On Desktop (click for Always on Top)")

                    Button(action: onToggleDesktopWidget) {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.secondary)
                            .frame(width: 22, height: 22)
                            .background(Color.primary.opacity(0.06))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Hide Desktop Widget")
                }
            }

            Button(action: { service.refresh() }) {
                Group {
                    if service.isLoading {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.65)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.secondary)
                    }
                }
                .frame(width: 24, height: 24)
                .background(Color.primary.opacity(0.06))
                .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(service.isLoading)
            .help("Refresh usage now")
        }
    }

    private var loadingPlaceholder: some View {
        VStack(spacing: 8) {
            ProgressView()
                .controlSize(.small)
            Text("Checking Antigravity quotas…")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }

    private func errorView(message: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(.orange)
                Text("Couldn't fetch usage")
                    .font(.system(size: 12, weight: .semibold))
            }
            Text(message)
                .font(.system(size: 11))
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Retry") {
                service.refresh()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .padding(.top, 2)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    @ViewBuilder
    private var footerView: some View {
        if !isDesktopWidget {
            Divider()
                .opacity(0.5)

            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Button(action: onToggleDesktopWidget) {
                        HStack(spacing: 5) {
                            Image(systemName: isDesktopWidgetVisible ? "macwindow.badge.plus" : "macwindow")
                                .font(.system(size: 11))
                            Text(isDesktopWidgetVisible ? "Hide Desktop Widget" : "Show Desktop Widget")
                                .font(.system(size: 11, weight: .medium))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(isDesktopWidgetVisible ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.06))
                        .foregroundColor(isDesktopWidgetVisible ? .accentColor : .primary)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    if isDesktopWidgetVisible {
                        Button(action: onCyclePinMode) {
                            HStack(spacing: 4) {
                                Image(systemName: pinMode.icon)
                                    .font(.system(size: 10))
                                Text(pinMode == .floating ? "Top" : "Desktop")
                                    .font(.system(size: 11, weight: .medium))
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Color.primary.opacity(0.06))
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .help("Switch between Desktop wallpaper level and Always on Top")
                    }
                }

                HStack {
                    Menu {
                        ForEach([1, 5, 15, 30], id: \.self) { mins in
                            Button {
                                service.refreshIntervalMinutes = mins
                            } label: {
                                if service.refreshIntervalMinutes == mins {
                                    Text("Every \(mins) min ✓")
                                } else {
                                    Text("Every \(mins) min")
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "clock")
                                .font(.system(size: 10))
                            Text("\(service.refreshIntervalMinutes)m")
                                .font(.system(size: 11))
                        }
                        .foregroundColor(.secondary)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()

                    Spacer()

                    Button(action: onToggleLaunchAtLogin) {
                        HStack(spacing: 4) {
                            Image(systemName: launchAtLogin ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 10))
                                .foregroundColor(launchAtLogin ? .accentColor : .secondary)
                            Text("Start at Login")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button(action: onQuit) {
                        Text("Quit")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct GroupUsageCard: View {
    let group: UsageGroup
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Circle()
                    .fill(group.accentColor)
                    .frame(width: 7, height: 7)
                Text(group.shortName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.primary)
                Spacer()
            }
            .help(group.description ?? group.name)

            VStack(spacing: 7) {
                ForEach(sortedBuckets) { bucket in
                    BucketRow(bucket: bucket, now: now)
                }
            }
        }
        .padding(10)
        .background(Color.primary.opacity(0.045))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 0.75)
        )
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    private var sortedBuckets: [UsageBucket] {
        group.buckets.sorted { a, b in
            if a.window == "5h" && b.window != "5h" { return true }
            if a.window != "5h" && b.window == "5h" { return false }
            return a.name < b.name
        }
    }
}

struct BucketRow: View {
    let bucket: UsageBucket
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(bucket.windowLabel)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)
                Spacer()
                Text(bucket.resetCountdownText(now: now))
                    .font(.system(size: 10))
                    .foregroundColor(.secondary.opacity(0.85))
                Text("\(bucket.percentInt)%")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.primary)
                    .frame(width: 34, alignment: .trailing)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.09))
                    Capsule()
                        .fill(bucket.statusColor)
                        .frame(width: max(4, geo.size.width * CGFloat(max(0, min(1, bucket.remainingFraction)))))
                        .animation(.easeOut(duration: 0.35), value: bucket.remainingFraction)
                }
            }
            .frame(height: 6)
        }
        .help(bucket.description ?? bucket.name)
    }
}
