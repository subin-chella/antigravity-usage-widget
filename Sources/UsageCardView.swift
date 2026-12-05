import AppKit

final class CapsuleProgressBar: NSView {
    private let trackLayer = CALayer()
    private let fillLayer = CALayer()
    var fraction: CGFloat = 0 { didSet { needsLayout = true } }
    var fillColor: NSColor = .systemGreen { didSet { needsLayout = true } }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.addSublayer(trackLayer)
        layer?.addSublayer(fillLayer)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        let h = bounds.height
        let radius = h / 2
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        trackLayer.frame = bounds
        trackLayer.cornerRadius = radius
        trackLayer.backgroundColor = NSColor.labelColor.withAlphaComponent(0.10).cgColor

        let clamped = max(0, min(1, fraction))
        let fillW = max(4, bounds.width * clamped)
        fillLayer.frame = CGRect(x: 0, y: 0, width: fillW, height: h)
        fillLayer.cornerRadius = radius
        fillLayer.backgroundColor = fillColor.cgColor
        CATransaction.commit()
    }
}

struct UsageCardActions {
    let onRefresh: () -> Void
    let onToggleDesktopWidget: () -> Void
    let onCyclePinMode: () -> Void
    let onSelectInterval: (Int) -> Void
    let onToggleLaunchAtLogin: () -> Void
    let onQuit: () -> Void
}

final class UsageCardNSView: NSView {
    private let isDesktopWidget: Bool
    private let actions: UsageCardActions

    private let stack = NSStackView()
    private let subtitleLabel = NSTextField(labelWithString: "")
    private let refreshButton = NSButton()
    private var pinButton: NSButton?
    private let contentStack = NSStackView()
    private let footerStack = NSStackView()
    private var toggleWidgetButton: NSButton?
    private var footerPinButton: NSButton?
    private var intervalPopup: NSPopUpButton?
    private var loginButton: NSButton?

