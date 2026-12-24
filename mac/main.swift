import AppKit
import ServiceManagement

// Finds the paired Galaxy with the system's Bonjour, connects adb, and runs scrcpy.
/// The paired phone, or empty before the first pairing.
var serial: String { serialNumber(UserDefaults.standard.string(forKey: "service")) ?? UserDefaults.standard.string(forKey: "usbSerial") ?? "" }
/// Interface text. The Arabic original is the key; English is in en.lproj.
func t(_ s: String) -> String { NSLocalizedString(s, comment: "") }
let smoothBufferMs = 25
/// Where adb and scrcpy are: inside the app when it ships with them, otherwise Homebrew's folder.
let bin: String = ProcessInfo.processInfo.environment["GM_BIN"]
    ?? [Bundle.main.bundlePath + "/Contents/Resources/scrcpy/", "/opt/homebrew/bin/", "/usr/local/bin/"].first { FileManager.default.isExecutableFile(atPath: $0 + "scrcpy") }
    ?? "/opt/homebrew/bin/"

let logURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/Difaf.log")
func note(_ s: String) {
    let line = Data("\(Date().formatted(.iso8601.time(includingFractionalSeconds: true))) \(s)\n".utf8)
    if let h = try? FileHandle(forWritingTo: logURL) { h.seekToEndOfFile(); h.write(line); try? h.close() }
}

@discardableResult
func run(_ tool: String, _ args: [String], timeout: TimeInterval) -> String {
    let p = Process(), pipe = Pipe()
    p.executableURL = URL(fileURLWithPath: bin + tool)
    p.arguments = args
    p.standardOutput = pipe
    p.standardError = pipe
    p.standardInput = FileHandle.nullDevice
    // Read as it arrives: an adb server started here keeps the pipe open, so waiting for EOF would hang.
    let lock = NSLock()
    var data = Data()
    pipe.fileHandleForReading.readabilityHandler = { h in
        let d = h.availableData
        if d.isEmpty { h.readabilityHandler = nil; return }
        lock.lock(); data.append(d); lock.unlock()
    }
    let done = DispatchSemaphore(value: 0)
    p.terminationHandler = { _ in done.signal() }
    do { try p.run() } catch { return "launch failed: \(error.localizedDescription)" }
    if done.wait(timeout: .now() + timeout) == .timedOut { p.terminate() }
    usleep(100_000)
    pipe.fileHandleForReading.readabilityHandler = nil
    lock.lock(); defer { lock.unlock() }
    return String(decoding: data, as: UTF8.self)
}

/// Asks the phone itself for its current port. macOS caches the old one for many seconds after it changes.
func askPhone(_ name: String, lastIP: String?) -> String? {
    var q = Data([0x12, 0x34, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0])
    for l in (name + "._adb-tls-connect._tcp.local").split(separator: ".") { q.append(UInt8(l.utf8.count)); q.append(contentsOf: l.utf8) }
    q.append(contentsOf: [0, 0, 33, 0x80, 1])   // SRV, unicast reply requested
    let fd = socket(AF_INET, SOCK_DGRAM, 0)
    guard fd >= 0 else { return nil }
    defer { close(fd) }
    var tv = timeval(tv_sec: 0, tv_usec: 400_000)
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
    for ip in [lastIP, "224.0.0.251"].compactMap({ $0 }) {
        var a = sockaddr_in()
        a.sin_family = sa_family_t(AF_INET)
        a.sin_port = in_port_t(5353).bigEndian
        inet_pton(AF_INET, ip, &a.sin_addr)
        _ = q.withUnsafeBytes { b in
            withUnsafePointer(to: &a) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                sendto(fd, b.baseAddress, b.count, 0, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) } }
        }
    }
    var buf = [UInt8](repeating: 0, count: 2048)
    var from = sockaddr_in()
    var len = socklen_t(MemoryLayout<sockaddr_in>.size)
    let n = withUnsafeMutablePointer(to: &from) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
        recvfrom(fd, &buf, buf.count, 0, $0, &len) } }
    guard n > 12, let port = srvPort(Array(buf[0..<n]), name: name) else { return nil }
    var text = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
    inet_ntop(AF_INET, &from.sin_addr, &text, socklen_t(INET_ADDRSTRLEN))
    return "\(String(cString: text)):\(port)"
}

