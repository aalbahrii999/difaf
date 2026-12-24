import Foundation

var failed = 0, passed = 0
func check(_ ok: Bool, _ what: String) { if ok { passed += 1 } else { failed += 1; print("FAIL: \(what)") } }

// Pairing output and service names
check(pairedName("Successfully paired to 192.168.1.5:37000 [guid=adb-ABC123-x1Y2z3]\n") == "adb-ABC123-x1Y2z3", "guid")
check(pairedName("Failed: Wrong password [guid=adb-ABC123-x]") == nil, "failed pairing is not accepted")
check(pairedName("Successfully paired to x [guid=adb-A;rm -rf-x]") == nil, "odd guid")
check(serialNumber("adb-ABC123-x1Y2z3") == "ABC123", "serial")
check(serialNumber("adb-AB-CD-x1") == "AB-CD", "serial with a dash")
for s in [nil, "", "adb-", "adb-ABC", "other-ABC-x"] as [String?] { check(serialNumber(s) == nil, "no serial in \(s ?? "nil")") }

// adb devices
let head = "List of devices attached\n"
check(soleCable(in: head + "ABC\tdevice\n")?.serial == "ABC", "one cable")
check(soleCable(in: head + "ABC\tunauthorized\n")?.state == "unauthorized", "unauthorized")
check(soleCable(in: head + "A\tdevice\nB\tdevice\n") == nil, "two phones: do not guess")
check(soleCable(in: head + "192.168.1.5:5555\tdevice\nemulator-5554\tdevice\nadb-X-y._adb-tls-connect._tcp\tdevice\n") == nil, "network and emulator")
check(usbState(in: head + "ABC\tdevice\n", serial: "ABC") == "device", "paired phone on cable")
check(usbState(in: head + "ABCD\tdevice\n", serial: "ABC") == nil, "another phone")

// File names from the phone
for ok in ["صورة 1.png", "a b (2).pdf", "x"] { check(isSafeName(ok), "allow \(ok)") }
let shot = "\u{200F}لقطة الشاشة 1448-07-12 في 3.22.17\u{00A0}م.png"    // as Arabic macOS names a screenshot
check(isSafeName(shot), "allow a direction mark")
check(desktopName(shot) == "لقطة الشاشة 1448-07-12 في 3.22.17\u{00A0}م.png", "saved without the mark")
check(desktopName("photo\u{202E}gnp.app") == "photognp.app", "no disguised extension")
check(desktopName("می\u{200C}خواهم.txt") == "می\u{200C}خواهم.txt", "joiners stay")
check(desktopName("\u{200F}.zshrc") == "file" && desktopName("\u{200F}") == "file", "nothing hidden behind a mark")
for bad in ["a\u{0}b", "a\tb", "", ".zshrc", "../x", "a/b", "a'b", "a\"b", "a`b", "$(x)", "a\\b", "a\nb", String(repeating: "a", count: 256)] { check(!isSafeName(bad), "refuse \(bad.debugDescription)") }

// Quoting, checked against a real shell
for s in ["it's", "$(touch /tmp/x)", "`id`", "a\"b\\c", "'; echo no; '", "سلام"] {
    let p = Process(), pipe = Pipe()
    p.executableURL = URL(fileURLWithPath: "/bin/sh"); p.arguments = ["-c", "printf %s " + shellQuoted(s)]; p.standardOutput = pipe
    try! p.run(); p.waitUntilExit()
    check(String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self) == s, "quote \(s)")
}

check(pushedNames("/x/scrcpy-server: 1 file pushed, 0 skipped.\nINFO: hi\n/Users/me/ملف.txt: 1 file pushed, 0 skipped.\n") == ["ملف.txt"], "pushed names")

// DNS answers: a good one, then the same one damaged in every way we can think of
func label(_ s: String) -> [UInt8] { [UInt8(s.utf8.count)] + Array(s.utf8) }
let name = "adb-ABC-x1"
let full = label(name) + label("_adb-tls-connect") + label("_tcp") + label("local") + [0]
let good: [UInt8] = [0x12, 0x34, 0x84, 0, 0, 0, 0, 1, 0, 0, 0, 0] + full + [0, 33, 0x80, 1, 0, 0, 0, 120, 0, 8, 0, 0, 0, 0, 0x9C, 0x40, 0xC0, 12]
check(srvPort(good, name: name) == 40000, "srv port")
check(srvPort(good, name: "adb-OTHER-x1") == nil, "srv for another phone")
for n in 0..<good.count { _ = srvPort(Array(good[0..<n]), name: name) }                        // must not crash
check(srvPort([0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0xC0, 12], name: name) == nil, "name pointing at itself")
var g = SystemRandomNumberGenerator()
for _ in 0..<200_000 {
    var m = good
    for _ in 0..<Int.random(in: 1...6, using: &g) { m[Int.random(in: 0..<m.count, using: &g)] = UInt8.random(in: 0...255, using: &g) }
    _ = srvPort(m, name: name)
}
passed += 1

// Every Arabic text in the source has an English translation
let root = URL(fileURLWithPath: CommandLine.arguments[1])
let en = NSDictionary(contentsOf: root.appendingPathComponent("mac/en.lproj/Localizable.strings")) as? [String: String] ?? [:]
for f in ["main.swift", "Pairing.swift", "scrollfix.m"] {
    let s = try! String(contentsOf: root.appendingPathComponent("mac/" + f), encoding: .utf8)
    for m in s.matches(of: #/\b[tT]\(@?"((?:[^"\\]|\\.)*)"\)/#) {
        let key = String(m.1).replacingOccurrences(of: "\\n", with: "\n")
        check(en[key]?.isEmpty == false, "translation for \(key.prefix(40))")
    }
}
// Picture options
for best in [false, true] { for usb in [false, true] { for smooth in [false, true] {
    let dex = pictureOptions(dex: true, usb: usb, best: best, smooth: smooth), phone = pictureOptions(dex: false, usb: usb, best: best, smooth: smooth)
    check(dex.filter { $0.hasPrefix("--new-display=") }.count == 1, "one desktop size")
    check(!phone.contains { $0.hasPrefix("--new-display") }, "no desktop in phone mode")
    check(Set(dex.map { $0.split(separator: "=")[0] }).count == dex.count, "no option twice")
    if best { check(!phone.contains { $0.hasPrefix("--max-size") }, "best quality keeps full size") }
} } }

print("\(passed) passed, \(failed) failed")
exit(failed == 0 ? 0 : 1)
