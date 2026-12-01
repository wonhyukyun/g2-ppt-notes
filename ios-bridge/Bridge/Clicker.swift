import CoreBluetooth
import CoreMotion
import Foundation
import Network

/// 클리커 모드: 이 폰을 PC·Mac의 발표 리모컨 + 공중 마우스로 쓴다.
///
/// iPhone 앱은 USB 키보드·마우스나 블루투스 마우스(HID)가 될 수 없어서,
/// Mac에서 도는 보조 앱(EvenPptClicker)에 명령을 보내고 그 앱이 실제 키·마우스 입력을 만든다.
/// - USB: Mac 앱이 usbmux로 이 앱의 127.0.0.1:8793 에 접속한다 (노트북 → 폰 방향만 가능).
/// - 블루투스: 이 앱이 BLE 서비스를 광고하고, Mac 앱이 찾아 접속해 알림(notify)을 구독한다.
/// 둘 다 붙어 있으면 USB로만 보낸다 (같은 명령이 두 번 가지 않도록).
///
/// 메시지(한 줄 텍스트): n 다음 · p 이전 · b 화면 가리기 · c 클릭 · m dx dy 커서 이동(픽셀)
final class Clicker: NSObject, ObservableObject {
    static let shared = Clicker()
    static let usbPort: UInt16 = 8793
    static let serviceUUID = CBUUID(string: "6E3A0001-5C4B-4E2B-9F59-0B7E2D9C1A01")
    static let eventUUID = CBUUID(string: "6E3A0002-5C4B-4E2B-9F59-0B7E2D9C1A01")

    @Published private(set) var usbPeer: String? // USB로 붙은 컴퓨터 이름
    @Published private(set) var bleConnected = false
    @Published private(set) var bleState = ""
    @Published private(set) var airActive = false
    @Published var sensitivity: Double = UserDefaults.standard.object(forKey: "airSensitivity") as? Double ?? 1.0 {
        didSet { UserDefaults.standard.set(sensitivity, forKey: "airSensitivity") }
    }

    /// 클리커의 이전·다음으로 이 앱의 발표(모니터 슬라이드·안경 노트)도 같이 넘길지
    @Published var syncPresentation: Bool = UserDefaults.standard.object(forKey: "clickerSyncPresentation") as? Bool ?? true {
        didSet { UserDefaults.standard.set(syncPresentation, forKey: "clickerSyncPresentation") }
    }

    var connected: Bool { usbPeer != nil || bleConnected }
    private(set) var running = false

    private let q = DispatchQueue(label: "clicker")
    private var listener: NWListener?
    private var usbConns: [NWConnection] = []
    private var pm: CBPeripheralManager?
    private var eventChar: CBMutableCharacteristic?
    private var subscribers: [CBCentral] = []
    private var bleQueue: [Data] = [] // 블루투스 전송 대기열 (보낼 자리가 날 때까지)
    private let motion = CMMotionManager()
    private var accX = 0.0, accY = 0.0
    private var pendX = 0.0, pendY = 0.0 // 보내지 못한 커서 이동 (합쳐서 보냄)

    var onLog: ((String) -> Void)?
    private func log(_ s: String) { DispatchQueue.main.async { self.onLog?(s) } }

    // MARK: - 켜기 / 끄기 (클리커 모드일 때만 켠다: 블루투스 권한도 이때 처음 묻는다)

    func setRunning(_ on: Bool) {
        guard on != running else { return }
        running = on
        if on {
            q.async { self.listen() }
            if pm == nil {
                pm = CBPeripheralManager(delegate: self, queue: .main, options: [CBPeripheralManagerOptionShowPowerAlertKey: true])
            } else if pm?.state == .poweredOn { advertise() }
        } else {
            q.async {
                self.listener?.cancel(); self.listener = nil
                self.usbConns.forEach { $0.cancel() }; self.usbConns.removeAll()
                DispatchQueue.main.async { self.usbPeer = nil }
            }
            pm?.stopAdvertising()
            pm?.removeAllServices()
            eventChar = nil; subscribers.removeAll(); bleQueue.removeAll()
            bleConnected = false
            setAir(false)
        }
    }

