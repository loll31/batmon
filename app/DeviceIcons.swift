import AppKit

// Model-specific menu-bar icons. An icon id is either an SF Symbol name, a "|"-separated list of
// SF Symbol names tried in order (newer names first, older fallbacks after, since availability
// depends on the macOS version), or "custom:<name>" for a glyph drawn here because SF Symbols has
// none (Magic Keyboard variants, Magic Trackpad).

/// The icon id for a known Apple or Beats model, or nil to fall back to the generic kind icon.
/// Uses the Bluetooth product id first, then the device name (users often rename devices, so the
/// name alone is not reliable), then the device kind for any other Apple device.
func appleIconID(vid: UInt16, pid: UInt16, name: String, kind: Int) -> String? {
    let apple = vid == 0x004C || vid == 0x05AC
    let n = name.lowercased()

    if apple, let id = appleModels[pid] {
        return id == keyboardMarker ? keyboardIcon(name: n, pid: pid) : id
    }

    // Name hints (default names, any vendor id): "AirPods Pro de Laurent", "Magic Mouse", ...
    if n.contains("airpods max") { return "airpods.max|airpodsmax" }
    if n.contains("airpods pro") { return "airpods.pro|airpodspro" }
    if n.contains("airpods") { return "airpods" }
    if n.contains("powerbeats") { return "beats.powerbeatspro" }
    if n.contains("studio buds") { return "beats.studiobuds" }
    if n.contains("beats fit") { return "beats.fitpro" }
    if n.contains("magic mouse") { return "magicmouse.fill" }
    if n.contains("trackpad") { return "custom:trackpad" }
    if n.contains("magic keyboard") { return keyboardIcon(name: n, pid: pid) }

    // Any other Apple device: pick by kind.
    guard apple else { return nil }
    switch kind {
    case 1: return "magicmouse.fill"
    case 2: return "airpods"
    case 3: return keyboardIcon(name: n, pid: pid)
    default: return nil
    }
}

private let keyboardMarker = "keyboard"

// Bluetooth product ids (vendor 0x004C; the same ids over USB under 0x05AC).
private let appleModels: [UInt16: String] = [
    // AirPods
    0x2002: "airpods", 0x200F: "airpods",
    0x2013: "airpods.gen3",
    0x2019: "airpods.gen4|airpods.gen3", 0x201B: "airpods.gen4|airpods.gen3",
    0x200E: "airpods.pro|airpodspro", 0x2014: "airpods.pro|airpodspro",
    0x2024: "airpods.pro|airpodspro", 0x2027: "airpods.pro|airpodspro",
    0x200A: "airpods.max|airpodsmax", 0x201F: "airpods.max|airpodsmax",
    // Beats
    0x200B: "beats.powerbeatspro", 0x200D: "beats.powerbeatspro",
    0x2011: "beats.studiobuds", 0x2016: "beats.studiobuds",
    0x2012: "beats.fitpro",
    0x2009: "beats.headphones", 0x2017: "beats.headphones",
    // Magic Mouse / Trackpad
    0x030D: "magicmouse.fill", 0x0269: "magicmouse.fill",
    0x030E: "custom:trackpad", 0x0265: "custom:trackpad",
    // Magic Keyboard (variant resolved by keyboardIcon)
    0x0267: keyboardMarker, 0x026C: keyboardMarker, 0x029A: keyboardMarker, 0x029C: keyboardMarker,
]

/// Compact or full-size (numeric keypad), with or without Touch ID.
private func keyboardIcon(name: String, pid: UInt16) -> String {
    let numpad = [0x026C, 0x029C].contains(pid) || name.contains("numeric") ||
        name.contains("numérique") || name.contains("keypad")
    let touchID = [0x029A, 0x029C].contains(pid) || name.contains("touch id") ||
        name.contains("touch\u{00A0}id")
    return "custom:keyboard" + (numpad ? ".numpad" : "") + (touchID ? ".touchid" : "")
}

/// Resolves an icon id to a template image, or nil when nothing in it is available.
func deviceIcon(_ id: String, description: String) -> NSImage? {
    if id.hasPrefix("custom:") { return customIcon(String(id.dropFirst(7)), description: description) }
    for name in id.split(separator: "|") {
        if let img = NSImage(systemSymbolName: String(name), accessibilityDescription: description) {
            img.isTemplate = true
            return img
        }
    }
    return nil
}

// MARK: drawn glyphs (template images, sized like a menu-bar SF Symbol)

private func customIcon(_ name: String, description: String) -> NSImage? {
    let img: NSImage
    switch name {
    case "trackpad":
        img = NSImage(size: NSSize(width: 18, height: 16), flipped: false) { _ in
            NSColor.black.set()
            let pad = NSBezierPath(roundedRect: NSRect(x: 1.5, y: 2.5, width: 15, height: 11),
                                   xRadius: 2.5, yRadius: 2.5)
            pad.lineWidth = 1.5
            pad.stroke()
            return true
        }
    default:
        guard name.hasPrefix("keyboard") else { return nil }
        let numpad = name.contains(".numpad")
        let touchID = name.contains(".touchid")
        img = NSImage(size: NSSize(width: numpad ? 26 : 20, height: 16), flipped: false) { _ in
            drawKeyboard(numpad: numpad, touchID: touchID)
            return true
        }
    }
    img.isTemplate = true
    img.accessibilityDescription = description
    return img
}

/// A flat keyboard: rounded body, three rows of keys and a space bar; optionally a numeric keypad
/// block on the right, and a round Touch ID key in the top-right corner.
private func drawKeyboard(numpad: Bool, touchID: Bool) {
    NSColor.black.set()  // template image: only the alpha matters
    let width: CGFloat = numpad ? 25 : 19
    let body = NSRect(x: 0.5, y: 3, width: width, height: 10.5)
    let outline = NSBezierPath(roundedRect: body, xRadius: 2, yRadius: 2)
    outline.lineWidth = 1.2
    outline.stroke()

    let key: CGFloat = 1.6, gap: CGFloat = 0.75, step = key + gap
    let left = body.minX + 2.1
    let mainWidth: CGFloat = 15
    let rowsY: [CGFloat] = [body.maxY - 2.1 - key, body.maxY - 2.1 - key - step, body.maxY - 2.1 - key - 2 * step]
    for (r, y) in rowsY.enumerated() {
        var x = left + (r == 1 ? 0.4 : r == 2 ? 0.8 : 0)
        let end = left + mainWidth - (r == 0 && touchID && !numpad ? step : 0)
        while x + key <= end + 0.01 {
            NSBezierPath(rect: NSRect(x: x, y: y, width: key, height: key)).fill()
            x += step
        }
    }
    // Space bar row.
    let spaceY = rowsY[2] - step
    NSBezierPath(rect: NSRect(x: left + 3, y: spaceY, width: mainWidth - 6, height: key)).fill()

    if numpad {
        let padLeft = left + mainWidth + 1.4
        for r in 0..<4 {
            for c in 0..<2 {
                if r == 0 && c == 1 && touchID { continue }
                NSBezierPath(rect: NSRect(x: padLeft + CGFloat(c) * step, y: rowsY[0] - CGFloat(r) * step,
                                          width: key, height: key)).fill()
            }
        }
    }
    if touchID {
        let x = numpad ? left + mainWidth + 1.4 + step : left + mainWidth - key
        let d: CGFloat = 2.2
        NSBezierPath(ovalIn: NSRect(x: x - 0.3, y: rowsY[0] - 0.3, width: d, height: d)).stroke()
    }
}