/// "device", "unauthorized"… when the phone is on the cable; nil when it is not.
func usbState() -> String? { usbState(in: run("adb", ["devices"], timeout: 4), serial: serial) }

/// Collects the files the phone app puts in its outbox and places them on the desktop.
final class Receiver {
    private let addr: String, log: URL, secondDisplay: Bool
    private var pushTimer: DispatchSourceTimer?
    private var pushedCount = 0
    private let queue = DispatchQueue(label: "receiver")
    private var shell: Process?
    private var stopped = false
    private var busy = Set<String>()        // seen and not finished; touched on `queue` only
    var onReceived: (String) -> Void = { _ in }
    var onProblem: (String) -> Void = { _ in }
    static let fromMac = "/sdcard/Download/Mac"
    static let phoneDir = "/sdcard/Android/data/app.difaf/files"

    /// scrcpy writes the number of a second display, and each file it has pushed, to its log.
    init(addr: String, log: URL, secondDisplay: Bool) { self.addr = addr; self.log = log; self.secondDisplay = secondDisplay }

    func start() {
        DispatchQueue.global().async {
            var display = 0
            if self.secondDisplay {
                for _ in 0..<20 {
                    let t = (try? String(contentsOf: self.log, encoding: .utf8)) ?? ""
                    if let m = t.firstMatch(of: #/New display: .*\(id=(\d+)\)/#), let n = Int(m.1) { display = n; break }
                    usleep(500_000)
                }
            } else { sleep(2) }
            DispatchQueue.main.async { self.listen(display) }
        }
    }

    private func listen(_ display: Int) {
        guard !stopped else { return }
        let d = Receiver.phoneDir
        let script = "mkdir -p \(Receiver.fromMac); am start-foreground-service -n app.difaf/.DropService --ei display \(display) >/dev/null 2>&1; "
            + "while :; do touch \(d)/alive; for f in \(d)/outbox/*; do [ -f \"$f\" ] && echo \"${f##*/}\"; done; sleep 1; done 2>/dev/null"
        let p = Process(), pipe = Pipe()
        p.executableURL = URL(fileURLWithPath: bin + "adb")
        p.arguments = ["-s", addr, "shell", script]
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        p.standardInput = FileHandle.nullDevice
        var rest = Data()
        pipe.fileHandleForReading.readabilityHandler = { h in
            let data = h.availableData
            if data.isEmpty { h.readabilityHandler = nil; return }
            rest.append(data)
            while let nl = rest.firstIndex(of: 10) {
                let name = String(decoding: rest[rest.startIndex..<nl], as: UTF8.self).trimmingCharacters(in: .newlines)
                rest.removeSubrange(rest.startIndex...nl)
                self.queue.async { self.take(name) }
            }
        }
        // The mirror can outlive this shell; without a restart files would silently stop arriving.
        p.terminationHandler = { _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                guard let self, !self.stopped else { return }
                note("receiver restarted")
                self.pushTimer?.cancel()
                self.listen(display)
            }
        }
        do { try p.run(); shell = p; watchPushes(display); note("receiver on display \(display)") } catch { note("receiver: \(error)") }
    }

    func stop() { stopped = true; shell?.terminate(); pushTimer?.cancel() }

    /// Files dropped on the window go to the phone silently, so tell the phone app to announce them.
    private func watchPushes(_ display: Int) {
        let t = DispatchSource.makeTimerSource(queue: DispatchQueue(label: "pushes"))
        t.schedule(deadline: .now() + 1, repeating: 0.7)
        t.setEventHandler { [weak self] in
            guard let self, let text = try? String(contentsOf: self.log, encoding: .utf8) else { return }
            let names = pushedNames(text)
            guard names.count > self.pushedCount else { return }
            let new = names[self.pushedCount...]
            self.pushedCount = names.count
            let label = new.count == 1 ? new.first! : ""
            let quoted = shellQuoted(label)
            let out = run("adb", ["-s", self.addr, "shell", "am start-foreground-service -n app.difaf/.DropService "
                + "--ei display \(display) --ei arrived \(new.count) --es name \(quoted)"], timeout: 8)
            note("announced \(new.count) pushed\(out.contains("Error") ? ": " + out.suffix(120) : "")")
        }
        t.resume()
        pushTimer = t
    }

