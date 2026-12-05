import Cocoa
import Combine
import SwiftUI

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    private let manager = PixelBudsManager.shared
    private let popover = NSPopover()
    private var connectionLogWindow: NSWindow?
    private var statusItem: NSStatusItem?
    private var statusBinding: AnyCancellable?

    public func applicationDidFinishLaunching(_ notification: Notification) {
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: MenuBarView(manager: manager, resize: { [weak self] height in
            self?.resizePopover(to: height)
        }) { [weak self] in
            self?.showConnectionLog()
        })
        setupStatusItem()
        manager.startAutomaticConnection()
    }

    public func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if let button = statusItem?.button, !popover.isShown {
            showPopover(from: button)
        }
        return true
    }

    public func applicationWillTerminate(_ notification: Notification) {
        manager.stopAutomaticConnection()
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem = item

        guard let button = item.button else { return }
        button.imagePosition = .imageLeft
        button.target = self
        button.action = #selector(statusItemClicked(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.toolTip = "Open Pixel Buds Manager"

        let connectedIcon = Self.makeStatusIcon(isConnected: true)
        let disconnectedIcon = Self.makeStatusIcon(isConnected: false)
        statusBinding = Publishers.CombineLatest4(
            manager.$isConnected,
            manager.$battery,
            manager.$placement,
            manager.$showBatteryInMenuBar
        ).sink { [weak button] isConnected, battery, placement, showBattery in
            button?.image = isConnected ? connectedIcon : disconnectedIcon
            if isConnected, showBattery, let level = battery.averageEarbudLevel(placement: placement) {
                button?.title = " \(level)%"
            } else {
                button?.title = ""
            }
        }
    }

    private static func makeStatusIcon(isConnected: Bool) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            NSGraphicsContext.saveGraphicsState()

            if !isConnected {
                // Leave a transparent gap around the slash where it crosses the buds.
                let clip = NSBezierPath(rect: rect)
                clip.windingRule = .evenOdd
                clip.move(to: NSPoint(x: 0, y: 16))
                clip.line(to: NSPoint(x: 0, y: 12))
                clip.line(to: NSPoint(x: 16, y: 0))
                clip.line(to: NSPoint(x: 18, y: 2.5))
                clip.close()
                clip.addClip()
            }

            NSColor.black.setFill()
            NSColor.black.setStroke()
            for centerX in [4.5, 13.5] {
                let head = NSBezierPath(ovalIn: NSRect(x: centerX - 3, y: 9, width: 6, height: 6))
                head.appendOval(in: NSRect(x: centerX - 1.4, y: 10.6, width: 2.8, height: 2.8))
                head.windingRule = .evenOdd
                head.fill()

                let stem = NSBezierPath()
                stem.move(to: NSPoint(x: centerX, y: 9.5))
                stem.line(to: NSPoint(x: (centerX + 9) / 2, y: 3.8))
                stem.lineWidth = 2.6
                stem.lineCapStyle = .round
                stem.stroke()
            }

            NSGraphicsContext.restoreGraphicsState()

            if !isConnected {
                NSColor.black.setStroke()
                let slash = NSBezierPath()
                slash.move(to: NSPoint(x: 2, y: 12.4))
                slash.line(to: NSPoint(x: 16, y: 2))
                slash.lineWidth = 1.5
                slash.lineCapStyle = .round
                slash.stroke()
            }

            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = isConnected ? "Pixel Buds connected" : "Pixel Buds disconnected"
        return image
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            popover.close()
            showQuickMenu()
            return
        }

        if popover.isShown {
            popover.performClose(sender)
        } else {
            showPopover(from: sender)
        }
    }

    private func showPopover(from button: NSStatusBarButton) {
        if let view = popover.contentViewController?.view {
            view.layoutSubtreeIfNeeded()
            let height = view.fittingSize.height
            if height.isFinite, height > 0 {
                popover.contentSize = NSSize(width: MenuBarView.width, height: height)
            }
        }
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    private func resizePopover(to height: CGFloat) {
        guard height.isFinite, height > 0, abs(popover.contentSize.height - height) > 0.5 else { return }
        let window = popover.isShown ? popover.contentViewController?.view.window : nil
        let topLeft = window.map { NSPoint(x: $0.frame.minX, y: $0.frame.maxY) }
        popover.contentSize = NSSize(width: MenuBarView.width, height: height)
        if let window, let topLeft {
            window.setFrameTopLeftPoint(topLeft)
        }
    }

    private func showConnectionLog() {
        let window: NSWindow
        if let connectionLogWindow {
            window = connectionLogWindow
        } else {
            window = NSWindow(contentViewController: NSHostingController(rootView: ConnectionLogView(manager: manager)))
            window.styleMask = [.titled, .closable, .resizable]
            window.title = "Pixel Buds Manager — Connection Log"
            window.isReleasedWhenClosed = false
            window.setContentSize(NSSize(width: 560, height: 320))
            window.center()
            connectionLogWindow = window
        }

        popover.close()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func showQuickMenu() {
        let menu = NSMenu()
        let status = NSMenuItem(title: manager.connectionStatusText, action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(status)
        menu.addItem(.separator())

        if let currentMode = manager.ancMode, !manager.isSavingSetting {
            let modes = NSMenu()
            for mode in AncState.allCases {
                let item = NSMenuItem(title: mode.title, action: #selector(setNoiseMode(_:)), keyEquivalent: "")
                item.target = self
                item.tag = Int(mode.rawValue)
                item.state = mode == currentMode ? .on : .off
                modes.addItem(item)
            }
            let noiseControl = NSMenuItem(title: "Noise Control", action: nil, keyEquivalent: "")
            noiseControl.submenu = modes
            menu.addItem(noiseControl)
        }

        if !manager.isConnecting {
            let title = manager.isConnected ? "Disconnect" : "Connect"
            let item = menu.addItem(withTitle: title, action: #selector(toggleConnection), keyEquivalent: "")
            item.target = self
        }

        menu.addItem(.separator())
        let quit = menu.addItem(withTitle: "Quit Pixel Buds Manager", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp

        statusItem?.menu = menu
        statusItem?.button?.performClick(nil)
        statusItem?.menu = nil
    }

    @objc private func setNoiseMode(_ sender: NSMenuItem) {
        if let mode = AncState(rawValue: Int32(sender.tag)) { manager.setAnc(mode) }
    }

    @objc private func toggleConnection() {
        if manager.isConnected {
            manager.disconnect()
        } else {
            manager.connect()
        }
    }
}
