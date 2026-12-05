import AppKit

final class DesktopWidgetWindow: NSPanel {
    private static let posXKey = "desktopWidgetPosX"
    private static let posYKey = "desktopWidgetPosY"

    private let backdropView = NSView()
    let cardView: UsageCardNSView

    init(actions: UsageCardActions, pinMode: WidgetPinMode) {
        self.cardView = UsageCardNSView(isDesktopWidget: true, actions: actions)
        let initialRect = NSRect(x: 40, y: 40, width: 296, height: 220)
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
        animationBehavior = .none

        applyPinMode(pinMode)

        // Lightweight translucent CALayer surface (no live GPU backdrop blur)
        backdropView.wantsLayer = true
        backdropView.layer?.cornerRadius = 16
        backdropView.layer?.masksToBounds = true
        backdropView.layer?.backgroundColor = NSColor.windowBackgroundColor.withAlphaComponent(0.88).cgColor
        backdropView.layer?.borderWidth = 1
        backdropView.layer?.borderColor = NSColor.labelColor.withAlphaComponent(0.14).cgColor

        backdropView.addSubview(cardView)
        NSLayoutConstraint.activate([
            cardView.leadingAnchor.constraint(equalTo: backdropView.leadingAnchor),
            cardView.trailingAnchor.constraint(equalTo: backdropView.trailingAnchor),
            cardView.topAnchor.constraint(equalTo: backdropView.topAnchor),
            cardView.bottomAnchor.constraint(equalTo: backdropView.bottomAnchor)
        ])

        contentView = backdropView
        restoreOrPlaceDefaultPosition()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(windowDidMoveNotification),
            name: NSWindow.didMoveNotification,
            object: self
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func resizeToFitContent() {
        backdropView.layoutSubtreeIfNeeded()
        let size = cardView.fittingSize
        if size.height > 60 {
            let currentTop = frame.maxY
            setFrame(
                NSRect(x: frame.origin.x, y: currentTop - size.height, width: size.width, height: size.height),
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
