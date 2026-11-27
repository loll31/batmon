import Foundation
@preconcurrency import IOBluetooth
import IOKit.hid
import os

private let log = Logger(subsystem: "ee.chong.wong.batmon", category: "watch")

/// Calls `onChange` when a wireless device connects or disconnects, so it appears in (or leaves) the
/// menu bar without waiting for the next poll. Two sources, both delivered on the main run loop:
///   * IOBluetooth connect/disconnect notifications: Bluetooth devices, including audio (AirPods,
///     headphones, speakers) that never show up as HID.
///   * IOHIDManager matching/removal callbacks: HID devices over Bluetooth LE and USB receivers
///     (2.4 GHz dongles), which the vendor drivers read.
/// Both sources replay every already-connected device when registered; that startup burst is ignored.
@MainActor
final class DeviceWatcher: NSObject {
    private let onChange: () -> Void
    private var connectNote: IOBluetoothUserNotification?
    private var disconnectNotes: [String: IOBluetoothUserNotification] = [:]  // by device address
    private var hidManager: IOHIDManager?
    private var armed = false   // false during the startup replay

    init(onChange: @escaping () -> Void) {
        self.onChange = onChange
        super.init()
    }

    func start() {
        connectNote = IOBluetoothDevice.register(forConnectNotifications: self,
                                                 selector: #selector(btConnected(_:device:)))
        startHID()
        // Ignore the initial replay of devices that were already connected at launch.
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in self?.armed = true }
    }

    // MARK: Bluetooth

    // IOBluetooth may deliver these on a background thread (seen in practice), so hop to the main
    // actor before touching any state.
    @objc nonisolated private func btConnected(_ note: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        DispatchQueue.main.async { MainActor.assumeIsolated { self.handleConnect(device) } }
    }

    @objc nonisolated private func btDisconnected(_ note: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        DispatchQueue.main.async { MainActor.assumeIsolated { self.handleDisconnect(note, device) } }
    }

    private func handleConnect(_ device: IOBluetoothDevice) {
        let addr = device.addressString ?? ""
        if disconnectNotes[addr] == nil {
            disconnectNotes[addr] = device.register(forDisconnectNotification: self,
                                                    selector: #selector(btDisconnected(_:device:)))
        }
        changed("bt connect \(device.name ?? addr)")
    }

    private func handleDisconnect(_ note: IOBluetoothUserNotification, _ device: IOBluetoothDevice) {
        note.unregister()
        disconnectNotes[device.addressString ?? ""] = nil
        changed("bt disconnect \(device.name ?? "?")")
    }

    // MARK: HID

    private func startHID() {
        let mgr = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        IOHIDManagerSetDeviceMatching(mgr, nil)  // every HID device
        let ctx = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(mgr, { ctx, _, _, _ in
            guard let ctx else { return }
            let me = Unmanaged<DeviceWatcher>.fromOpaque(ctx).takeUnretainedValue()
            MainActor.assumeIsolated { me.changed("hid added") }
        }, ctx)
        IOHIDManagerRegisterDeviceRemovalCallback(mgr, { ctx, _, _, _ in
            guard let ctx else { return }
            let me = Unmanaged<DeviceWatcher>.fromOpaque(ctx).takeUnretainedValue()
            MainActor.assumeIsolated { me.changed("hid removed") }
        }, ctx)
        IOHIDManagerScheduleWithRunLoop(mgr, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        IOHIDManagerOpen(mgr, IOOptionBits(kIOHIDOptionsTypeNone))
        hidManager = mgr
    }

    private func changed(_ why: String) {
        guard armed else { return }
        log.info("device change: \(why, privacy: .public)")
        onChange()
    }
}
