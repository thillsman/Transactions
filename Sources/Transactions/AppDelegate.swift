// Created by Tyler Hillsman on 12/02/26.
import AppKit
import SwiftUI

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate, NSWindowDelegate, NSToolbarDelegate, NSSearchFieldDelegate {
    private var statusItem: NSStatusItem?
    private let popover = NSPopover()
    private var window: NSWindow?
    private var settingsWindow: NSWindow?
    private var loginWindow: NSWindow?
    private var hosting: NSHostingController<TransactionsView>?
    private var searchItem: NSSearchToolbarItem?
    private var wakeObserver: NSObjectProtocol?
    private let model = AppModel(demo: CommandLine.arguments.contains("--demo"))
    private let refreshID = NSToolbarItem.Identifier("Refresh")
    private let searchID = NSToolbarItem.Identifier("Search")

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        model.prepareForExtendedInteraction = { [weak self] in if self?.popover.isShown == true { self?.openWindow() } }
        model.openSettings = { [weak self] in self?.showSettings() }
        model.openDashboardSignIn = { [weak self] in self?.showDashboardLogin() }
        model.filtersDidChange = { [weak self] in self?.updateWindowControls() }
        model.menuBarVisibilityDidChange = { [weak self] in self?.updateStatusVisibility() }
        hosting = NSHostingController(rootView: TransactionsView(model: model, openWindow: { [weak self] in self?.openWindow() }, beginWindowDrag: { [weak self] event in self?.beginWindowDrag(with: event) }))
        hosting?.title = "Recent Transactions"
        popover.contentViewController = hosting
        popover.contentSize = NSSize(width: 560, height: 650)
        popover.behavior = .transient
        popover.animates = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        popover.delegate = self
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.autosaveName = "Transactions"
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "arrow.left.arrow.right", accessibilityDescription: "Transactions")
            button.image?.isTemplate = true
            button.target = self; button.action = #selector(togglePopover)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp]); button.toolTip = "Transactions"
        }
        statusItem = item
        item.isVisible = model.showMenuBarIcon
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.model.wake() }
        }
        createMenu()
        model.start()
        if CommandLine.arguments.contains("--window") || model.isDemo || !model.showMenuBarIcon { openWindow() }
        else if !model.hasSession { showPopover() }
        if model.isDemo, let index = CommandLine.arguments.firstIndex(of: "--snapshot"), CommandLine.arguments.indices.contains(index + 1) {
            let path = CommandLine.arguments[index + 1]
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(2))
                self?.exportDemoSnapshot(to: path)
            }
        }
    }
    private func createMenu() {
        let menu = NSMenu()
        func addMenu(_ title: String, content: (NSMenu) -> Void) -> NSMenu {
            let submenu = NSMenu(title: title)
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: ""); item.submenu = submenu
            menu.addItem(item); content(submenu); return submenu
        }
        _ = addMenu("Transactions") { app in
            app.addItem(withTitle: "About Transactions", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
            app.addItem(.separator())
            app.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",").target = self
            app.addItem(.separator())
            let services = NSMenu(); let item = NSMenuItem(title: "Services", action: nil, keyEquivalent: ""); item.submenu = services; app.addItem(item); NSApp.servicesMenu = services
            app.addItem(.separator())
            app.addItem(withTitle: "Hide Transactions", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
            let hideOthers = app.addItem(withTitle: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h"); hideOthers.keyEquivalentModifierMask = [.command, .option]
            app.addItem(withTitle: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
            app.addItem(.separator())
            app.addItem(withTitle: "Quit Transactions", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        }
        _ = addMenu("File") { file in
            file.addItem(withTitle: "Show Transactions", action: #selector(openWindow), keyEquivalent: "0").target = self
            let menuBar = file.addItem(withTitle: "Show in Menu Bar", action: #selector(showInMenuBar), keyEquivalent: "0")
            menuBar.target = self; menuBar.keyEquivalentModifierMask = [.command, .shift]
            file.addItem(withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        }
        _ = addMenu("Edit") { edit in
            edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
            let redo = edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z"); redo.keyEquivalentModifierMask = [.command, .shift]
            edit.addItem(.separator())
            edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
            edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
            edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
            edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
            edit.addItem(.separator())
            edit.addItem(withTitle: "Find…", action: #selector(focusSearch), keyEquivalent: "f").target = self
        }
        _ = addMenu("View") { view in
            view.addItem(withTitle: "Refresh", action: #selector(refresh), keyEquivalent: "r").target = self
            view.addItem(withTitle: "Reset Filters", action: #selector(resetFilters), keyEquivalent: "").target = self
            view.addItem(.separator())
            let fullScreen = view.addItem(withTitle: "Enter Full Screen", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f"); fullScreen.keyEquivalentModifierMask = [.control, .command]
        }
        let windowMenu = addMenu("Window") { windows in
            windows.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
            windows.addItem(withTitle: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
            windows.addItem(.separator())
            windows.addItem(withTitle: "Bring All to Front", action: #selector(NSApplication.arrangeInFront(_:)), keyEquivalent: "")
        }
        _ = addMenu("Help") { help in
            help.addItem(withTitle: "Transactions Help", action: #selector(openHelp), keyEquivalent: "").target = self
            help.addItem(withTitle: "Check for Updates…", action: #selector(openReleases), keyEquivalent: "").target = self
        }
        NSApp.mainMenu = menu; NSApp.windowsMenu = windowMenu
    }
    @objc private func showSettings() {
        if settingsWindow == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 480, height: 600), styleMask: [.titled, .closable], backing: .buffered, defer: false)
            window.title = "Transactions Settings"; window.contentViewController = NSHostingController(rootView: SettingsView(model: model))
            window.isReleasedWhenClosed = false; window.delegate = self; window.center(); settingsWindow = window
        }
        popover.close(); NSApp.setActivationPolicy(.regular); settingsWindow?.makeKeyAndOrderFront(nil); NSApp.activate()
    }
    @objc private func showDashboardLogin() {
        if loginWindow == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 700), styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
            window.title = "Sign In to RevenueCat"
            window.contentMinSize = NSSize(width: 720, height: 600)
            window.contentViewController = NSHostingController(rootView: DashboardLoginView { [weak self] in
                guard let self else { return }
                self.model.connectedDashboard()
                self.loginWindow?.close()
                self.loginWindow = nil
                self.openWindow()
            })
            window.isReleasedWhenClosed = false; window.delegate = self; window.center(); loginWindow = window
        }
        popover.close(); NSApp.setActivationPolicy(.regular); loginWindow?.makeKeyAndOrderFront(nil); NSApp.activate()
    }
    @objc private func togglePopover() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            let menu = NSMenu()
            menu.addItem(withTitle: "Show Transactions", action: #selector(openWindow), keyEquivalent: "").target = self
            menu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: "").target = self
            menu.addItem(.separator())
            menu.addItem(withTitle: "Quit Transactions", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
            statusItem?.menu = menu; statusItem?.button?.performClick(nil); statusItem?.menu = nil
            return
        }
        if window?.isVisible == true { openWindow(); return }
        if popover.isShown { popover.performClose(nil) } else { showPopover() }
    }
    private func showPopover() {
        guard let button = statusItem?.button else { openWindow(); return }
        model.inWindow = false
        popover.contentViewController = hosting
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }
    @objc private func showInMenuBar() {
        if !model.showMenuBarIcon { model.showMenuBarIcon = true }
        window?.close()
        showPopover()
    }
    private func beginWindowDrag(with event: NSEvent) {
        guard popover.isShown, let frame = hosting?.view.window?.frame else { return }
        let mouse = NSEvent.mouseLocation
        openWindow()
        guard let window else { return }
        window.setFrame(frame, display: true)
        guard let drag = NSEvent.mouseEvent(with: .leftMouseDown, location: window.convertPoint(fromScreen: mouse), modifierFlags: event.modifierFlags, timestamp: event.timestamp, windowNumber: window.windowNumber, context: nil, eventNumber: event.eventNumber, clickCount: event.clickCount, pressure: event.pressure) else { return }
        window.performDrag(with: drag)
    }
    @objc func openWindow() {
        if window?.isVisible == true { window?.makeKeyAndOrderFront(nil); NSApp.activate(); return }
        popover.close()
        let window = prepareWindow()
        popover.contentViewController = nil
        window.contentViewController = hosting
        model.inWindow = true
        updateWindowControls()
        NSApp.setActivationPolicy(.regular); window.makeKeyAndOrderFront(nil); NSApp.activate()
    }
    private func prepareWindow() -> NSWindow {
        if let window { return window }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 740, height: 720), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        configureWindow(window)
        if !window.setFrameUsingName("TransactionsWindow") { window.center() }
        self.window = window
        return window
    }
    private func configureWindow(_ window: NSWindow) {
        window.title = "All Projects"
        window.contentMinSize = NSSize(width: 500, height: 580)
        window.setFrameAutosaveName("TransactionsWindow")
        window.isReleasedWhenClosed = false; window.delegate = self
        window.collectionBehavior.insert(.fullScreenPrimary)
        let toolbar = NSToolbar(identifier: "TransactionsToolbar")
        toolbar.delegate = self; toolbar.displayMode = .iconOnly
        window.toolbar = toolbar; window.toolbarStyle = .unified
    }
    func popoverShouldDetach(_ popover: NSPopover) -> Bool { true }
    // AppKit transfers the actual content controller to its detached window, preserving scroll and focus.
    func popoverDidDetach(_ popover: NSPopover) {
        guard let detached = hosting?.view.window else { return }
        detached.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        configureWindow(detached)
        window = detached; model.inWindow = true; updateWindowControls()
        NSApp.setActivationPolicy(.regular); detached.makeKeyAndOrderFront(nil)
    }
    func windowWillClose(_ notification: Notification) {
        guard let closing = notification.object as? NSWindow else { return }
        if closing === window {
            window?.contentViewController = nil
            popover.contentViewController = hosting
            model.inWindow = false
            window = nil
        }
        if closing === loginWindow { loginWindow = nil }
        let otherVisible = [window, settingsWindow, loginWindow].compactMap { $0 }.contains { $0 !== closing && $0.isVisible }
        if !otherVisible && model.showMenuBarIcon { NSApp.setActivationPolicy(.accessory) }
    }
    private func updateStatusVisibility() {
        statusItem?.isVisible = model.showMenuBarIcon
        if !model.showMenuBarIcon { openWindow() }
    }
    private func updateWindowControls() {
        if searchItem?.searchField.stringValue != model.filters.search { searchItem?.searchField.stringValue = model.filters.search }
        window?.title = model.projects.first { $0.dashboardID == model.filters.projectID }?.name ?? "All Projects"
    }
    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { [refreshID, .flexibleSpace, searchID] }
    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { [refreshID, .flexibleSpace, searchID] }
    func toolbar(_ toolbar: NSToolbar, itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        if itemIdentifier == searchID {
            let item = NSSearchToolbarItem(itemIdentifier: searchID)
            item.searchField.placeholderString = "Search Transactions"
            item.searchField.stringValue = model.filters.search
            item.searchField.target = self; item.searchField.action = #selector(searchChanged(_:))
            item.searchField.sendsSearchStringImmediately = true
            searchItem = item
            return item
        }
        let item = NSToolbarItem(itemIdentifier: refreshID)
        item.label = "Refresh"; item.toolTip = "Refresh Transactions (⌘R)"
        item.image = NSImage(systemSymbolName: "arrow.clockwise", accessibilityDescription: "Refresh")
        item.target = self; item.action = #selector(refresh)
        return item
    }
    @objc private func searchChanged(_ sender: NSSearchField) { model.filters.search = sender.stringValue }
    @objc private func focusSearch() { openWindow(); searchItem?.beginSearchInteraction(); window?.makeFirstResponder(searchItem?.searchField) }
    @objc private func refresh() { Task { await model.refresh() } }
    @objc private func resetFilters() { model.filters = .init() }
    @objc private func openHelp() { NSWorkspace.shared.open(URL(string: "https://github.com/thillsman/Transactions#readme")!) }
    @objc private func openReleases() { NSWorkspace.shared.open(URL(string: "https://github.com/thillsman/Transactions/releases/latest")!) }
    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        let menu = NSMenu()
        menu.addItem(withTitle: "Show Transactions", action: #selector(openWindow), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Refresh", action: #selector(refresh), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: "").target = self
        return menu
    }
    private func exportDemoSnapshot(to path: String) {
        guard model.isDemo, let view = hosting?.view else { return }
        view.layoutSubtreeIfNeeded()
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        guard let png = bitmap.representation(using: .png, properties: [:]) else { return }
        do { try png.write(to: URL(filePath: path), options: .atomic) }
        catch { FileHandle.standardError.write(Data("Could not export demo screenshot.\n".utf8)) }
    }
    func applicationWillTerminate(_ notification: Notification) { model.stop() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool { openWindow(); return true }
}
