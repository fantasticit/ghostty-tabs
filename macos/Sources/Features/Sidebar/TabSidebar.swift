import AppKit
import Combine
import SwiftUI

extension Notification.Name {
    /// The set of tabs, their order, or which one is selected changed.
    static let tabSidebarTabsChanged = Notification.Name("com.custw.ghostty-tabs.tabsChanged")
    /// A title or working directory changed.
    static let tabSidebarContentChanged = Notification.Name("com.custw.ghostty-tabs.contentChanged")
}

enum TabSidebarDefaults {
    static let visibleKey = "tabSidebarVisible"
    static let widthKey = "tabSidebarWidth"
}

/// The list of tabs shown in one window. Every native tab is its own window with
/// its own sidebar, and these stay in sync so that switching tabs looks like
/// nothing but the terminal changed.
final class TabSidebarModel: ObservableObject {
    struct Tab: Identifiable, Equatable {
        let id: ObjectIdentifier
        let index: Int
        let title: String
        let cwd: String
        let selected: Bool
        let running: Bool
    }

    @Published private(set) var tabs: [Tab] = []

    private weak var controller: TerminalController?
    var window: NSWindow? { controller?.window }
    private var cancellables: Set<AnyCancellable> = []
    private var contentReloadPending = false

    init(controller: TerminalController) {
        self.controller = controller
        let center = NotificationCenter.default

        center.publisher(for: .tabSidebarTabsChanged)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.reload() }
            .store(in: &cancellables)

        // Titles can change many times a second under an agent's spinner, and
        // only the window on screen needs them right away.
        center.publisher(for: .tabSidebarContentChanged)
            .sink { [weak self] _ in self?.scheduleContentReload() }
            .store(in: &cancellables)

        // Nothing reports a foreground process starting or exiting.
        Timer.publish(every: 1.5, tolerance: 0.5, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in self?.scheduleContentReload() }
            .store(in: &cancellables)
    }

    private func scheduleContentReload() {
        guard !contentReloadPending, controller?.window?.isVisible ?? false else { return }
        contentReloadPending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.contentReloadPending = false
            self?.reload()
        }
    }

    func reload() {
        guard let window = controller?.window else { return }
        let windows = window.tabbedWindows ?? [window]
        let selected = window.tabGroup?.selectedWindow ?? window
        let tabs = windows.enumerated().compactMap { index, tabWindow -> Tab? in
            guard let tab = tabWindow.windowController as? TerminalController else { return nil }
            let title = tabWindow.title
            let cwd = tab.focusedSurface?.pwd ?? ""
            return Tab(id: ObjectIdentifier(tab),
                       index: index,
                       title: Self.displayTitle(title, cwd: cwd, renamed: tab.titleOverride != nil),
                       cwd: cwd,
                       selected: tabWindow === selected,
                       running: Self.isSpinner(title) || tab.surfaceTree.contains { $0.needsConfirmQuit })
        }
        if tabs != self.tabs { self.tabs = tabs }
        GitStatusStore.shared.refresh(tabs.map(\.cwd))
    }

    /// Agent CLIs animate a braille spinner at the front of the title while busy.
    static func isSpinner(_ title: String) -> Bool {
        title.unicodeScalars.first.map { (0x2800...0x28FF).contains($0.value) } ?? false
    }

    /// Names a tab. At a prompt most shells title the terminal with the path,
    /// which reads the same for every tab, so those become the directory's name.
    /// Titles set by a program and titles set by the user are kept.
    static func displayTitle(_ title: String, cwd: String, renamed: Bool) -> String {
        if renamed { return title }
        var name = title
        if isSpinner(name) {
            name = String(String.UnicodeScalarView(name.unicodeScalars.dropFirst()))
                .trimmingCharacters(in: .whitespaces)
        }
        let isPath = ["…", "~", "/", "."].contains { name.hasPrefix($0) }
        guard !cwd.isEmpty, isPath || name.isEmpty || name == "👻" else { return name }
        return URL(fileURLWithPath: cwd).lastPathComponent
    }

    private func window(for tab: Tab) -> NSWindow? {
        let windows = controller?.window?.tabbedWindows ?? controller?.window.map { [$0] } ?? []
        return windows.first { ($0.windowController as? TerminalController).map(ObjectIdentifier.init) == tab.id }
    }

    func select(_ tab: Tab) {
        guard let window = window(for: tab) else { return }
        window.tabGroup?.selectedWindow = window
        window.makeKeyAndOrderFront(nil)
        // Selecting an already-key fullscreen tab doesn't call becomeKey again.
        // Restore the terminal responder after interacting with the sidebar.
        if window.attachedSheet == nil,
           let surface = (window.windowController as? TerminalController)?.focusedSurface {
            Ghostty.moveFocus(to: surface)
        }
    }

    func newTab() {
        controller?.newTab(nil)
    }

    func closeWindow() {
        controller?.closeWindow(nil)
    }

    func toggleFullscreen() {
        guard let controller, let surface = controller.focusedSurface else { return }
        controller.performAction("toggle_fullscreen", on: surface)
    }

    func close(_ tab: Tab) {
        guard let window = window(for: tab),
              let target = window.windowController as? TerminalController else { return }
        // The confirmation is a sheet, which needs its window on screen.
        if target.surfaceTree.contains(where: { $0.needsConfirmQuit }) { select(tab) }
        target.closeTab(nil)
    }

    func rename(_ tab: Tab) {
        select(tab)
        (window(for: tab)?.windowController as? TerminalController)?.promptTabTitle()
    }

    func move(from source: Int, to destination: Int) {
        guard source != destination,
              let group = controller?.window?.tabGroup,
              group.windows.indices.contains(source),
              group.windows.indices.contains(destination) else { return }
        let window = group.windows[source]
        let anchor = group.windows[destination]
        let wasSelected = group.selectedWindow === window

        NSAnimationContext.beginGrouping()
        NSAnimationContext.current.duration = 0
        group.removeWindow(window)
        anchor.addTabbedWindowSafely(window, ordered: source > destination ? .below : .above)
        if wasSelected { window.makeKey() }
        NSAnimationContext.endGrouping()

        (window.windowController as? TerminalController)?.relabelTabs()
    }
}