    init(isDesktopWidget: Bool, actions: UsageCardActions) {
        self.isDesktopWidget = isDesktopWidget
        self.actions = actions
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        setupUI()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setupUI() {
        let cardWidth: CGFloat = isDesktopWidget ? 296 : 312
        widthAnchor.constraint(equalToConstant: cardWidth).isActive = true

        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12)
        ])

        stack.addArrangedSubview(buildHeader())

        contentStack.orientation = .vertical
        contentStack.alignment = .leading
        contentStack.spacing = 8
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        stack.addArrangedSubview(contentStack)
        contentStack.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true

        if !isDesktopWidget {
            let sep = NSBox()
            sep.boxType = .separator
            sep.translatesAutoresizingMaskIntoConstraints = false
            stack.addArrangedSubview(sep)
            sep.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true

            buildFooter()
            stack.addArrangedSubview(footerStack)
            footerStack.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
        }
    }

    private func buildHeader() -> NSView {
        let row = NSStackView()
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 8
        row.translatesAutoresizingMaskIntoConstraints = false

        let badge = NSView()
        badge.wantsLayer = true
        badge.layer?.backgroundColor = NSColor(red: 0.36, green: 0.45, blue: 0.96, alpha: 1).cgColor
        badge.layer?.cornerRadius = 6
        badge.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            badge.widthAnchor.constraint(equalToConstant: 24),
            badge.heightAnchor.constraint(equalToConstant: 24)
        ])

        let icon = NSImageView()
        if let img = NSImage(systemSymbolName: "sparkles", accessibilityDescription: nil) {
            icon.image = img
            icon.contentTintColor = .white
        }
        icon.translatesAutoresizingMaskIntoConstraints = false
        badge.addSubview(icon)
        NSLayoutConstraint.activate([
            icon.centerXAnchor.constraint(equalTo: badge.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: badge.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: 13),
            icon.heightAnchor.constraint(equalToConstant: 13)
        ])
        row.addArrangedSubview(badge)

        let titleStack = NSStackView()
        titleStack.orientation = .vertical
        titleStack.alignment = .leading
        titleStack.spacing = 1

        let title = NSTextField(labelWithString: "Antigravity Usage")
        title.font = .systemFont(ofSize: 13, weight: .semibold)
        title.textColor = .labelColor

        subtitleLabel.font = .systemFont(ofSize: 10)
        subtitleLabel.textColor = .secondaryLabelColor

        titleStack.addArrangedSubview(title)
        titleStack.addArrangedSubview(subtitleLabel)
        row.addArrangedSubview(titleStack)

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        row.addArrangedSubview(spacer)

        if isDesktopWidget {
            let pin = makeIconButton(symbol: "menubar.dock.rectangle", tooltip: "Toggle Desktop / Always on Top", action: #selector(didTapPin))
            pinButton = pin
            row.addArrangedSubview(pin)

            let close = makeIconButton(symbol: "xmark", tooltip: "Hide Desktop Widget", action: #selector(didTapToggleWidget))
            row.addArrangedSubview(close)
        }

        configureIconButton(refreshButton, symbol: "arrow.clockwise", tooltip: "Refresh usage now", action: #selector(didTapRefresh))
        row.addArrangedSubview(refreshButton)

        row.widthAnchor.constraint(equalToConstant: isDesktopWidget ? 268 : 284).isActive = true
        return row
    }

    private func buildFooter() {
        footerStack.orientation = .vertical
        footerStack.alignment = .leading
        footerStack.spacing = 8
        footerStack.translatesAutoresizingMaskIntoConstraints = false

        let topRow = NSStackView()
        topRow.orientation = .horizontal
        topRow.spacing = 6

        let toggleBtn = NSButton(title: "Show Desktop Widget", target: self, action: #selector(didTapToggleWidget))
        toggleBtn.bezelStyle = .rounded
        toggleBtn.controlSize = .small
        toggleWidgetButton = toggleBtn
        topRow.addArrangedSubview(toggleBtn)

        let pinBtn = NSButton(title: "Desktop", target: self, action: #selector(didTapPin))
        pinBtn.bezelStyle = .rounded
        pinBtn.controlSize = .small
        footerPinButton = pinBtn
        topRow.addArrangedSubview(pinBtn)

        footerStack.addArrangedSubview(topRow)

        let bottomRow = NSStackView()
        bottomRow.orientation = .horizontal
        bottomRow.alignment = .centerY
        bottomRow.spacing = 8

        let popup = NSPopUpButton(frame: .zero, pullsDown: false)
        popup.controlSize = .small
        popup.font = .systemFont(ofSize: 11)
        popup.isBordered = false
        for (title, tag) in [("5m", 5), ("15m", 15), ("30m", 30), ("Manual", 0)] {
            popup.addItem(withTitle: title)
            popup.lastItem?.tag = tag
        }
        popup.target = self
        popup.action = #selector(didSelectInterval(_:))
        intervalPopup = popup
        bottomRow.addArrangedSubview(popup)

        let loginBtn = NSButton(checkboxWithTitle: "Login", target: self, action: #selector(didTapLogin))
        loginBtn.controlSize = .small
        loginBtn.font = .systemFont(ofSize: 11)
        loginButton = loginBtn
        bottomRow.addArrangedSubview(loginBtn)

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        bottomRow.addArrangedSubview(spacer)

        let quitBtn = NSButton(title: "Quit", target: self, action: #selector(didTapQuit))
        quitBtn.bezelStyle = .inline
        quitBtn.isBordered = false
        quitBtn.font = .systemFont(ofSize: 11, weight: .medium)
        quitBtn.contentTintColor = .secondaryLabelColor
        bottomRow.addArrangedSubview(quitBtn)

        footerStack.addArrangedSubview(bottomRow)
        bottomRow.widthAnchor.constraint(equalTo: footerStack.widthAnchor).isActive = true
    }

    private func makeIconButton(symbol: String, tooltip: String, action: Selector) -> NSButton {
        let btn = NSButton()
        configureIconButton(btn, symbol: symbol, tooltip: tooltip, action: action)
        return btn
    }

    private func configureIconButton(_ btn: NSButton, symbol: String, tooltip: String, action: Selector) {
        btn.isBordered = false
        btn.wantsLayer = true
        btn.layer?.cornerRadius = 11
        btn.layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.07).cgColor
        btn.image = NSImage(systemSymbolName: symbol, accessibilityDescription: tooltip)
        btn.contentTintColor = .secondaryLabelColor
        btn.toolTip = tooltip
        btn.target = self
        btn.action = action
        btn.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            btn.widthAnchor.constraint(equalToConstant: 22),
            btn.heightAnchor.constraint(equalToConstant: 22)
        ])
    }

    func update(
        service: UsageService,
        isDesktopWidgetVisible: Bool,
        pinMode: WidgetPinMode,
        launchAtLogin: Bool
    ) {
        let now = Date()
        let powerNote = UsageService.isOnBatteryPower && service.refreshIntervalMinutes > 0
            ? " · Battery \(service.effectiveIntervalMinutes)m"
            : ""
        subtitleLabel.stringValue = service.lastUpdatedText(now: now) + powerNote
        refreshButton.isEnabled = !service.isLoading
        refreshButton.alphaValue = service.isLoading ? 0.45 : 1.0

        if let pin = pinButton {
            pin.image = NSImage(
                systemSymbolName: pinMode == .floating ? "pin.fill" : "menubar.dock.rectangle",
                accessibilityDescription: nil
            )
            pin.contentTintColor = pinMode == .floating ? .controlAccentColor : .secondaryLabelColor
        }

        toggleWidgetButton?.title = isDesktopWidgetVisible ? "Hide Desktop Widget" : "Show Desktop Widget"
        footerPinButton?.isHidden = !isDesktopWidgetVisible
        footerPinButton?.title = pinMode == .floating ? "Top" : "Desktop"
        intervalPopup?.selectItem(withTag: service.refreshIntervalMinutes)
        loginButton?.state = launchAtLogin ? .on : .off

        for view in contentStack.arrangedSubviews {
            contentStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }

        if let err = service.errorMessage, service.groups.isEmpty {
            let label = NSTextField(wrappingLabelWithString: "Couldn't fetch usage: \(err)")
            label.font = .systemFont(ofSize: 11)
            label.textColor = .systemOrange
            contentStack.addArrangedSubview(label)
        } else if service.groups.isEmpty {
            let label = NSTextField(labelWithString: "Checking Antigravity quotas…")
            label.font = .systemFont(ofSize: 11)
            label.textColor = .secondaryLabelColor
            contentStack.addArrangedSubview(label)
        } else {
            for group in service.groups {
                let card = buildGroupCard(group: group, now: now)
                contentStack.addArrangedSubview(card)
                card.widthAnchor.constraint(equalTo: contentStack.widthAnchor).isActive = true
            }
            if let err = service.errorMessage {
                let warn = NSTextField(labelWithString: "⚠ \(err)")
                warn.font = .systemFont(ofSize: 10)
                warn.textColor = .systemOrange
                warn.lineBreakMode = .byTruncatingTail
                contentStack.addArrangedSubview(warn)
            }
        }
    }

    private func buildGroupCard(group: UsageGroup, now: Date) -> NSView {
        let container = NSView()
        container.wantsLayer = true
        container.layer?.cornerRadius = 10
        container.layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.055).cgColor
        container.layer?.borderWidth = 0.75
        container.layer?.borderColor = NSColor.labelColor.withAlphaComponent(0.07).cgColor
        container.translatesAutoresizingMaskIntoConstraints = false
        container.toolTip = group.description ?? group.name

        let inner = NSStackView()
        inner.orientation = .vertical
        inner.alignment = .leading
        inner.spacing = 7
        inner.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(inner)

        NSLayoutConstraint.activate([
            inner.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 10),
            inner.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -10),
            inner.topAnchor.constraint(equalTo: container.topAnchor, constant: 8),
            inner.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -8)
        ])

        let header = NSStackView()
        header.orientation = .horizontal
        header.alignment = .centerY
        header.spacing = 6

        let dot = NSView()
        dot.wantsLayer = true
        dot.layer?.cornerRadius = 3.5
        dot.layer?.backgroundColor = group.accentColor.cgColor
        dot.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            dot.widthAnchor.constraint(equalToConstant: 7),
            dot.heightAnchor.constraint(equalToConstant: 7)
        ])
        header.addArrangedSubview(dot)

        let nameLabel = NSTextField(labelWithString: group.shortName)
        nameLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        nameLabel.textColor = .labelColor
        header.addArrangedSubview(nameLabel)

        inner.addArrangedSubview(header)

        for bucket in group.sortedBuckets {
            let row = buildBucketRow(bucket: bucket, now: now)
            inner.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: inner.widthAnchor).isActive = true
        }

        return container
    }

    private func buildBucketRow(bucket: UsageBucket, now: Date) -> NSView {
        let box = NSStackView()
        box.orientation = .vertical
        box.alignment = .leading
        box.spacing = 4
        box.translatesAutoresizingMaskIntoConstraints = false
        box.toolTip = bucket.description ?? bucket.name

        let top = NSStackView()
        top.orientation = .horizontal
        top.alignment = .firstBaseline
        top.spacing = 6
        top.translatesAutoresizingMaskIntoConstraints = false

        let kindLabel = NSTextField(labelWithString: bucket.windowLabel)
        kindLabel.font = .systemFont(ofSize: 11, weight: .medium)
        kindLabel.textColor = .secondaryLabelColor
        top.addArrangedSubview(kindLabel)

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        top.addArrangedSubview(spacer)

        let resetLabel = NSTextField(labelWithString: bucket.resetCountdownText(now: now))
        resetLabel.font = .systemFont(ofSize: 10)
        resetLabel.textColor = .tertiaryLabelColor
        top.addArrangedSubview(resetLabel)

        let pctLabel = NSTextField(labelWithString: "\(bucket.percentInt)%")
        pctLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        pctLabel.textColor = .labelColor
        pctLabel.alignment = .right
        pctLabel.translatesAutoresizingMaskIntoConstraints = false
        pctLabel.widthAnchor.constraint(equalToConstant: 34).isActive = true
        top.addArrangedSubview(pctLabel)

        box.addArrangedSubview(top)
        top.widthAnchor.constraint(equalTo: box.widthAnchor).isActive = true

        let bar = CapsuleProgressBar()
        bar.fraction = CGFloat(bucket.clampedFraction)
        bar.fillColor = bucket.statusColor
        bar.translatesAutoresizingMaskIntoConstraints = false
        bar.heightAnchor.constraint(equalToConstant: 6).isActive = true
        box.addArrangedSubview(bar)
        bar.widthAnchor.constraint(equalTo: box.widthAnchor).isActive = true

        return box
    }

    @objc private func didTapRefresh() { actions.onRefresh() }
    @objc private func didTapToggleWidget() { actions.onToggleDesktopWidget() }
    @objc private func didTapPin() { actions.onCyclePinMode() }
    @objc private func didTapLogin() { actions.onToggleLaunchAtLogin() }
    @objc private func didTapQuit() { actions.onQuit() }
    @objc private func didSelectInterval(_ sender: NSPopUpButton) {
        if let tag = sender.selectedItem?.tag {
            actions.onSelectInterval(tag)
        }
    }
}
