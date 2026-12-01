import Combine
import Foundation
import WatchConnectivity

/// Apple Watch 리모컨 ↔ 이 앱.
/// - 워치가 보낸 {"action": next|prev|noteUp|noteDown} 을 발표 화면의 버튼과 똑같이 처리한다 (Presenter.perform).
/// - 발표 상태(슬라이드 번호·제목·노트)가 바뀌면 워치로 보낸다.
final class WatchLink: NSObject, WCSessionDelegate {
    static let shared = WatchLink()
    private var bag: AnyCancellable?
    private var lastSent: [String: AnyHashable] = [:]

    func start() {
        guard WCSession.isSupported(), bag == nil else { return }
        let s = WCSession.default
        s.delegate = self
        s.activate()
        // Presenter 의 값이 바뀐 직후(objectWillChange 다음 틱)에 모아서 한 번 보낸다
        bag = Presenter.shared.objectWillChange
            .debounce(for: .milliseconds(120), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.push() }
    }

    /// 워치에 보여 줄 상태
    private func state() -> [String: AnyHashable] {
        let p = Presenter.shared
        return [
            "type": "state",
            "doc": p.pageCount > 0,
            "plugin": p.pluginConnected,
            "monitor": p.externalSize != nil,
            "slide": p.slideLabel.isEmpty && p.pageCount > 0 ? "\(p.page) / \(p.pageCount)" : p.slideLabel,
            "title": p.title,
            "notes": String(p.notes.prefix(600)),
            "noteInfo": p.noteInfo,
            "canUp": p.canNoteUp,
            "canDown": p.canNoteDown,
        ]
    }

    private func push(force: Bool = false) {
        let s = WCSession.default
        guard s.activationState == .activated, s.isPaired else { return }
        let st = state()
        if !force && st == lastSent { return }
        lastSent = st
        // 워치 앱이 열려 있으면 바로, 아니면 다음에 열 때 받도록 applicationContext 로
        if s.isReachable { s.sendMessage(st, replyHandler: nil, errorHandler: nil) }
        if s.isWatchAppInstalled { try? s.updateApplicationContext(st) }
    }

    private func handle(_ msg: [String: Any]) {
        // "sync": 워치가 열리면서 지금 상태만 달라고 할 때 (답장으로 상태를 보낸다)
        // 클리커 모드로 PC·Mac에 붙어 있으면 워치의 이전·다음은 PC로 보낸다
        if let a = msg["action"] as? String, Clicker.shared.running, Clicker.shared.connected, a == "next" || a == "prev" {
            if a == "next" { Clicker.shared.next() } else { Clicker.shared.prev() }
            return
        }
        if let a = msg["action"] as? String, let act = Presenter.Action(rawValue: a) {
            Presenter.shared.perform(act)
            Presenter.shared.note(L("⌚︎ 워치: %@", a))
        }
    }

    // MARK: WCSessionDelegate

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        DispatchQueue.main.async { self.push(force: true) }
    }
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    func sessionReachabilityDidChange(_ session: WCSession) {
        if session.isReachable { DispatchQueue.main.async { self.push(force: true) } }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        DispatchQueue.main.async { self.handle(message) }
    }

    /// 워치는 답장을 받아 바로 화면을 갱신한다 (명령이 도착했다는 확인 겸)
    func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
        DispatchQueue.main.async {
            self.handle(message)
            replyHandler(self.state())
        }
    }
}
