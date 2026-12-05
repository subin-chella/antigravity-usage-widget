import AppKit
import SwiftUI

final class DesktopWidgetWindow: NSPanel {
    private static let posXKey = "desktopWidgetPosX"
    private static let posYKey = "desktopWidgetPosY"

    private let visualEffectView = NSVisualEffectView()

    init<Content: View>(rootView: Content, pinMode: WidgetPinMode) {
        let initialRect = NSRect(x: 40, y: 40, width: 304, height: 240)
        super.init(
            contentRect: initialRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .utilityWindow

        applyPinMode(pinMode)

        visualEffectView.material = .hudWindow
        visualEffectView.blendingMode = .behindWindow
        visualEffectView.state = .active
        visualEffectView.wantsLayer = true
        visualEffectView.layer?.cornerRadius = 18
        visualEffectView.layer?.masksToBounds = true
        visualEffectView.layer?.borderWidth = 1
        visualEffectView.layer?.borderColor = NSColor.white.withAlphaComponent(0.16).cgColor

        let hosting = NSHostingView(rootView: rootView)
        hosting.translatesAutoresizingMaskIntoConstraints = false
        visualEffectView.addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.leadingAnchor.constraint(equalTo: visualEffectView.leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: visualEffectView.trailingAnchor),
            hosting.topAnchor.constraint(equalTo: visualEffectView.topAnchor),
            hosting.bottomAnchor.constraint(equalTo: visualEffectView.bottomAnchor)
        ])

        contentView = visualEffectView
        restoreOrPlaceDefaultPosition()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(windowDidMoveNotification),
            name: NSWindow.didMoveNotification,
            object: self
        )
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func updateRootView<Content: View>(_ rootView: Content) {
        for subview in visualEffectView.subviews {
            subview.removeFromSuperview()
        }
        let hosting = NSHostingView(rootView: rootView)
        hosting.translatesAutoresizingMaskIntoConstraints = false
        visualEffectView.addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.leadingAnchor.constraint(equalTo: visualEffectView.leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: visualEffectView.trailingAnchor),
            hosting.topAnchor.constraint(equalTo: visualEffectView.topAnchor),
            hosting.bottomAnchor.constraint(equalTo: visualEffectView.bottomAnchor)
        ])
        let fitting = hosting.fittingSize
        if fitting.height > 80 {
            let currentTop = frame.maxY
            setFrame(
                NSRect(x: frame.origin.x, y: currentTop - fitting.height, width: fitting.width, height: fitting.height),
                display: true
            )
        }
    }

    func applyPinMode(_ mode: WidgetPinMode) {
        switch mode {
        case .desktop:
            let desktopIconLevel = Int(CGWindowLevelForKey(.desktopIconWindow))
            level = NSWindow.Level(rawValue: desktopIconLevel + 1)
            collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        case .floating:
            level = .floating
            collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        }
    }

    private func restoreOrPlaceDefaultPosition() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: Self.posXKey) != nil && defaults.object(forKey: Self.posYKey) != nil {
            let x = defaults.double(forKey: Self.posXKey)
            let y = defaults.double(forKey: Self.posYKey)
            setFrameOrigin(NSPoint(x: x, y: y))
            return
        }
        if let screen = NSScreen.main {
            let visible = screen.visibleFrame
            let x = visible.maxX - frame.width - 24
            let y = visible.maxY - frame.height - 24
            setFrameOrigin(NSPoint(x: x, y: y))
        }
    }

    @objc private func windowDidMoveNotification(_ notification: Notification) {
        UserDefaults.standard.set(frame.origin.x, forKey: Self.posXKey)
        UserDefaults.standard.set(frame.origin.y, forKey: Self.posYKey)
    }
}
