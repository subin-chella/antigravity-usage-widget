import AppKit
import Combine
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let service = UsageService()
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var desktopWindow: DesktopWidgetWindow?
    private var cancellables = Set<AnyCancellable>()
    private var eventMonitor: Any?

    private let launchAgentLabel = "com.antigravity.usage-widget"

    private var isDesktopWidgetVisible: Bool {
        get {
            if UserDefaults.standard.object(forKey: "desktopWidgetVisible") == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: "desktopWidgetVisible")
        }
        set {
            UserDefaults.standard.set(newValue, forKey: "desktopWidgetVisible")
        }
    }

    private var pinMode: WidgetPinMode {
        get {
            let raw = UserDefaults.standard.string(forKey: "desktopWidgetPinMode") ?? WidgetPinMode.desktop.rawValue
            return WidgetPinMode(rawValue: raw) ?? .desktop
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: "desktopWidgetPinMode")
        }
    }

    private var launchAgentURL: URL {
        URL(fileURLWithPath: NSHomeDirectory())
            .appendingPathComponent("Library/LaunchAgents/\(launchAgentLabel).plist")
    }

    private var isLaunchAtLoginEnabled: Bool {
        FileManager.default.fileExists(atPath: launchAgentURL.path)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        setupStatusItem()
        setupPopover()
        setupDesktopWidget()
        observeService()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem.button else { return }

        if let image = NSImage(systemSymbolName: "sparkles", accessibilityDescription: "Antigravity Usage") {
            image.isTemplate = true
            button.image = image
            button.imagePosition = .imageLeading
        }
        button.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        button.title = " …"
        button.action = #selector(handleStatusItemClick(_:))
        button.target = self
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    private func setupPopover() {
        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        refreshPopoverContent()
    }

    private func makeCardView(isDesktopWidget: Bool) -> UsageCardView {
        UsageCardView(
            service: service,
            isDesktopWidget: isDesktopWidget,
            isDesktopWidgetVisible: isDesktopWidgetVisible,
            pinMode: pinMode,
            launchAtLogin: isLaunchAtLoginEnabled,
            onToggleDesktopWidget: { [weak self] in
                self?.toggleDesktopWidget()
            },
            onCyclePinMode: { [weak self] in
                self?.cyclePinMode()
            },
            onToggleLaunchAtLogin: { [weak self] in
                self?.toggleLaunchAtLogin()
            },
            onQuit: {
                NSApp.terminate(nil)
            }
        )
    }

    private func refreshPopoverContent() {
        let controller = NSHostingController(rootView: makeCardView(isDesktopWidget: false))
        popover.contentViewController = controller
    }

    private func setupDesktopWidget() {
        let window = DesktopWidgetWindow(rootView: makeCardView(isDesktopWidget: true), pinMode: pinMode)
        desktopWindow = window
        if isDesktopWidgetVisible {
            window.orderFrontRegardless()
        }
    }

    private func refreshDesktopWidgetContent() {
        desktopWindow?.updateRootView(makeCardView(isDesktopWidget: true))
    }

    private func observeService() {
        service.$groups
            .combineLatest(service.$isLoading)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _, _ in
                guard let self = self else { return }
                self.statusItem.button?.title = " " + self.service.menuBarSummary
                self.refreshDesktopWidgetContent()
            }
            .store(in: &cancellables)
    }

    @objc private func handleStatusItemClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            togglePopover(sender)
            return
        }
        if event.type == .rightMouseUp {
            showContextMenu()
        } else {
            togglePopover(sender)
        }
    }

    private func togglePopover(_ sender: NSStatusBarButton) {
        if popover.isShown {
            closePopover()
        } else {
            refreshPopoverContent()
            popover.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
            eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                self?.closePopover()
            }
        }
    }

    private func closePopover() {
        popover.performClose(nil)
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }

    private func showContextMenu() {
        let menu = NSMenu()
        menu.addItem(withTitle: "Refresh Now", action: #selector(menuRefresh), keyEquivalent: "r")
        menu.addItem(.separator())

        let toggleTitle = isDesktopWidgetVisible ? "Hide Desktop Widget" : "Show Desktop Widget"
        menu.addItem(withTitle: toggleTitle, action: #selector(menuToggleWidget), keyEquivalent: "w")

        let pinTitle = pinMode == .desktop ? "Pin Always on Top" : "Pin on Desktop"
        menu.addItem(withTitle: pinTitle, action: #selector(menuCyclePin), keyEquivalent: "p")

        let loginItem = NSMenuItem(title: "Start at Login", action: #selector(menuToggleLogin), keyEquivalent: "")
        loginItem.state = isLaunchAtLoginEnabled ? .on : .off
        menu.addItem(loginItem)

        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Antigravity Usage", action: #selector(menuQuit), keyEquivalent: "q")

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuRefresh() { service.refresh() }
    @objc private func menuToggleWidget() { toggleDesktopWidget() }
    @objc private func menuCyclePin() { cyclePinMode() }
    @objc private func menuToggleLogin() { toggleLaunchAtLogin() }
    @objc private func menuQuit() { NSApp.terminate(nil) }

    private func toggleDesktopWidget() {
        isDesktopWidgetVisible.toggle()
        if isDesktopWidgetVisible {
            refreshDesktopWidgetContent()
            desktopWindow?.applyPinMode(pinMode)
            desktopWindow?.orderFrontRegardless()
        } else {
            desktopWindow?.orderOut(nil)
        }
        refreshPopoverContent()
    }

    private func cyclePinMode() {
        pinMode = (pinMode == .desktop) ? .floating : .desktop
        desktopWindow?.applyPinMode(pinMode)
        if isDesktopWidgetVisible {
            desktopWindow?.orderFrontRegardless()
        }
        refreshDesktopWidgetContent()
        refreshPopoverContent()
    }

    private func toggleLaunchAtLogin() {
        let fm = FileManager.default
        if isLaunchAtLoginEnabled {
            try? fm.removeItem(at: launchAgentURL)
        } else {
            let executablePath = Bundle.main.executablePath ?? ProcessInfo.processInfo.arguments[0]
            let plist: [String: Any] = [
                "Label": launchAgentLabel,
                "ProgramArguments": [executablePath],
                "RunAtLoad": true,
                "KeepAlive": false
            ]
            let dir = launchAgentURL.deletingLastPathComponent()
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
            if let data = try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0) {
                try? data.write(to: launchAgentURL)
            }
        }
        refreshPopoverContent()
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
