import AppKit
import SwiftUI

@main
@MainActor
struct RenderScreenshots {
    static func main() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)

        let directory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let manager = PixelBudsManager()
        try render(MenuBarView(manager: manager, initialTab: .sound) {}, appearance: .darkAqua, to: directory.appendingPathComponent("menu-dark.png"))
        try render(MenuBarView(manager: manager) {}, appearance: .aqua, to: directory.appendingPathComponent("menu-light.png"))
        try render(MenuBarView(manager: manager, initialTab: .settings) {}, appearance: .darkAqua, to: directory.appendingPathComponent("diagnostics-dark.png"))
    }

    static func render<Content: View>(
        _ content: Content,
        appearance: NSAppearance.Name,
        to url: URL
    ) throws {
        let root = content
            .background(Color(nsColor: .windowBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .padding(6)
            .fixedSize()
        let host = NSHostingView(rootView: root)
        let window = NSWindow(
            contentRect: .zero,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        NSApp.appearance = NSAppearance(named: appearance)
        window.appearance = NSApp.appearance
        window.backgroundColor = .clear
        window.isOpaque = false
        window.contentView = host
        let size = host.fittingSize
        window.setContentSize(size)
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))

        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(ceil(size.width * 2)),
            pixelsHigh: Int(ceil(size.height * 2)),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            throw CocoaError(.fileWriteUnknown)
        }

        bitmap.size = size
        host.cacheDisplay(in: host.bounds, to: bitmap)
        guard let png = bitmap.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }

        try png.write(to: url)
        window.orderOut(nil)
    }
}