/// Reads git state off the main thread, shared by all windows.
final class GitStatusStore: ObservableObject {
    struct Info: Equatable {
        let branch: String
        let dirty: Bool
    }

    static let shared = GitStatusStore()

    @Published private(set) var info: [String: Info] = [:]

    private var fetched: [String: Date] = [:]
    private var inFlight: Set<String> = []
    private let queue = DispatchQueue(label: "com.custw.ghostty-tabs.git", qos: .utility)

    func refresh(_ paths: [String]) {
        for path in Set(paths) where !path.isEmpty && !inFlight.contains(path) {
            if let last = fetched[path], Date().timeIntervalSince(last) < 3 { continue }
            inFlight.insert(path)
            queue.async { [weak self] in
                let result = Self.read(path)
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.inFlight.remove(path)
                    self.fetched[path] = Date()
                    if self.info[path] != result { self.info[path] = result }
                }
            }
        }
    }

    private static func read(_ path: String) -> Info? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        // --no-optional-locks keeps background reads from contending with the
        // user's own git commands on index.lock.
        process.arguments = ["--no-optional-locks", "-C", path, "status", "--porcelain=v1", "-b"]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        let timeout = DispatchWorkItem { process.terminate() }
        DispatchQueue.global().asyncAfter(deadline: .now() + 5, execute: timeout)
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        timeout.cancel()
        guard process.terminationStatus == 0 else { return nil }

        guard let contents = String(data: data, encoding: .utf8) else { return nil }
        let lines = contents.split(separator: "\n")
        guard let header = lines.first, header.hasPrefix("## ") else { return nil }
        var branch = header.dropFirst(3).replacingOccurrences(of: "No commits yet on ", with: "")
        if let range = branch.range(of: "...") { branch = String(branch[..<range.lowerBound]) }
        if let space = branch.firstIndex(of: " ") { branch = String(branch[..<space]) }
        return Info(branch: branch, dirty: lines.count > 1)
    }
}

struct TabSidebarView: View {
    @ObservedObject var model: TabSidebarModel
    @ObservedObject private var git = GitStatusStore.shared
    let backgroundColor: Color

    @AppStorage(TabSidebarDefaults.widthKey) private var width: Double = 240
    @State private var widthAtDragStart: Double?

    private var isLight: Bool { OSColor(backgroundColor).isLightColor }
    private var foreground: Color { isLight ? .black : .white }