    private func take(_ name: String) {
        // The name goes into a path and a shell command, so accept only what the phone app produces.
        guard isSafeName(name) else {
            if !name.isEmpty, busy.insert(name).inserted {
                note("refused a file name")
                DispatchQueue.main.async { self.onProblem(t("اسم الملف فيه رموز لا يقبلها ضفاف. غيّر اسمه على الهاتف وأرسله من جديد.")) }
            }
            return
        }
        guard busy.insert(name).inserted else { return }
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let remote = "\(Receiver.phoneDir)/outbox/\(name)"
        let out = run("adb", ["-s", addr, "pull", remote, tmp.path], timeout: 1800)
        guard out.contains("1 file pulled"), fm.fileExists(atPath: tmp.path) else {
            note("pull failed: \(out.suffix(160))")
            try? fm.removeItem(at: tmp)
            queue.asyncAfter(deadline: .now() + 3) { self.busy.remove(name) }   // try again
            return
        }
        let desktop = fm.urls(for: .desktopDirectory, in: .userDomainMask)[0]
        do {
            // Like a download: macOS then checks the file before it is first opened.
            var marked = tmp, values = URLResourceValues()
            values.quarantineProperties = [kLSQuarantineAgentNameKey as String: "Difaf", kLSQuarantineTypeKey as String: kLSQuarantineTypeOtherDownload as String]
            try marked.setResourceValues(values)
            var dest = desktop.appendingPathComponent(desktopName(name))
            let ext = dest.pathExtension, base = dest.deletingPathExtension().lastPathComponent
            var n = 2
            while fm.fileExists(atPath: dest.path) {
                dest = desktop.appendingPathComponent(ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)")
                n += 1
            }
            try fm.moveItem(at: tmp, to: dest)
        } catch {
            note("desktop: \(error.localizedDescription)")
            try? fm.removeItem(at: tmp)   // the phone still has it; it stays in `busy` until the next connection
            DispatchQueue.main.async { self.onProblem(t("اسمح للتطبيق بالوصول إلى سطح المكتب من إعدادات النظام ← الخصوصية والأمن ← الملفات والمجلدات.")) }
            return
        }
        run("adb", ["-s", addr, "shell", "rm -f '\(remote)'"], timeout: 10)
        note("received a file")
        DispatchQueue.main.async { self.onReceived(name) }
        queue.asyncAfter(deadline: .now() + 3) { self.busy.remove(name) }       // names already queued are stale
    }
}

final class App: NSObject, NSApplicationDelegate, NetServiceBrowserDelegate, NetServiceDelegate {
    enum State { case searching, connecting, mirroring }
    var state = State.searching
    var browser = NetServiceBrowser()
    var found: String?
    var asking = false
    var ticks = 0
    var usbDismissed = false      // the window was closed with the cable still in; wait for a replug or a click
    var overUSB = false
    var receiver: Receiver?
    var known: String? {
        get { UserDefaults.standard.string(forKey: "service") }
        set { UserDefaults.standard.set(newValue, forKey: "service") }
    }
    var lastIP: String? {
        get { UserDefaults.standard.string(forKey: "ip") }
        set { UserDefaults.standard.set(newValue, forKey: "ip") }
    }
    var resolving: NetService?
    var pausedUntil = Date.distantPast
    var scrcpy: Process?
    var address: String?
    var timer: Timer?

