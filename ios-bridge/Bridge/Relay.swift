import Foundation
import Network

/// USB 중계기
///
/// - 노트북 서버가 USB(usbmux)로 이 앱의 127.0.0.1:8791 에 "업링크" 연결을 미리 몇 개 열어 둔다.
///   (usbmux는 노트북 → 폰 방향으로만 연결을 열 수 있기 때문)
/// - Even 플러그인이 127.0.0.1:8790 으로 접속하면, 쉬고 있는 업링크 하나와 짝지어
///   양쪽 바이트를 그대로 이어 준다. 그래서 노트북 서버 입장에서는 평범한 HTTP/WebSocket 연결로 보인다.
final class Relay: ObservableObject {
    static let pluginPort: UInt16 = 8790
    static let uplinkPort: UInt16 = 8791

    @Published private(set) var idleUplinks = 0
    @Published private(set) var activeTunnels = 0
    @Published private(set) var listening = false
    @Published private(set) var log: [String] = []

    var laptopConnected: Bool { idleUplinks + activeTunnels > 0 }

    private let q = DispatchQueue(label: "relay")
    private var pluginListener: NWListener?
    private var uplinkListener: NWListener?
    private var idle: [Uplink] = []
    private var waiting: [NWConnection] = []
    private var tunnels = 0
    private var hadLaptop = false

    private final class Uplink {
        let conn: NWConnection
        var pending = Data()
        var peer: NWConnection?
        var closed = false
        init(_ c: NWConnection) { conn = c }
    }

    func start() {
        q.async {
            self.pluginListener = self.listen(Relay.pluginPort, name: L("플러그인")) { self.acceptPlugin($0) }
            self.uplinkListener = self.listen(Relay.uplinkPort, name: "USB") { self.acceptUplink($0) }
        }
    }

    /// 앱이 다시 앞으로 왔을 때 등: 리스너가 죽어 있으면 다시 연다
    func ensureListening() {
        q.async {
            if self.pluginListener == nil || self.uplinkListener == nil {
                self.pluginListener?.cancel(); self.uplinkListener?.cancel()
                self.pluginListener = nil; self.uplinkListener = nil
                self.start()
            }
        }
    }

    /// 베타 기능(PC 연결)을 끄면 중계 포트를 닫는다. 이어져 있던 연결은 끊는다
    func stop() {
        q.async {
            guard self.pluginListener != nil || self.uplinkListener != nil else { return }
            self.pluginListener?.cancel(); self.uplinkListener?.cancel()
            self.pluginListener = nil; self.uplinkListener = nil
            self.waiting.forEach { $0.cancel() }
            self.waiting.removeAll()
            let idle = self.idle
            idle.forEach { self.closeUplink($0) }
            self.publish()
        }
    }

    // MARK: - 리스너 (루프백 전용)

    private func listen(_ port: UInt16, name: String, onConn: @escaping (NWConnection) -> Void) -> NWListener? {
        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true
        params.requiredInterfaceType = .loopback // 같은 폰 안(플러그인)과 USB(usbmux)로 들어오는 연결만
        do {
            let l = try NWListener(using: params, on: NWEndpoint.Port(rawValue: port)!)
            l.newConnectionHandler = { conn in
                guard Relay.isLoopback(conn.endpoint) else { conn.cancel(); return }
                conn.start(queue: self.q)
                onConn(conn)
            }
            l.stateUpdateHandler = { [weak self] st in
                guard let self else { return }
                switch st {
                case .ready:
                    self.note(L("%@ 포트 %d 대기 중", name, Int(port)))
                    self.publish()
                case .failed(let e):
                    self.note(L("%@ 포트 %d 오류: %@ — 1초 뒤 재시도", name, Int(port), "\(e)"))
                    l.cancel()
                    if port == Relay.pluginPort { self.pluginListener = nil } else { self.uplinkListener = nil }
                    self.publish()
                    self.q.asyncAfter(deadline: .now() + 1) {
                        if port == Relay.pluginPort, self.pluginListener == nil {
                            self.pluginListener = self.listen(port, name: name, onConn: onConn)
                        } else if port == Relay.uplinkPort, self.uplinkListener == nil {
                            self.uplinkListener = self.listen(port, name: name, onConn: onConn)
                        }
                    }
                default: break
                }
            }
            l.start(queue: q)
            return l
        } catch {
            note(L("%@ 포트 %d 열기 실패: %@", name, Int(port), "\(error)"))
            return nil
        }
    }

