import Foundation

// Everything here reads text or bytes that come from outside the Mac. Kept free of side effects; see tests/.

func srvPort(_ m: [UInt8], name: String) -> Int? {
    func u16(_ i: Int) -> Int { i + 1 < m.count ? Int(m[i]) << 8 | Int(m[i + 1]) : 0 }
    func readName(_ start: Int) -> (first: String, end: Int)? {
        var i = start, end: Int?, first: String?, hops = 0
        while i < m.count, hops < 32 {
            hops += 1
            let l = Int(m[i])
            if l == 0 { return (first ?? "", end ?? i + 1) }
            if l & 0xC0 == 0xC0 { end = end ?? i + 2; i = u16(i) & 0x3FFF; continue }
            guard i + 1 + l <= m.count else { return nil }
            first = first ?? String(decoding: m[(i + 1)..<(i + 1 + l)], as: UTF8.self)
            i += 1 + l
        }
        return nil
    }
    var i = 12
    for _ in 0..<u16(4) { guard let n = readName(i) else { return nil }; i = n.end + 4 }
    for _ in 0..<(u16(6) + u16(8) + u16(10)) {
        guard let n = readName(i), n.end + 10 <= m.count else { return nil }
        if u16(n.end) == 33, n.first == name, n.end + 16 <= m.count { let p = u16(n.end + 14); return p > 0 ? p : nil }
        i = n.end + 10 + u16(n.end + 8)
    }
    return nil
}

/// The only phone on a cable, for a first setup without Wi-Fi. Network addresses and emulators do not count.
func soleCable(in list: String) -> (serial: String, state: String)? {
    let all = list.split(separator: "\n").dropFirst().compactMap { l -> (serial: String, state: String)? in
        let f = l.split(whereSeparator: { $0 == "\t" || $0 == " " }).map(String.init)
        guard f.count == 2, !f[0].contains(":"), !f[0].contains("._adb"), !f[0].hasPrefix("emulator-") else { return nil }
        return (f[0], f[1])
    }
    return all.count == 1 ? all[0] : nil
}
func usbState(in list: String, serial: String) -> String? {
    for line in list.split(separator: "\n") {
        let f = line.split(whereSeparator: { $0 == "\t" || $0 == " " })
        if f.count >= 2, f[0] == serial { return String(f[1]) }   // over Wi-Fi the first field is an address
    }
    return nil
}

/// Names of the files scrcpy reports as pushed. Its own server, pushed at the start of a session, does not count.
func pushedNames(_ log: String) -> [String] {
    log.split(separator: "\n").compactMap { line in
        guard let r = line.range(of: ": 1 file pushed") else { return nil }
        let name = (String(line[..<r.lowerBound]) as NSString).lastPathComponent
        return name.hasPrefix("scrcpy-server") ? nil : name
    }
}

/// A name from the phone becomes a path on the Mac and part of a shell command on the phone.
func isSafeName(_ name: String) -> Bool {
    !name.isEmpty && name.utf8.count <= 255 && !name.hasPrefix(".")
        && name.rangeOfCharacter(from: CharacterSet(charactersIn: "/\\'\"`$")) == nil
        // Control characters only. CharacterSet.controlCharacters would also refuse the invisible direction
        // marks that Arabic macOS puts in screenshot names.
        && !name.unicodeScalars.contains { $0.properties.generalCategory == .control }
}

/// The name to save under: without invisible direction marks, which can also disguise a file's real extension.
func desktopName(_ name: String) -> String {
    let joiners: Set<UInt32> = [0x200C, 0x200D]    // these two belong to the text itself
    var out = String.UnicodeScalarView()
    for u in name.unicodeScalars where u.properties.generalCategory != .format || joiners.contains(u.value) { out.append(u) }
    let clean = String(out)
    return isSafeName(clean) ? clean : "file"
}

func shellQuoted(_ s: String) -> String { "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'" }

/// "Successfully paired to 192.168.1.5:37000 [guid=adb-SERIAL-abc123]" → "adb-SERIAL-abc123"
func pairedName(_ out: String) -> String? {
    guard out.contains("Successfully paired"), let m = out.firstMatch(of: #/\[guid=(adb-[A-Za-z0-9._-]+)\]/#) else { return nil }
    return String(m.1)
}

/// "adb-SERIAL-abc123" → "SERIAL"
func serialNumber(_ service: String?) -> String? {
    guard let service, service.hasPrefix("adb-"), let dash = service.lastIndex(of: "-") else { return nil }
    let start = service.index(service.startIndex, offsetBy: 4)
    return start < dash ? String(service[start..<dash]) : nil
}