    private var fill: Color {
        let color = OSColor(backgroundColor)
        return Color(color.darken(by: isLight ? 0.06 : 0.2))
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 2) {
                ForEach(model.tabs) { tab in
                    TabRow(tab: tab,
                           git: git.info[tab.cwd],
                           model: model,
                           foreground: foreground)
                }
            }
            .padding(.horizontal, 6)
        }
        .padding(.top, TabSidebarHeaderView.height)
        .frame(width: width)
        .frame(maxHeight: .infinity)
        .background(fill)
        .overlay(alignment: .trailing) { resizeHandle }
    }

    private var resizeHandle: some View {
        Color.clear
            .frame(width: 6)
            .contentShape(Rectangle())
            .onHover { inside in
                if inside { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
            }
            .gesture(
                DragGesture(minimumDistance: 1, coordinateSpace: .global)
                    .onChanged { value in
                        let start = widthAtDragStart ?? width
                        widthAtDragStart = start
                        width = min(max(start + value.translation.width, 160), 420)
                    }
                    .onEnded { _ in widthAtDragStart = nil }
            )
    }
}

private struct TabRow: View {
    let tab: TabSidebarModel.Tab
    let git: GitStatusStore.Info?
    let model: TabSidebarModel
    let foreground: Color

    @State private var hovering = false
    @State private var dropTargeted = false

    private var primary: Color { tab.selected ? .white : foreground.opacity(0.85) }
    private var secondary: Color { tab.selected ? .white.opacity(0.85) : foreground.opacity(0.5) }

    private var displayPath: String {
        let home = NSHomeDirectory()
        return tab.cwd.hasPrefix(home) ? "~" + tab.cwd.dropFirst(home.count) : tab.cwd
    }

    private var rowFill: Color {
        if tab.selected { return .accentColor }
        return hovering ? foreground.opacity(0.06) : .clear
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(tab.title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(primary)
                .lineLimit(1)
                .padding(.trailing, 14)

            if tab.running {
                HStack(spacing: 4) {
                    Image(systemName: "bolt.fill")
                    Text("Running")
                }
                .font(.system(size: 11))
                .foregroundColor(tab.selected ? .white : .accentColor)
            }

            if let git {
                Text(git.branch + (git.dirty ? "*" : ""))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(secondary)
                    .lineLimit(1)
            }

            if !displayPath.isEmpty {
                Text(displayPath)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(secondary)
                    .lineLimit(1)
                    .truncationMode(.head)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(rowFill, in: RoundedRectangle(cornerRadius: 8))
        .overlay(alignment: .top) {
            if dropTargeted {
                Rectangle().fill(Color.accentColor).frame(height: 2)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { model.select(tab) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { model.select(tab) }
        .accessibilityAction(named: "Close") { model.close(tab) }
        .overlay(alignment: .topTrailing) {
            if hovering {
                Button { model.close(tab) } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundColor(primary)
                .padding(4)
                .help("Close Tab")
            }
        }
        .onHover { hovering = $0 }
        .onDrag { NSItemProvider(object: String(tab.index) as NSString) }
        .onDrop(of: [.plainText], isTargeted: $dropTargeted) { providers in
            guard let provider = providers.first else { return false }
            _ = provider.loadObject(ofClass: NSString.self) { value, _ in
                guard let source = (value as? String).flatMap(Int.init) else { return }
                DispatchQueue.main.async { model.move(from: source, to: tab.index) }
            }
            return true
        }
        .contextMenu {
            Button("Rename…") { model.rename(tab) }
            Button("Move Up") { model.move(from: tab.index, to: tab.index - 1) }
                .disabled(tab.index == 0)
            Button("Move Down") { model.move(from: tab.index, to: tab.index + 1) }
                .disabled(tab.index >= model.tabs.count - 1)
            Divider()
            Button("Close") { model.close(tab) }
        }
    }
}

extension AppDelegate {
    /// The main menu comes from the official nib, so this item is added in code.
    func addSidebarMenuItem(to menu: NSMenu?) {
        let item = NSMenuItem(title: "Toggle Sidebar", action: #selector(toggleTabSidebar(_:)), keyEquivalent: "s")
        item.keyEquivalentModifierMask = [.control, .command]
        item.target = self
        menu?.insertItem(item, at: 0)
    }

    @objc func toggleTabSidebar(_ sender: Any?) {
        let defaults = UserDefaults.standard
        let visible = defaults.object(forKey: TabSidebarDefaults.visibleKey) as? Bool ?? true
        defaults.set(!visible, forKey: TabSidebarDefaults.visibleKey)
    }
}
