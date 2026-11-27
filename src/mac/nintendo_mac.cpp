// Nintendo Switch Pro Controller and Joy-Con (VID 057E), over Bluetooth or USB. Also covers
// third-party pads that emulate a Pro Controller, such as the 8BitDo Pro 2 in S (Switch) mode.
//
// Battery: byte 2 of the standard full report (0x30) and of every subcommand reply (0x21):
//   high nibble = level, 8 full, 6 medium, 4 low, 2 critical, 0 empty; bit 0x10 = charging.
// In the simple HID mode (report 0x3F) the controller sends no battery, so we send one harmless
// subcommand (0x02, request device info) and read the 0x21 reply, which always carries byte 2.
// The level is coarse, so the percentage is the middle of each bucket.
// Layout reference: Linux drivers/hid/hid-nintendo.c, dekuNukem/Nintendo_Switch_Reverse_Engineering.
#include "../drivers/drivers.h"

namespace {

const wchar_t* ModelName(USHORT pid) {
    switch (pid) {
        case 0x2006: return L"Joy-Con (L)";
        case 0x2007: return L"Joy-Con (R)";
        default: return L"Pro Controller";
    }
}

bool IsNintendoPad(USHORT pid) { return pid == 0x2009 || pid == 0x2006 || pid == 0x2007; }

// Returns the battery byte, or -1 when the controller did not answer.
int ReadBatteryByte(HidDev& d) {
    // Output report 0x01: id, packet counter, 8 bytes of neutral rumble, subcommand, arguments.
    std::vector<BYTE> out = {0x01, 0x00, 0x00, 0x01, 0x40, 0x40, 0x00, 0x01, 0x40, 0x40, 0x02};
    d.Flush();
    if (!d.Write(out, 200)) return -1;
    std::vector<BYTE> r;
    ULONGLONG end = GetTickCount64() + 600;
    while ((LONGLONG)end - (LONGLONG)GetTickCount64() > 0) {
        if (d.Read(r, 100) < 3) continue;
        if (r[0] == 0x21 || r[0] == 0x30 || r[0] == 0x31) return r[2];
    }
    return -1;
}

}  // namespace

void PollNintendo(PollContext& ctx) {
    for (const auto& c : ctx.colls) {
        if (c.vid != 0x057E || !IsNintendoPad(c.pid) || ctx.IsClaimed(c.vid, c.pid)) continue;
        if (c.page() != 0x01 || (c.usage() != 0x05 && c.usage() != 0x04)) continue;  // gamepad
        HidDev d;
        if (!d.Open(c)) continue;
        int b = ReadBatteryByte(d);
        d.Close();
        if (b < 0) continue;

        int level = b >> 4 & 0x0E;  // even values; bit 0 of the nibble is the charging flag
        static const struct { int level; int pct; const wchar_t* text; } kLevels[] = {
            {8, 100, L"Full"}, {6, 70, L"Medium"}, {4, 40, L"Low"}, {2, 10, L"Critical"}, {0, 0, L"Empty"}};
        DeviceStatus s;
        for (const auto& l : kLevels)
            if (level >= l.level) { s.percent = l.pct; s.detail = std::wstring(L"Approximate level: ") + l.text; break; }
        s.charging = (b & 0x10) != 0;
        s.full = s.charging && level >= 8;
        std::wstring product = HidProduct(c);
        s.name = product.empty() ? ModelName(c.pid) : product;
        s.key = ctx.StableKey(L"nintendo:" + Hex4(c.pid));
        s.kind = DeviceKind::Gamepad;
        s.via = c.inLen() > 64 || c.iface < 0 ? L"Bluetooth" : L"USB cable";
        s.vid = c.vid;
        s.pid = c.pid;
        ctx.Add(s, c.vid, c.pid);
    }
}
