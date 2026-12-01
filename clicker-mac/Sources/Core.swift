import AppKit
import ApplicationServices
import CoreBluetooth
import Foundation

/// iPhone의 EvenPptBridge(클리커 모드)가 보낸 명령을 실제 키·마우스 입력으로 바꾼다.
/// 메시지(한 줄): n 다음 · p 이전 · b 화면 가리기 · c 클릭 · m dx dy 커서 이동
final class ClickerCore: NSObject, ObservableObject {
    static let shared = ClickerCore()
    static let usbPort: UInt16 = 8793
    static let serviceUUID = CBUUID(string: "6E3A0001-5C4B-4E2B-9F59-0B7E2D9C1A01")
    static let eventUUID = CBUUID(string: "6E3A0002-5C4B-4E2B-9F59-0B7E2D9C1A01")

    @Published var usbDevice: String? // USB로 연결된 iPhone 일련번호
    @Published var bleDevice: String? // 블루투스로 연결된 iPhone 이름
    @Published var bleStatus = ""
    @Published var trusted = AXIsProcessTrusted()
    @Published var lastEvent = ""

    private var usb: USBMuxClient?
    private var central: CBCentralManager?
    private var peripheral: CBPeripheral?

    func start() {
        DebugLog.write("start trusted=\(AXIsProcessTrusted()) pid=\(ProcessInfo.processInfo.processIdentifier)")
        // 권한이 없으면 시작할 때 바로 시스템 권한 창을 띄운다
        if !AXIsProcessTrusted() {
            let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(opts)
        }
        usb = USBMuxClient(port: ClickerCore.usbPort,
                           onLine: { [weak self] l in self?.handle(l) },
                           onState: { [weak self] s in DispatchQueue.main.async { self?.usbDevice = s } })
        usb?.start()
        central = CBCentralManager(delegate: self, queue: .main)
        // 손쉬운 사용 권한은 나중에 켤 수도 있으니 주기적으로 다시 확인
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            let t = AXIsProcessTrusted()
            if self?.trusted != t { self?.trusted = t; DebugLog.write("trusted changed → \(t)") }
        }
    }

    /// 손쉬운 사용 권한 창 띄우기 (키·마우스 입력을 만들려면 필요)
    func askAccessibility() {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        trusted = AXIsProcessTrustedWithOptions(opts)
        if !trusted, let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - 명령 처리

    func handle(_ line: String) {
        DebugLog.write(line)
        let parts = line.split(separator: " ")
        guard let cmd = parts.first else { return }
        DispatchQueue.main.async {
            switch cmd {
            case "n": Injector.key(121); self.lastEvent = L("다음 ▶")      // Page Down
            case "p": Injector.key(116); self.lastEvent = L("◀ 이전")      // Page Up
            case "b": Injector.key(11); self.lastEvent = L("화면 가리기")   // B
            case "c": Injector.click(); self.lastEvent = L("클릭")
            case "g":
                // 슬라이드 번호 + Return (PowerPoint·Keynote·Google Slides 발표 중 번호로 이동)
                if parts.count == 2, let n = Int(parts[1]), n > 0 {
                    Injector.typeNumber(n)
                    self.lastEvent = L("슬라이드 %d로 이동", n)
                }
            case "m":
                if parts.count == 3, let dx = Double(parts[1]), let dy = Double(parts[2]) {
                    Injector.move(dx: dx, dy: dy)
                    if self.lastEvent != L("커서 이동") { self.lastEvent = L("커서 이동") }
                }
            default: break
            }
        }
    }
}

// MARK: - 키·마우스 입력

enum Injector {
    private static let src = CGEventSource(stateID: .hidSystemState)

