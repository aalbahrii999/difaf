import AppKit
import CoreImage

/// Pairs a phone by QR code, as Android Studio does: the phone scans it, then announces itself under the
/// name in the code, and adb completes the pairing with the one-time password that was in the code.
final class Pairing: NSObject, NetServiceBrowserDelegate, NetServiceDelegate {
    private let name = "difaf-" + Pairing.random(8), password = Pairing.random(12)
    private var browser = NetServiceBrowser()
    private var service: NetService?
    private var working = false
    var onWorking: () -> Void = {}
    var onPaired: (String) -> Void = { _ in }    // the phone's adb service name
    var onFailed: (String) -> Void = { _ in }

    static func random(_ n: Int) -> String {
        let set = Array("ABCDEFGHJKLMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz23456789")
        var g = SystemRandomNumberGenerator()    // cryptographically secure on macOS
        return String((0..<n).map { _ in set.randomElement(using: &g)! })
    }

    var code: String { "WIFI:T:ADB;S:\(name);P:\(password);;" }

    func image(side: CGFloat) -> NSImage? {
        guard let f = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        f.setValue(Data(code.utf8), forKey: "inputMessage")
        f.setValue("M", forKey: "inputCorrectionLevel")
        guard let out = f.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)) else { return nil }
        let image = NSImage(size: NSSize(width: side, height: side))
        image.addRepresentation(NSCIImageRep(ciImage: out))
        image.representations.first?.size = image.size
        return image
    }

    func start() {
        browser.delegate = self
        browser.searchForServices(ofType: "_adb-tls-pairing._tcp.", inDomain: "local.")
    }

    func stop() { browser.stop(); browser.delegate = nil; service?.stop(); service?.delegate = nil; service = nil }

    func netServiceBrowser(_ b: NetServiceBrowser, didFind s: NetService, moreComing: Bool) {
        guard s.name == name, !working else { return }
        working = true
        service = s
        s.delegate = self
        s.resolve(withTimeout: 5)
        onWorking()
    }

    func netService(_ s: NetService, didNotResolve e: [String: NSNumber]) { fail("resolve \(e)") }

    func netServiceDidResolveAddress(_ s: NetService) {
        guard s === service, let ip = ipv4(s) else { return }
        let addr = "\(ip):\(s.port)", secret = password
        s.stop()
        service = nil
        DispatchQueue.global().async {
            let out = run("adb", ["pair", addr, secret], timeout: 15)
            let guid = pairedName(out)
            DispatchQueue.main.async { if let guid { self.stop(); self.onPaired(guid) } else { self.fail("pair \(out.suffix(120))") } }
        }
    }

    private func fail(_ why: String) { note("pairing failed: \(why)"); stop(); onFailed(why) }
}

func ipv4(_ s: NetService) -> String? {
    (s.addresses ?? []).lazy.compactMap { d -> String? in
        d.withUnsafeBytes { raw in
            guard raw.count >= MemoryLayout<sockaddr_in>.size else { return nil }
            var a = raw.loadUnaligned(as: sockaddr_in.self)
            guard a.sin_family == UInt8(AF_INET) else { return nil }
            var buf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
            inet_ntop(AF_INET, &a.sin_addr, &buf, socklen_t(INET_ADDRSTRLEN))
            return String(cString: buf)
        }
    }.first
}

/// The phone app: shipped inside this one, installed only after the person agrees.
enum PhoneApp {
    static let id = "app.difaf"
    static var apk: String? { Bundle.main.path(forResource: "Difaf", ofType: "apk") }

    static func installed(_ addr: String) -> Bool {
        run("adb", ["-s", addr, "shell", "pm path --user 0 \(id)"], timeout: 8).contains("package:")
    }

    /// Returns nil when everything worked, otherwise what went wrong.
    static func install(_ addr: String) -> String? {
        guard let apk else { return t("ملف تطبيق الهاتف غير موجود.") }
        let out = run("adb", ["-s", addr, "install", "--user", "0", "-r", apk], timeout: 90)
        guard out.contains("Success") else { return String(out.suffix(200)) }
        run("adb", ["-s", addr, "shell", "pm grant --user 0 \(id) android.permission.WRITE_SECURE_SETTINGS; "
            + "appops set --user 0 \(id) SYSTEM_ALERT_WINDOW allow"], timeout: 10)
        return nil
    }
}
