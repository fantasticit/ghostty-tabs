import AppKit

/// The top of the sidebar: window controls, new tab, and a drag area.
///
/// This is plain AppKit stacked over the SwiftUI terminal view, on purpose. The
/// sidebar below it reaches into the titlebar's safe area and contains a real
/// NSScrollView, which takes clicks from SwiftUI controls placed there, and
/// hosting those controls separately left their layout at SwiftUI's mercy.
final class TabSidebarHeaderView: NSView {
    static let height: CGFloat = 40

    private let model: TabSidebarModel
    private var lights: [TrafficLight] = []
    private var widthConstraint: NSLayoutConstraint?
    private var defaultsObserver: NSObjectProtocol?

    init(model: TabSidebarModel) {
        self.model = model
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        lights = [
            TrafficLight(color: NSColor(red: 1, green: 0.37, blue: 0.34, alpha: 1), symbol: "xmark") { [weak model] in
                model?.closeWindow()
            },
            TrafficLight(color: NSColor(red: 1, green: 0.74, blue: 0.18, alpha: 1), symbol: "minus") { [weak model] in
                model?.window?.miniaturize(nil)
            },
            TrafficLight(color: NSColor(red: 0.16, green: 0.78, blue: 0.25, alpha: 1),
                         symbol: "arrow.up.left.and.arrow.down.right") { [weak model] in
                model?.toggleFullscreen()
            },
        ]

        var leading: CGFloat = 14
        for light in lights {
            addSubview(light)
            NSLayoutConstraint.activate([
                light.leadingAnchor.constraint(equalTo: leadingAnchor, constant: leading),
                light.centerYAnchor.constraint(equalTo: topAnchor, constant: 20),
                light.widthAnchor.constraint(equalToConstant: TrafficLight.size),
                light.heightAnchor.constraint(equalToConstant: TrafficLight.size),
            ])
            leading += TrafficLight.size + 8
        }

        let plus = FirstClickButton(
            image: NSImage(systemSymbolName: "plus", accessibilityDescription: "New Tab") ?? NSImage(),
            target: self,
            action: #selector(newTab))
        plus.translatesAutoresizingMaskIntoConstraints = false
        plus.isBordered = false
        plus.contentTintColor = .secondaryLabelColor
        plus.toolTip = "New Tab"
        addSubview(plus)
        NSLayoutConstraint.activate([
            plus.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            plus.centerYAnchor.constraint(equalTo: topAnchor, constant: 20),
            plus.widthAnchor.constraint(equalToConstant: 28),
            plus.heightAnchor.constraint(equalToConstant: 28),
        ])

        addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self))

        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: nil,
            queue: .main) { [weak self] _ in self?.syncWithSidebar() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        if let defaultsObserver { NotificationCenter.default.removeObserver(defaultsObserver) }
    }

    /// Pins the header to the top left of the terminal window's content.
    func attach(to container: NSView) {
        container.addSubview(self)
        let width = widthAnchor.constraint(equalToConstant: 0)
        widthConstraint = width
        NSLayoutConstraint.activate([
            topAnchor.constraint(equalTo: container.topAnchor),
            leadingAnchor.constraint(equalTo: container.leadingAnchor),
            heightAnchor.constraint(equalToConstant: Self.height),
            width,
        ])
        syncWithSidebar()
    }

    private func syncWithSidebar() {
        let defaults = UserDefaults.standard
        isHidden = !(defaults.object(forKey: TabSidebarDefaults.visibleKey) as? Bool ?? true)
        widthConstraint?.constant = defaults.object(forKey: TabSidebarDefaults.widthKey) as? CGFloat ?? 240
    }

    @objc private func newTab() {
        model.newTab()
    }

    override func mouseEntered(with event: NSEvent) { setLightsHovered(true) }
    override func mouseExited(with event: NSEvent) { setLightsHovered(false) }

    private func setLightsHovered(_ hovered: Bool) {
        lights.forEach { $0.showsSymbol = hovered }
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            window?.zoom(nil)
        } else {
            window?.performDrag(with: event)
        }
    }
}

private final class FirstClickButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// One window control, drawn here because the standard buttons need a titlebar.
private final class TrafficLight: NSView {
    static let size: CGFloat = 12

    var showsSymbol = false {
        didSet { symbolView.isHidden = !showsSymbol }
    }

    private let color: NSColor
    private let action: () -> Void
    private let symbolView = NSImageView()
    private var pressed = false {
        didSet { needsDisplay = true }
    }

    init(color: NSColor, symbol: String, action: @escaping () -> Void) {
        self.color = color
        self.action = action
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false

        symbolView.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 7, weight: .bold))
        symbolView.contentTintColor = .black.withAlphaComponent(0.6)
        symbolView.isHidden = true
        symbolView.frame = NSRect(x: 0, y: 0, width: Self.size, height: Self.size)
        addSubview(symbolView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ dirtyRect: NSRect) {
        (pressed ? color.blended(withFraction: 0.25, of: .black) ?? color : color).setFill()
        NSBezierPath(ovalIn: bounds).fill()
    }

    // Clicks land on this view, not the symbol drawn on top of it.
    override func hitTest(_ point: NSPoint) -> NSView? {
        frame.contains(point) ? self : nil
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        pressed = true
    }

    override func mouseUp(with event: NSEvent) {
        pressed = false
        if bounds.contains(convert(event.locationInWindow, from: nil)) { action() }
    }
}