    var window: NSWindow!
    var statusItem: NSStatusItem!
    let phoneItem = NSMenuItem(title: t("شاشة الهاتف"), action: #selector(choosePhone), keyEquivalent: "")
    let dexItem = NSMenuItem(title: t("سطح المكتب DeX"), action: #selector(chooseDex), keyEquivalent: "")
    let smoothItem = NSMenuItem(title: t("عرض أنعم عبر الواي فاي"), action: #selector(toggleSmooth), keyEquivalent: "")
    let darkItem = NSMenuItem(title: t("أطفئ شاشة الهاتف أثناء العرض"), action: #selector(toggleDark), keyEquivalent: "")
    var restarting = false        // the window is being reopened with a changed option
    let flipItem = NSMenuItem(title: t("السحب الأفقي يتبع الأصابع"), action: #selector(toggleFlip), keyEquivalent: "")
    let loginItem = NSMenuItem(title: t("افتح تلقائيًا مع تشغيل الماك"), action: #selector(toggleLogin), keyEquivalent: "")
    let titleLabel = NSTextField(labelWithString: "")
    let detail = NSTextField(wrappingLabelWithString: "")
    let spinner = NSProgressIndicator()
    let qr = NSImageView()

    func applicationDidFinishLaunching(_ n: Notification) {
        FileManager.default.createFile(atPath: logURL.path, contents: nil)
        note("started")
        UserDefaults.standard.register(defaults: ["flipHorizontal": true, "smooth": true])
        buildMenu()
        buildWindow()
        buildStatusItem()
        show(t("جارٍ البحث عن الهاتف…"), t("اضغط زر «ضفاف» على هاتفك، أو وصّله بالسلك."))
        browse()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: Discovery
    func browse() {
        browser.stop()
        browser.delegate = nil
        found = nil
        browser = NetServiceBrowser()
        browser.delegate = self
        browser.searchForServices(ofType: "_adb-tls-connect._tcp.", inDomain: "local.")
    }

    func netServiceBrowser(_ b: NetServiceBrowser, didFind s: NetService, moreComing: Bool) {
        if !serial.isEmpty, serialNumber(s.name) == serial { found = s.name; note("found \(s.name)"); tick() }
    }

    func netServiceBrowser(_ b: NetServiceBrowser, didRemove s: NetService, moreComing: Bool) {
        if s.name == found { found = nil; note("lost \(s.name)") }
    }

    func netServiceBrowser(_ b: NetServiceBrowser, didNotSearch e: [String: NSNumber]) {
        note("browse failed \(e)")
        show(t("الماك يمنع البحث في الشبكة"), t("اسمح للتطبيق من إعدادات النظام ← الخصوصية والأمن ← الشبكة المحلية."), busy: false)
    }

    // MARK: Setup
    var pairing: Pairing?
    var declined = Set<String>()

    func startPairing() {
        pairing?.stop()
        let p = Pairing()
        pairing = p
        p.onWorking = { [weak self] in self?.qr.isHidden = true; self?.show(t("جارٍ الإقران…"), t("أبقِ الهاتف على الشبكة نفسها.")) }
        p.onPaired = { [weak self] name in
            guard let self else { return }
            self.known = name
            self.found = nil
            self.pairing = nil
            self.show(t("تم الإقران، جارٍ الاتصال…"), "")
            self.browse()
        }
        p.onFailed = { [weak self] _ in
            self?.show(t("لم يكتمل الإقران"), t("سيظهر رمز جديد بعد لحظات."))
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { if self?.pairing === p { self?.startPairing() } }
        }
        qr.image = p.image(side: 200)
        qr.isHidden = false
        show(t("اربط هاتفك أول مرة"), t("على الهاتف: الإعدادات ← خيارات المطور ← تصحيح الأخطاء اللاسلكي ← إقران الجهاز برمز QR، ثم صوّر هذا الرمز.\nأو وصّل الهاتف بالسلك."), busy: false)
        p.start()
    }

    /// A phone on the cable is used only after a yes: it may be someone else's, or there just to charge.
    func offerCable(_ found: String) {
        guard !declined.contains(found) else { return }
        asking = true
        DispatchQueue.global().async {
            let model = run("adb", ["-s", found, "shell", "getprop ro.product.model"], timeout: 5).trimmingCharacters(in: .whitespacesAndNewlines)
            DispatchQueue.main.async {
                let a = NSAlert()
                a.messageText = t("ربط هذا الهاتف؟")
                a.informativeText = String(model.prefix(60))
                a.addButton(withTitle: t("ربط"))
                a.addButton(withTitle: t("ليس الآن"))
                let yes = a.runModal() == .alertFirstButtonReturn
                self.asking = false
                guard yes else { self.declined.insert(found); return }
                self.pairing?.stop()
                self.pairing = nil
                UserDefaults.standard.set(found, forKey: "usbSerial")
            }
        }
    }

    @objc func forgetPhone() {
        let a = NSAlert()
        a.messageText = t("ربط هاتف آخر؟")
        a.informativeText = t("سينسى الماك الهاتف الحالي. لإلغاء الإذن نهائيًا احذف هذا الماك أيضًا من «تصحيح الأخطاء اللاسلكي» على الهاتف.")
        a.addButton(withTitle: t("ربط هاتف آخر"))
        a.addButton(withTitle: t("إلغاء"))
        guard a.runModal() == .alertFirstButtonReturn else { return }
        for k in ["service", "usbSerial", "ip"] { UserDefaults.standard.removeObject(forKey: k) }
        found = nil
        if let p = scrcpy { p.terminate() } else { startPairing() }
        window.makeKeyAndOrderFront(nil)
    }

    /// First connection only: offer the phone app, then show the screen.
    func prepare(_ addr: String, usb: Bool = false) {
        state = .connecting
        DispatchQueue.global().async {
            let ready = PhoneApp.installed(addr)
            DispatchQueue.main.async {
                if ready || UserDefaults.standard.bool(forKey: "noPhoneApp") { self.mirror(addr, usb: usb); return }
                let a = NSAlert()
                a.messageText = t("تثبيت تطبيق ضفاف على الهاتف؟")
                a.informativeText = t("يضيف زر العرض ونقل الملفات إلى الماك. سيحصل على إذنين:\n• تشغيل التصحيح اللاسلكي وإيقافه.\n• الظهور فوق التطبيقات، لشريط السحب.\n\nيعمل عرض الشاشة من دونه.")
                a.addButton(withTitle: t("تثبيت"))
                a.addButton(withTitle: t("ليس الآن"))
                guard a.runModal() == .alertFirstButtonReturn else {
                    UserDefaults.standard.set(true, forKey: "noPhoneApp")
                    self.mirror(addr, usb: usb)
                    return
                }
                self.show(t("جارٍ تثبيت تطبيق الهاتف…"), t("وافق على الهاتف إذا طلب ذلك."))
                DispatchQueue.global().async {
                    let problem = PhoneApp.install(addr)
                    if let problem { note("phone app: \(problem)") }
                    DispatchQueue.main.async {
                        if problem != nil {
                            let e = NSAlert()
                            e.messageText = t("تعذّر تثبيت تطبيق الهاتف")
                            e.informativeText = t("سيعمل عرض الشاشة، وسأسألك مرة أخرى عند الاتصال التالي.")
                            e.runModal()
                        }
                        self.mirror(addr, usb: usb)
                    }
                }
            }
        }
    }

    func tick() {
        guard state == .searching, !asking, Date() > pausedUntil else { return }
        if serial.isEmpty {
            if pairing == nil { startPairing() }
            asking = true
            DispatchQueue.global().async {
                let cable = soleCable(in: run("adb", ["devices"], timeout: 4))
                DispatchQueue.main.async {
                    self.asking = false
                    guard self.state == .searching, serial.isEmpty, let cable else { return }
                    if cable.state == "unauthorized" {
                        self.show(t("وافق من شاشة الهاتف"), t("اضغط «السماح» على رسالة تصحيح أخطاء USB."))
                    } else if cable.state == "device" {
                        self.offerCable(cable.serial)
                    }
                }
            }
            return
        }
        if !qr.isHidden { qr.isHidden = true }
        ticks += 1
        asking = true
        let name = known ?? found, ip = lastIP
        DispatchQueue.global().async {
            let usb = usbState()
            let addr = usb == "device" ? nil : name.flatMap { askPhone($0, lastIP: ip) }
            DispatchQueue.main.async {
                self.asking = false
                guard self.state == .searching else { return }
                if usb == nil { self.usbDismissed = false }
                if usb == "device" {
                    if self.usbDismissed { return }
                    note("usb connected")
                    self.prepare(serial, usb: true)
                } else if usb == "unauthorized" {
                    self.show(t("وافق من شاشة الهاتف"), t("اضغط «السماح» على رسالة تصحيح أخطاء USB."))
                } else if let addr {
                    self.connect(addr)
                } else if self.ticks % 5 == 0 { self.resolve() }
            }
        }
    }

    // Fallback through the system's Bonjour, which may still remember an old port.
    func resolve() {
        guard state == .searching, resolving == nil, let name = found else { return }
        let s = NetService(domain: "local.", type: "_adb-tls-connect._tcp.", name: name)
        s.delegate = self
        resolving = s
        s.resolve(withTimeout: 4)
    }

    func netService(_ s: NetService, didNotResolve e: [String: NSNumber]) { resolving = nil; note("resolve failed \(e)") }

    func netServiceDidResolveAddress(_ s: NetService) {
        guard s === resolving else { return }
        let ip = ipv4(s)
        guard let ip else { return }
        s.stop()
        resolving = nil
        connect("\(ip):\(s.port)")
    }

    // MARK: Connection
    func connect(_ addr: String) {
        guard state == .searching else { return }
        state = .connecting
        show(t("وجدت الهاتف، جارٍ الاتصال…"), "")
        DispatchQueue.global().async {
            let out = run("adb", ["connect", addr], timeout: 8)
            let ok = out.contains("connected to")
                && run("adb", ["-s", addr, "get-state"], timeout: 4).contains("device")
            note("connect \(addr) ok=\(ok): \(out.trimmingCharacters(in: .whitespacesAndNewlines))")
            DispatchQueue.main.async {
                if ok {
                    self.known = self.found ?? self.known
                    self.lastIP = addr.split(separator: ":").first.map(String.init)
                    self.prepare(addr)
                    return
                }
                self.state = .searching
                self.pausedUntil = Date().addingTimeInterval(1)
                let unpaired = out.contains("authenticate")
                self.show(unpaired ? t("الهاتف يحتاج إقرانًا من جديد") : t("تعذّر الاتصال، أعيد المحاولة…"),
                          unpaired ? t("أُلغي إقران هذا الماك من إعدادات التصحيح اللاسلكي على الهاتف.") : out)
            }
        }
    }

    func mirror(_ addr: String, usb: Bool = false) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: bin + "scrcpy")
        let dex = UserDefaults.standard.bool(forKey: "dex")
        // uhid: the phone sees a real keyboard, the only way to type Arabic (plain injection is Latin only).
        p.arguments = ["-s", addr, "--window-title", dex ? "Difaf Desktop" : "Difaf", "--keyboard=uhid",
                       "--push-target=\(Receiver.fromMac)/"]
        // A second, computer-sized display: the phone shows its desktop there. On closing, its apps move to the phone.
        if dex { p.arguments! += ["--new-display=1920x1200/200", "--no-vd-destroy-content", "--display-ime-policy=local"] }
        // Measured on a weak link: at scrcpy's default 8 Mbit/s frames sometimes queue for 0.4 s, at this they do not.
        // The desktop keeps its full size, since its text is small.
        if !usb { p.arguments! += ["--max-fps=60"] + (dex ? ["--video-bit-rate=6M"] : ["--video-bit-rate=4M", "--max-size=1600"]) }
        // Wi-Fi delivers frames unevenly; a short buffer evens them out at the cost of that much delay.
        if !usb && UserDefaults.standard.bool(forKey: "smooth") { p.arguments!.append("--video-buffer=\(smoothBufferMs)") }
        // keep-active simulates activity, so the phone does not lock and its own timeout setting is untouched.
        if UserDefaults.standard.bool(forKey: "phoneScreenOff") { p.arguments!.append("--turn-screen-off") }
        if dex || UserDefaults.standard.bool(forKey: "phoneScreenOff") { p.arguments!.append("--keep-active") }
        var env = ProcessInfo.processInfo.environment
        env["ADB"] = bin + "adb"
        env["PATH"] = bin + ":/usr/bin:/bin"
        // Without this scrcpy inherits our bundle identity and macOS can confuse the two apps.
        env["__CFBundleIdentifier"] = nil
        env["XPC_SERVICE_NAME"] = nil
        env["DIFAF_APP"] = Bundle.main.bundlePath   // where scrollfix finds its translations
        if let fix = Bundle.main.path(forResource: "scrollfix", ofType: "dylib") { env["DYLD_INSERT_LIBRARIES"] = fix }
        p.environment = env
        let log = FileManager.default.temporaryDirectory.appendingPathComponent("difaf.log")
        FileManager.default.createFile(atPath: log.path, contents: nil)
        if let h = try? FileHandle(forWritingTo: log) { p.standardOutput = h; p.standardError = h }
        p.terminationHandler = { q in DispatchQueue.main.async { self.ended(q.terminationStatus) } }
        do { try p.run() } catch {
            state = .searching
            pausedUntil = Date().addingTimeInterval(10)
            show(t("تعذّر تشغيل scrcpy"), error.localizedDescription, busy: false)
            return
        }
        scrcpy = p
        address = addr
        overUSB = usb
        state = .mirroring
        window.orderOut(nil)
        let rx = Receiver(addr: addr, log: log, secondDisplay: dex)
        rx.onReceived = { [weak self] _ in self?.received() }
        rx.onProblem = { [weak self] text in
            self?.show(t("تعذّر حفظ الملف على سطح المكتب"), text, busy: false)
            self?.window.makeKeyAndOrderFront(nil)
        }
        receiver = rx
        rx.start()
    }

    func ended(_ status: Int32) {
        note("scrcpy ended \(status)")
        receiver?.stop()
        receiver = nil
        let addr = address
        scrcpy = nil
        address = nil
        state = .searching
        if restarting, let addr {
            restarting = false
            if status == 0 { mirror(addr, usb: overUSB); return }
        }
        if status == 0 && overUSB {
            usbDismissed = true
            show(t("انتهى العرض"), t("لعرض الشاشة مجددًا انقر على أيقونة ضفاف، أو افصل السلك وأعد توصيله."), busy: false)
        } else if status == 0 {   // window closed by the user: also switch wireless debugging off
            pausedUntil = Date().addingTimeInterval(10)   // until switchOff is done
            show(t("انتهى العرض"), t("أُوقف التصحيح اللاسلكي على الهاتف. لعرض الشاشة مجددًا اضغط زر «ضفاف» على الهاتف."), busy: false)
            if let addr {
                DispatchQueue.global().async {
                    self.switchOff(addr)
                    DispatchQueue.main.async { self.pausedUntil = Date().addingTimeInterval(1) }
                }
            }
        } else {
            pausedUntil = Date().addingTimeInterval(1)
            show(t("انقطع الاتصال، أبحث من جديد…"), t("تأكد من السلك، أو من الواي فاي وزر «ضفاف» على الهاتف."))
        }
        browse()
        window.makeKeyAndOrderFront(nil)
    }

    func received() {
        NSSound(named: "Glass")?.play()
        let old = statusItem.button?.image
        guard statusItem.button?.title == "" else { return }
        statusItem.button?.image = NSImage(systemSymbolName: "checkmark.circle.fill", accessibilityDescription: t("وصل ملف"))
        statusItem.button?.title = " "
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            self.statusItem.button?.image = old
            self.statusItem.button?.title = ""
        }
    }

    func switchOff(_ addr: String) {
        run("adb", ["-s", addr, "shell", "settings put global adb_wifi_enabled 0"], timeout: 3)
        run("adb", ["disconnect", addr], timeout: 3)
    }

    // MARK: UI
    func show(_ t: String, _ d: String, busy: Bool = true) {
        titleLabel.stringValue = t
        detail.stringValue = d.trimmingCharacters(in: .whitespacesAndNewlines)
        busy ? spinner.startAnimation(nil) : spinner.stopAnimation(nil)
    }

    func buildWindow() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 470),
                          styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "Difaf"
        window.collectionBehavior = .moveToActiveSpace
        window.isReleasedWhenClosed = false
        let icon = NSImageView(image: NSApp.applicationIconImage)
        icon.heightAnchor.constraint(equalToConstant: 72).isActive = true
        icon.widthAnchor.constraint(equalToConstant: 72).isActive = true
        titleLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        titleLabel.alignment = .center
        detail.alignment = .center
        detail.textColor = .secondaryLabelColor
        detail.preferredMaxLayoutWidth = 320
        spinner.style = .spinning
        spinner.controlSize = .small
        let stack = NSStackView(views: [icon, titleLabel, qr, detail, spinner])
        qr.isHidden = true
        stack.orientation = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        window.contentView!.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: window.contentView!.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: window.contentView!.centerYAnchor),
            stack.widthAnchor.constraint(lessThanOrEqualToConstant: 340)])
        window.center()
    }

    // Stays in the menu bar so the phone's button works even with the window closed.
    func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "iphone.gen3", accessibilityDescription: "Difaf")
        let m = NSMenu()
        m.addItem(withTitle: t("إظهار النافذة"), action: #selector(showWindow), keyEquivalent: "").target = self
        for i in [phoneItem, dexItem] { i.target = self; m.addItem(i) }
        markMode()
        m.addItem(.separator())
        smoothItem.target = self
        smoothItem.state = UserDefaults.standard.bool(forKey: "smooth") ? .on : .off
        m.addItem(smoothItem)
        darkItem.target = self
        darkItem.state = UserDefaults.standard.bool(forKey: "phoneScreenOff") ? .on : .off
        m.addItem(darkItem)
        flipItem.target = self
        flipItem.state = UserDefaults.standard.bool(forKey: "flipHorizontal") ? .on : .off
        m.addItem(flipItem)
        loginItem.target = self
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        m.addItem(loginItem)
        m.addItem(withTitle: t("ربط هاتف آخر…"), action: #selector(forgetPhone), keyEquivalent: "").target = self
        m.addItem(.separator())
        m.addItem(withTitle: t("إنهاء"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = m
    }

    @objc func showWindow() {
        _ = applicationShouldHandleReopen(NSApp, hasVisibleWindows: false)
        if scrcpy == nil { NSApp.activate(ignoringOtherApps: true) }
    }

    @objc func choosePhone() { choose(dex: false) }
    @objc func chooseDex() { choose(dex: true) }

    func choose(dex: Bool) {
        guard dex != UserDefaults.standard.bool(forKey: "dex") else { return }
        UserDefaults.standard.set(dex, forKey: "dex")
        markMode()
        reopen()
    }

    func markMode() {
        let dex = UserDefaults.standard.bool(forKey: "dex")
        phoneItem.state = dex ? .off : .on
        dexItem.state = dex ? .on : .off
    }

    func reopen() {   // apply a changed option to the open window at once
        if let p = scrcpy { restarting = true; p.terminate() }
    }

    @objc func toggleDark() { toggle(darkItem, "phoneScreenOff") }
    @objc func toggleSmooth() { toggle(smoothItem, "smooth") }

    func toggle(_ item: NSMenuItem, _ key: String) {
        let on = item.state != .on
        item.state = on ? .on : .off
        UserDefaults.standard.set(on, forKey: key)
        reopen()
    }

    @objc func toggleFlip() {
        let on = flipItem.state != .on
        flipItem.state = on ? .on : .off
        UserDefaults.standard.set(on, forKey: "flipHorizontal")
        CFPreferencesAppSynchronize(kCFPreferencesCurrentApplication)
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), CFNotificationName("app.difaf.prefs" as CFString), nil, nil, true)   // applies to the open window at once
    }

    @objc func toggleLogin() {
        let s = SMAppService.mainApp
        do { if s.status == .enabled { try s.unregister() } else { try s.register() } } catch { note("login item: \(error)") }
        loginItem.state = s.status == .enabled ? .on : .off
    }

    func buildMenu() {
        let bar = NSMenu(), item = NSMenuItem(), menu = NSMenu()
        menu.addItem(withTitle: t("إنهاء ضفاف"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.submenu = menu
        bar.addItem(item)
        NSApp.mainMenu = bar
    }

    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if let p = scrcpy, let r = NSRunningApplication(processIdentifier: p.processIdentifier) {
            r.activate()
        } else {
            usbDismissed = false
            window.makeKeyAndOrderFront(nil)
        }
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ a: NSApplication) -> Bool { false }

    func applicationWillTerminate(_ n: Notification) {
        let ev = NSAppleEventManager.shared().currentAppleEvent
        let pid = ev?.attributeDescriptor(forKeyword: AEKeyword(keySenderPIDAttr))?.int32Value ?? 0
        let who = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier ?? "-"
        note("quit (requested by pid \(pid) \(who))")
        if ProcessInfo.processInfo.environment["GM_DEBUG"] != nil { note(Thread.callStackSymbols.joined(separator: "\n")) }
        receiver?.stop()
        guard let p = scrcpy, let addr = address else { return }
        p.terminationHandler = nil
        p.terminate()
        if !overUSB { switchOff(addr) }
    }
}

let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.setActivationPolicy(.regular)
#if SNAPSHOT   // build with -DSNAPSHOT to draw the pairing window to a file and quit; touches no phone
app.finishLaunching()
delegate.buildWindow()
delegate.startPairing()
delegate.window.layoutIfNeeded()
let content = delegate.window.contentView!
let shot = content.bitmapImageRepForCachingDisplay(in: content.bounds)!
content.cacheDisplay(in: content.bounds, to: shot)
try! shot.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: ProcessInfo.processInfo.environment["SNAPSHOT_TO"]!))
exit(0)
#endif
app.run()