    // MARK: - 명령

    func next() { send("n"); syncPresenter(.next) }
    func prev() { send("p"); syncPresenter(.prev) }

    /// 슬라이드 번호로 이동: PC에는 번호 + Enter (PowerPoint·Keynote·Google Slides 발표 중 공통)
    func goto(_ n: Int) {
        guard n > 0 else { return }
        send("g \(n)")
        let p = Presenter.shared
        if syncPresentation, p.pageCount > 0 || p.pluginConnected { DispatchQueue.main.async { p.goto(n) } }
    }

    /// 발표 탭에 열어 둔 발표가 있으면 그 슬라이드도 같이 넘긴다 (안경 노트·모니터까지)
    private func syncPresenter(_ a: Presenter.Action) {
        let p = Presenter.shared
        guard syncPresentation, p.pageCount > 0 || p.pluginConnected else { return }
        DispatchQueue.main.async { p.perform(a) }
    }
    func blank() { send("b") }
    func click() { send("c") }

    /// 커서를 dx, dy 픽셀 옮긴다 (소수점은 모아 두었다가 정수가 되면 보낸다)
    func move(dx: Double, dy: Double) {
        accX += dx; accY += dy
        let ix = accX.rounded(.towardZero), iy = accY.rounded(.towardZero)
        guard ix != 0 || iy != 0 else { return }
        accX -= ix; accY -= iy
        pendX += ix; pendY += iy
        flushMove()
    }

    private func flushMove() {
        guard pendX != 0 || pendY != 0 else { return }
        // 블루투스가 밀려 있으면 이동을 더 모아서 다음에 한 번에 보낸다
        if usbPeer == nil && !bleQueue.isEmpty { return }
        let s = "m \(Int(pendX)) \(Int(pendY))"
        pendX = 0; pendY = 0
        send(s)
    }

    private func send(_ s: String) {
        if usbPeer != nil {
            let data = Data((s + "\n").utf8)
            q.async { self.usbConns.forEach { $0.send(content: data, completion: .contentProcessed { _ in }) } }
        } else if bleConnected {
            bleQueue.append(Data(s.utf8))
            drainBLE()
        }
    }

    // MARK: - 공중 마우스 (누르고 있는 동안 자이로로 커서 이동)

    func setAir(_ on: Bool) {
        guard on != airActive else { return }
        airActive = on
        if on {
            guard motion.isDeviceMotionAvailable else { return }
            motion.deviceMotionUpdateInterval = 1.0 / 90
            accX = 0; accY = 0
            motion.startDeviceMotionUpdates(to: .main) { [weak self] m, _ in
                guard let self, let m else { return }
                let dt = self.motion.deviceMotionUpdateInterval
                let k = 1400 * self.sensitivity * dt // 1 라디안(약 57°) 돌리면 약 1400픽셀
                let r = m.rotationRate
                // 폰 위쪽을 화면 쪽으로 향해 들고: 좌우로 돌리기 = z축, 위아래로 기울이기 = x축
                self.move(dx: -r.z * k, dy: -r.x * k)
            }
        } else {
            motion.stopDeviceMotionUpdates()
        }
    }

    // MARK: - USB (usbmux로 들어오는 루프백 연결)

    private func listen() {
        guard running, listener == nil else { return }
        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true
        params.requiredInterfaceType = .loopback
        do {
            let l = try NWListener(using: params, on: NWEndpoint.Port(rawValue: Clicker.usbPort)!)
            l.newConnectionHandler = { [weak self] c in self?.accept(c) }
            l.stateUpdateHandler = { [weak self] st in
                guard let self else { return }
                if case .failed = st {
                    l.cancel(); self.listener = nil
                    self.q.asyncAfter(deadline: .now() + 1) { self.listen() }
                }
            }
            l.start(queue: q)
            listener = l
        } catch {
            log(L("클리커 USB 포트를 열지 못했습니다: %@", "\(error)"))
        }
    }