    static func key(_ code: CGKeyCode) {
        CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: true)?.post(tap: .cghidEventTap)
        CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: false)?.post(tap: .cghidEventTap)
    }

    static func move(dx: Double, dy: Double) {
        guard let loc = CGEvent(source: nil)?.location else { return }
        var p = CGPoint(x: loc.x + dx, y: loc.y + dy)
        // 모든 화면을 합친 영역 안에 머물게
        var ids = [CGDirectDisplayID](repeating: 0, count: 16), n: UInt32 = 0
        CGGetActiveDisplayList(16, &ids, &n)
        let bounds = ids.prefix(Int(n)).map { CGDisplayBounds($0) }
        if !bounds.contains(where: { $0.contains(p) }), let near = bounds.min(by: { dist($0, p) < dist($1, p) }) {
            p.x = min(max(p.x, near.minX), near.maxX - 1)
            p.y = min(max(p.y, near.minY), near.maxY - 1)
        }
        // 커서를 직접 옮기고(warp), 마우스 이동 이벤트도 보내서 앱이 hover 등을 알게 한다
        CGWarpMouseCursorPosition(p)
        CGAssociateMouseAndMouseCursorPosition(1)
        CGEvent(mouseEventSource: src, mouseType: .mouseMoved, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap)
    }

    /// 숫자 키를 차례로 누르고 Return.
    /// 발표 앱은 첫 숫자에 "슬라이드 번호" 입력 창을 띄우기도 해서(Keynote), 첫 숫자 뒤와 Return 앞에 조금 쉰다.
    static func typeNumber(_ n: Int) {
        let codes: [Character: CGKeyCode] = ["0": 29, "1": 18, "2": 19, "3": 20, "4": 21, "5": 23, "6": 22, "7": 26, "8": 28, "9": 25]
        let digits = String(n).compactMap { codes[$0] }
        DispatchQueue.global(qos: .userInteractive).async {
            for (i, c) in digits.enumerated() {
                keyHold(c)
                usleep(i == 0 ? 250_000 : 90_000)
            }
            usleep(200_000)
            keyHold(36) // Return
        }
    }

    /// 키를 눌렀다 잠깐 뒤 뗀다 (너무 빠르면 무시하는 앱이 있음)
    static func keyHold(_ code: CGKeyCode) {
        CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: true)?.post(tap: .cghidEventTap)
        usleep(30_000)
        CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: false)?.post(tap: .cghidEventTap)
    }

    static func click() {
        guard let p = CGEvent(source: nil)?.location else { return }
        CGEvent(mouseEventSource: src, mouseType: .leftMouseDown, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap)
        CGEvent(mouseEventSource: src, mouseType: .leftMouseUp, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap)
    }

    private static func dist(_ r: CGRect, _ p: CGPoint) -> CGFloat {
        let x = min(max(p.x, r.minX), r.maxX), y = min(max(p.y, r.minY), r.maxY)
        return hypot(p.x - x, p.y - y)
    }
}

// MARK: - 블루투스 (iPhone이 광고하는 서비스를 찾아 알림을 구독)

extension ClickerCore: CBCentralManagerDelegate, CBPeripheralDelegate {
    func centralManagerDidUpdateState(_ c: CBCentralManager) {
        switch c.state {
        case .poweredOn: bleStatus = L("찾는 중…"); scan()
        case .poweredOff: bleStatus = L("블루투스 꺼짐")
        case .unauthorized: bleStatus = L("블루투스 권한 없음")
        default: bleStatus = ""
        }
    }

    private func scan() {
        guard let central, central.state == .poweredOn else { return }
        // 이미 시스템에 연결된 경우도 찾는다
        if let p = central.retrieveConnectedPeripherals(withServices: [ClickerCore.serviceUUID]).first { connect(p); return }
        central.scanForPeripherals(withServices: [ClickerCore.serviceUUID])
    }

    private func connect(_ p: CBPeripheral) {
        central?.stopScan()
        peripheral = p
        p.delegate = self
        central?.connect(p)
    }

    func centralManager(_ c: CBCentralManager, didDiscover p: CBPeripheral, advertisementData: [String: Any], rssi: NSNumber) {
        guard peripheral == nil else { return }
        connect(p)
    }

    func centralManager(_ c: CBCentralManager, didConnect p: CBPeripheral) {
        p.discoverServices([ClickerCore.serviceUUID])
    }

    func centralManager(_ c: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) {
        peripheral = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.scan() }
    }

    func centralManager(_ c: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: Error?) {
        peripheral = nil; bleDevice = nil; bleStatus = L("찾는 중…")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.scan() }
    }

    func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        guard let s = p.services?.first(where: { $0.uuid == ClickerCore.serviceUUID }) else { central?.cancelPeripheralConnection(p); return }
        p.discoverCharacteristics([ClickerCore.eventUUID], for: s)
    }

    func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor s: CBService, error: Error?) {
        guard let ch = s.characteristics?.first(where: { $0.uuid == ClickerCore.eventUUID }) else { return }
        p.setNotifyValue(true, for: ch)
        bleDevice = p.name ?? "iPhone"
        bleStatus = ""
    }

    func peripheral(_ p: CBPeripheral, didUpdateValueFor ch: CBCharacteristic, error: Error?) {
        guard let d = ch.value, !d.isEmpty else { return }
        handle(String(decoding: d, as: UTF8.self))
    }
}

// MARK: - USB (usbmuxd 프로토콜로 iPhone의 8793 포트에 접속)

final class USBMuxClient {
    private let port: UInt16
    private let onLine: (String) -> Void
    private let onState: (String?) -> Void
    private var devices: [Int: String] = [:] // DeviceID → 일련번호
    private var active: Set<Int> = []
    private let lock = NSLock()

    init(port: UInt16, onLine: @escaping (String) -> Void, onState: @escaping (String?) -> Void) {
        self.port = port; self.onLine = onLine; self.onState = onState
    }

    func start() { Thread { self.listenLoop() }.start() }

