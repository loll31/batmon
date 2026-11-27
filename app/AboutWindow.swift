import AppKit
import SwiftUI

/// The About window: app icon, version, and the project's history and licensing (from NOTICE.md).
@MainActor
final class AboutWindow {
    static let shared = AboutWindow()
    private var window: NSWindow?

    func show() {
        if window == nil {
            let w = NSWindow(contentRect: .zero, styleMask: [.titled, .closable],
                             backing: .buffered, defer: false)
            w.title = "About Batmon"
            w.contentView = NSHostingView(rootView: AboutView())
            w.isReleasedWhenClosed = false
            w.center()
            window = w
        }
        // A menu-bar-only app (LSUIElement) is never active on its own: bring the window forward.
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

private struct AboutView: View {
    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return short == build ? "Version \(short)" : "Version \(short) (\(build))"
    }

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 6) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 112, height: 112)
                Text("Batmon").font(.system(size: 22, weight: .semibold))
                Text(version).font(.callout).foregroundStyle(.secondary)
                Text("Battery levels of your wireless devices, in the menu bar.")
                    .font(.callout)
                    .multilineTextAlignment(.center)
            }

            Divider()

            VStack(alignment: .leading, spacing: 14) {
                section("History") {
                    Text("Batmon is a macOS port of **BatteryHub / Wireless-Device-Battery-Monitor** by krisgfx9, a Windows and Linux app.")
                    Link("github.com/krisgfx9/Wireless-Device-Battery-Monitor",
                         destination: URL(string: "https://github.com/krisgfx9/Wireless-Device-Battery-Monitor")!)
                        .font(.callout)
                }
                section("What Batmon adds") {
                    bullet("An IOKit HID backend, so the upstream vendor drivers run unchanged on macOS")
                    bullet("Bluetooth and Apple battery sources: CoreBluetooth, system_profiler, IORegistry")
                    bullet("A Switch Pro Controller driver, also used by 8BitDo pads in S mode")
                    bullet("The menu-bar app: one item per device, live connect and disconnect, model icons")
                }
                section("What comes from upstream") {
                    Text("The vendor battery-protocol drivers and the shared core, compiled unchanged apart from small macOS branches.")
                }
                section("License") {
                    Text("Batmon reuses upstream code, so it is a derivative work distributed under the GNU General Public License v3.")
                }
            }
            .font(.callout)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(24)
        .frame(width: 440)
    }

    private func section<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline)
            content()
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("•").foregroundStyle(.secondary)
            Text(text)
        }
    }
}