    private func accept(_ c: NWConnection) {
        c.start(queue: q)
        usbConns.append(c)
        readLoop(c, buf: Data())
        c.stateUpdateHandler = { [weak self] st in
            switch st {
            case .failed, .cancelled: self?.dropUSB(c)
            default: break
            }
        }
    }

    private func readLoop(_ c: NWConnection, buf: Data) {
        c.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] data, _, done, err in
            guard let self else { return }
            var b = buf
            if let data { b.append(data) }
            // Mac 앱이 처음에 "hi 이름" 을 보낸다
            while let nl = b.firstIndex(of: 0x0A) {
                let line = String(decoding: b[b.startIndex..<nl], as: UTF8.self)
                b.removeSubrange(b.startIndex...nl)
                if line.hasPrefix("hi ") {
                    let name = String(line.dropFirst(3))
                    DispatchQueue.main.async {
                        if self.usbPeer == nil { self.log(L("클리커: USB로 %@ 연결됨", name)) }
                        self.usbPeer = name
                    }
                }
            }
            if done || err != nil { self.dropUSB(c); return }
            self.readLoop(c, buf: b)
        }
    }

    private func dropUSB(_ c: NWConnection) {
        guard let i = usbConns.firstIndex(where: { $0 === c }) else { return }
        usbConns.remove(at: i)
        c.cancel()
        if usbConns.isEmpty {
            DispatchQueue.main.async {
                if self.usbPeer != nil { self.log(L("클리커: USB 연결 끊김")) }
                self.usbPeer = nil
            }
        }
    }

    // MARK: - 블루투스

    private func advertise() {
        guard running, let pm, pm.state == .poweredOn else { return }
        if eventChar == nil {
            let ch = CBMutableCharacteristic(type: Clicker.eventUUID, properties: [.notify, .read], value: nil, permissions: [.readable])
            let svc = CBMutableService(type: Clicker.serviceUUID, primary: true)
            svc.characteristics = [ch]
            pm.add(svc)
            eventChar = ch
        }
        if !pm.isAdvertising {
            pm.startAdvertising([CBAdvertisementDataServiceUUIDsKey: [Clicker.serviceUUID],
                                 CBAdvertisementDataLocalNameKey: "EvenPptBridge"])
        }
    }

    private func drainBLE() {
        guard let pm, let ch = eventChar, !subscribers.isEmpty else { bleQueue.removeAll(); return }
        while let first = bleQueue.first {
            if pm.updateValue(first, for: ch, onSubscribedCentrals: nil) { bleQueue.removeFirst() } else { return }
        }
        flushMove()
    }
}

extension Clicker: CBPeripheralManagerDelegate {
    func peripheralManagerDidUpdateState(_ p: CBPeripheralManager) {
        switch p.state {
        case .poweredOn: bleState = ""; advertise()
        case .poweredOff: bleState = L("블루투스가 꺼져 있습니다"); bleConnected = false
        case .unauthorized: bleState = L("블루투스 권한이 없습니다 (설정 → EvenPptBridge)")
        case .unsupported: bleState = L("이 기기는 블루투스 LE를 지원하지 않습니다")
        default: bleState = ""
        }
    }

    func peripheralManager(_ p: CBPeripheralManager, central: CBCentral, didSubscribeTo ch: CBCharacteristic) {
        if !subscribers.contains(where: { $0.identifier == central.identifier }) { subscribers.append(central) }
        if !bleConnected { log(L("클리커: 블루투스로 컴퓨터 연결됨")) }
        bleConnected = true
    }

    func peripheralManager(_ p: CBPeripheralManager, central: CBCentral, didUnsubscribeFrom ch: CBCharacteristic) {
        subscribers.removeAll { $0.identifier == central.identifier }
        if subscribers.isEmpty {
            bleConnected = false; bleQueue.removeAll()
            log(L("클리커: 블루투스 연결 끊김"))
        }
    }

    func peripheralManagerIsReady(toUpdateSubscribers p: CBPeripheralManager) { drainBLE() }
}