    private func listenLoop() {
        while true {
            if let fd = Self.openMux() {
                if Self.sendMsg(fd, ["MessageType": "Listen"], tag: 1) {
                    _ = Self.readMsg(fd) // Result
                    while let m = Self.readMsg(fd) {
                        let type = m["MessageType"] as? String
                        if type == "Attached", let id = m["DeviceID"] as? Int {
                            let props = m["Properties"] as? [String: Any]
                            guard (props?["ConnectionType"] as? String) == "USB" else { continue }
                            let serial = props?["SerialNumber"] as? String ?? "iPhone"
                            lock.lock(); devices[id] = serial; let start = !active.contains(id); active.insert(id); lock.unlock()
                            if start { Thread { self.deviceLoop(id) }.start() }
                        } else if type == "Detached", let id = m["DeviceID"] as? Int {
                            lock.lock(); devices[id] = nil; lock.unlock()
                        }
                    }
                }
                close(fd)
            }
            Thread.sleep(forTimeInterval: 3)
        }
    }

    /// 기기가 꽂혀 있는 동안 계속 접속을 시도한다 (EvenPptBridge가 클리커 모드가 아니면 거절됨 → 2초 뒤 재시도)
    private func deviceLoop(_ id: Int) {
        while true {
            lock.lock(); let serial = devices[id]; lock.unlock()
            guard serial != nil else { break }
            if let fd = Self.openMux() {
                let swapped = Int((port << 8) | (port >> 8))
                if Self.sendMsg(fd, ["MessageType": "Connect", "DeviceID": id, "PortNumber": swapped], tag: 2),
                   let r = Self.readMsg(fd), (r["Number"] as? Int) == 0 {
                    // 이제부터 이 소켓은 폰의 8793 포트와 이어진 TCP 스트림
                    let hi = "hi \(Host.current().localizedName ?? "Mac")\n"
                    _ = hi.withCString { write(fd, $0, strlen($0)) }
                    onState(serial)
                    readLines(fd)
                    onState(nil)
                }
                close(fd)
            }
            Thread.sleep(forTimeInterval: 2)
        }
        lock.lock(); active.remove(id); lock.unlock()
    }

    private func readLines(_ fd: Int32) {
        var buf = [UInt8](), chunk = [UInt8](repeating: 0, count: 4096)
        while true {
            let n = read(fd, &chunk, chunk.count)
            if n <= 0 { return }
            buf.append(contentsOf: chunk[0..<n])
            while let i = buf.firstIndex(of: 0x0A) {
                let line = String(decoding: buf[0..<i], as: UTF8.self)
                buf.removeSubrange(0...i)
                if !line.isEmpty { onLine(line) }
            }
        }
    }

    // ---- usbmuxd 소켓과 메시지 ----

    private static func openMux() -> Int32? {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return nil }
        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let path = "/var/run/usbmuxd"
        withUnsafeMutableBytes(of: &addr.sun_path) { p in
            path.utf8CString.withUnsafeBytes { src in p.copyMemory(from: UnsafeRawBufferPointer(rebasing: src.prefix(p.count - 1))) }
        }
        let ok = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        if ok != 0 { close(fd); return nil }
        var on: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
        return fd
    }

    private static func sendMsg(_ fd: Int32, _ body: [String: Any], tag: UInt32) -> Bool {
        var dict = body
        dict["ClientVersionString"] = "EvenPptClicker"; dict["ProgName"] = "EvenPptClicker"; dict["kLibUSBMuxVersion"] = 3
        guard let pl = try? PropertyListSerialization.data(fromPropertyList: dict, format: .xml, options: 0) else { return false }
        var h = Data()
        for v in [UInt32(16 + pl.count), 1, 8, tag] { withUnsafeBytes(of: v.littleEndian) { h.append(contentsOf: $0) } }
        let all = h + pl
        return all.withUnsafeBytes { write(fd, $0.baseAddress, all.count) } == all.count
    }

    private static func readExact(_ fd: Int32, _ n: Int) -> Data? {
        var out = Data(), buf = [UInt8](repeating: 0, count: n)
        while out.count < n {
            let r = read(fd, &buf, n - out.count)
            if r <= 0 { return nil }
            out.append(contentsOf: buf[0..<r])
        }
        return out
    }

    private static func readMsg(_ fd: Int32) -> [String: Any]? {
        guard let h = readExact(fd, 16) else { return nil }
        let len = Int(h.withUnsafeBytes { $0.load(as: UInt32.self) }.littleEndian)
        guard len >= 16, let body = readExact(fd, len - 16) else { return nil }
        return (try? PropertyListSerialization.propertyList(from: body, format: nil)) as? [String: Any]
    }
}

/// 받은 명령을 ~/Library/Logs/EvenPptClicker.log 에 남긴다 (문제 확인용, 실행할 때마다 새로)
enum DebugLog {
    private static let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/EvenPptClicker.log")
    private static let q = DispatchQueue(label: "debuglog")
    private static var handle: FileHandle? = {
        FileManager.default.createFile(atPath: url.path, contents: nil)
        return try? FileHandle(forWritingTo: url)
    }()
    private static var count = 0

    static func write(_ line: String) {
        q.async {
            count += 1
            guard count <= 5000 else { return }
            let t = String(format: "%.3f", Date().timeIntervalSince1970)
            handle?.write(Data("\(t) \(line)\n".utf8))
        }
    }
}
