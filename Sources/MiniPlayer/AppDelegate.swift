import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let model = PlayerModel()
    private var panel: FloatingPanel!
    private var keyMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        panel = FloatingPanel(size: NSSize(width: PillView.width, height: PillView.height(minimized: true)))
        let view = PillView(
            model: model,
            onHeightChange: { [weak self] height in self?.panel.setHeight(height) },
            // Sliders and menus follow the window, so it must be light for the light theme.
            onThemeChange: { [weak self] theme in
                self?.panel.appearance = NSAppearance(named: theme.isLight ? .aqua : .darkAqua)
            })
        let host = FirstClickHostingView(rootView: view)
        host.sizingOptions = []
        panel.contentView = host
        panel.appearance = NSAppearance(named: Theme.saved.isLight ? .aqua : .darkAqua)

        let defaults = UserDefaults.standard
        if let saved = defaults.string(forKey: "topLeft") {
            panel.setFrameTopLeftPoint(NSPointFromString(saved))
        } else {
            panel.center()
        }
        if !NSScreen.screens.contains(where: { $0.visibleFrame.intersects(panel.frame) }) {
            panel.center()
        }
        panel.restingTop = panel.frame.maxY
        panel.delegate = self
        panel.setHeight(PillView.height(minimized: defaults.bool(forKey: PillView.minimizedKey)))
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let modifiers = event.modifierFlags.intersection([.command, .option, .control])
            guard event.keyCode == 49, modifiers.isEmpty, event.window is FloatingPanel else { return event }
            if !event.isARepeat { MainActor.assumeIsolated { self?.model.togglePlay() } }
            return nil
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        model.open(urls)
        panel?.makeKeyAndOrderFront(nil)
    }

    func windowDidMove(_ notification: Notification) {
        guard !panel.isResizing else { return }
        panel.restingTop = panel.frame.maxY
        let topLeft = NSPoint(x: panel.frame.minX, y: panel.frame.maxY)
        UserDefaults.standard.set(NSStringFromPoint(topLeft), forKey: "topLeft")
    }

    // The player is a panel, which AppKit doesn't count as a window. With `true`,
    // closing the Open dialog quits the app.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    @objc private func openFiles() { model.chooseFiles() }

    @objc private func selectTheme(_ sender: NSMenuItem) {
        // The player watches this setting and redraws.
        UserDefaults.standard.set(sender.representedObject, forKey: Theme.key)
    }

    private func buildMenu() {
        let main = NSMenu()
        let item = NSMenuItem()
        main.addItem(item)
        let menu = NSMenu()
        let open = NSMenuItem(title: "Open…", action: #selector(openFiles), keyEquivalent: "o")
        open.target = self
        menu.addItem(open)
        let themes = NSMenu()
        for theme in Theme.allCases {
            let choice = NSMenuItem(title: theme.name, action: #selector(selectTheme(_:)), keyEquivalent: "")
            choice.target = self
            choice.representedObject = theme.rawValue
            themes.addItem(choice)
        }
        let themeItem = NSMenuItem(title: "Theme", action: nil, keyEquivalent: "")
        themeItem.submenu = themes
        menu.addItem(themeItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Mini Player",
                                action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        item.submenu = menu
        NSApp.mainMenu = main
    }
}

extension AppDelegate: NSMenuItemValidation {
    // Puts the check mark on the theme in use.
    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if let raw = menuItem.representedObject as? String {
            menuItem.state = raw == Theme.saved.rawValue ? .on : .off
        }
        return true
    }
}