    private static func isLoopback(_ ep: NWEndpoint) -> Bool {
        guard case let .hostPort(host, _) = ep else { return true }
        switch host {
        case .ipv4(let a): return a.isLoopback
        case .ipv6(let a): return a.isLoopback || a.asIPv4?.isLoopback == true
        case .name(let n, _): return n == "localhost"
        @unknown default: return false
        }
    }

    // MARK: - 업링크 (노트북 쪽)

    private func acceptUplink(_ conn: NWConnection) {
        let u = Uplink(conn)
        if !hadLaptop { hadLaptop = true; note(L("노트북 USB 연결됨")) }
        if !waiting.isEmpty {
            pair(u, waiting.removeFirst())
        } else {
            idle.append(u)
        }
        uplinkLoop(u)
        publish()
    }

    private func uplinkLoop(_ u: Uplink) {
        u.conn.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, done, err in
            guard let self else { return }
            if let data, !data.isEmpty {
                if let p = u.peer { p.send(content: data, completion: .contentProcessed { _ in }) }
                else { u.pending.append(data) }
            }
            if done || err != nil { self.closeUplink(u); return }
            self.uplinkLoop(u)
        }
    }

    private func closeUplink(_ u: Uplink) {
        guard !u.closed else { return }
        u.closed = true
        u.conn.cancel()
        if let p = u.peer {
            p.cancel()
            tunnels -= 1
        }
        idle.removeAll { $0 === u }
        if idle.isEmpty && tunnels == 0 && hadLaptop {
            hadLaptop = false
            note(L("노트북 USB 연결 끊김"))
        }
        publish()
    }

    // MARK: - 플러그인 쪽

    private func acceptPlugin(_ conn: NWConnection) {
        if let u = idle.popLast() {
            pair(u, conn)
        } else {
            // 업링크가 잠깐 비어 있을 수 있으니 5초까지 기다린다
            waiting.append(conn)
            q.asyncAfter(deadline: .now() + 5) { [weak self] in
                guard let self, let i = self.waiting.firstIndex(where: { $0 === conn }) else { return }
                self.waiting.remove(at: i)
                conn.cancel()
                self.note(L("노트북 연결 없음: 플러그인 요청을 닫음 (USB와 노트북 서버를 확인하세요)"))
            }
        }
        publish()
    }

    private func pair(_ u: Uplink, _ plugin: NWConnection) {
        u.peer = plugin
        tunnels += 1
        if !u.pending.isEmpty {
            plugin.send(content: u.pending, completion: .contentProcessed { _ in })
            u.pending.removeAll()
        }
        pump(from: plugin, to: u.conn) { [weak self] in self?.closeUplink(u) }
        publish()
    }

    private func pump(from: NWConnection, to: NWConnection, onClose: @escaping () -> Void) {
        from.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, done, err in
            if let data, !data.isEmpty { to.send(content: data, completion: .contentProcessed { _ in }) }
            if done || err != nil { onClose(); return }
            self?.pump(from: from, to: to, onClose: onClose)
        }
    }

    // MARK: - 상태 표시

    private func publish() {
        let i = idle.count, t = tunnels
        let l = pluginListener != nil && uplinkListener != nil
        DispatchQueue.main.async {
            self.idleUplinks = i
            self.activeTunnels = t
            self.listening = l
        }
    }

    func note(_ s: String) {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        let line = "\(f.string(from: Date()))  \(s)"
        FileLog.write(s)
        DispatchQueue.main.async {
            self.log.insert(line, at: 0)
            if self.log.count > 40 { self.log.removeLast(self.log.count - 40) }
        }
    }
}
