import SwiftUI
import WatchConnectivity
import WatchKit

/// Apple Watch 리모컨: 큰 [다음] 버튼, 작은 [이전], 디지털 크라운 = 노트 위·아래.
/// 명령은 iPhone의 EvenPptBridge 로 가고, Bridge 가 안경 노트와 모니터를 함께 넘긴다.
@main
struct PPTRemoteApp: App {
    @StateObject private var link = PhoneLink()
    @StateObject private var timer = PresoTimer()
    @StateObject private var flick = WristFlick()
    @StateObject private var session = PresentSession()
    @AppStorage("flick") private var flickOn = false
    @AppStorage("flickReverse") private var flickReverse = false
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            // 옆으로 밀어 넘기는 3쪽: 리모컨 · 타이머 · 설정
            TabView {
                RemoteView(link: link, timer: timer)
                NavigationStack { TimerView(timer: timer) }
                NavigationStack { SettingsView(timer: timer) }
            }
            .tabViewStyle(.page)
            .onAppear {
                flick.onFlick = { next in link.send(next ? "next" : "prev") }
                updateFlick()
            }
            .onChange(of: flickOn) { _ in updateFlick() }
            .onChange(of: flickReverse) { _ in updateFlick() }
            .onChange(of: session.running) { _ in updateFlick() }
            .onChange(of: phase) { p in updateFlick(); if p == .active { link.sync() } }
        }
    }

    /// 손목 튕기기: 앱이 앞에 있고 설정이 켜져 있을 때만 센서 사용
    /// 켜져 있으면 확장 실행 세션으로 손목을 비틀어 화면이 꺼져도 계속 감지·전송한다
    private func updateFlick() {
        session.update(want: flickOn, active: phase == .active)
        flick.setActive(flickOn && (phase == .active || session.running), reverse: flickReverse)
    }
}

final class PhoneLink: NSObject, ObservableObject, WCSessionDelegate {
    @Published var reachable = false
    private var lastError = 0 // 마지막 전송 실패 코드 (WCError, 문제 확인용)
    @Published var doc = false
    @Published var plugin = false
    @Published var monitor = false
    @Published var slide = ""
    @Published var title = ""
    @Published var notes = ""
    @Published var noteInfo = ""
    @Published var canUp = false
    @Published var canDown = false
    @Published var flash: String? // 잠깐 보여 줄 안내 ("iPhone 연결 안 됨" 등)

    override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
        #if DEBUG
        // 시뮬레이터 시험용: -autoNext 로 실행하면 몇 초 뒤 [다음]을 두 번 누른다
        if ProcessInfo.processInfo.arguments.contains("-autoNext") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 6) { self.send("next") }
            DispatchQueue.main.asyncAfter(deadline: .now() + 9) { self.send("next") }
        }
        #endif
    }

    /// isReachable 이 잠깐 false 여도 보내 본다: 워치 앱이 앞에 있을 때 보내는 메시지는
    /// iPhone 앱이 백그라운드에 있거나 멈춰 있어도 깨워서 전달된다. 실패하면 잠깐 뒤 한 번 더.
    func send(_ action: String) {
        let s = WCSession.default
        guard s.activationState == .activated else {
            s.activate()
            WKInterfaceDevice.current().play(.failure)
            show(L("iPhone의 EvenPptBridge를 열어 두세요"))
            return
        }
        WKInterfaceDevice.current().play(action == "next" || action == "prev" ? .click : .directionUp)
        deliver(action, retry: 2)
    }

    private func deliver(_ action: String, retry: Int) {
        WCSession.default.sendMessage(["action": action], replyHandler: { [weak self] st in
            DispatchQueue.main.async {
                self?.reachable = true
                self?.apply(st)
            }
        }, errorHandler: { [weak self] err in
            DispatchQueue.main.async {
                guard let self else { return }
                self.lastError = (err as NSError).code
                if retry > 0 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { self.deliver(action, retry: retry - 1) }
                } else {
                    WKInterfaceDevice.current().play(.failure)
                    self.show(L("iPhone의 EvenPptBridge를 열어 두세요") + " (\(self.lastError))")
                }
            }
        })
    }

    private func show(_ s: String) {
        flash = s
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            if self?.flash == s { self?.flash = nil }
        }
    }

    private func apply(_ m: [String: Any]) {
        guard m["type"] as? String == "state" else { return }
        doc = m["doc"] as? Bool ?? false
        plugin = m["plugin"] as? Bool ?? false
        monitor = m["monitor"] as? Bool ?? false
        slide = m["slide"] as? String ?? ""
        title = m["title"] as? String ?? ""
        notes = m["notes"] as? String ?? ""
        noteInfo = m["noteInfo"] as? String ?? ""
        canUp = m["canUp"] as? Bool ?? false
        canDown = m["canDown"] as? Bool ?? false
    }

    private func refreshReach(_ s: WCSession) {
        DispatchQueue.main.async {
            self.reachable = s.isReachable
            if !s.receivedApplicationContext.isEmpty { self.apply(s.receivedApplicationContext) }
            if s.isReachable { self.sync() }
        }
    }

    /// iPhone에 지금 상태를 달라고 한다 (답장으로 받음)
    func sync() {
        let s = WCSession.default
        guard s.activationState == .activated else { return }
        // 연결이 안 보여도 보내 본다 (iPhone 앱을 깨운다). 답이 오면 연결된 것.
        s.sendMessage(["action": "sync"], replyHandler: { [weak self] st in
            DispatchQueue.main.async { self?.reachable = true; self?.apply(st) }
        }, errorHandler: nil)
    }

    func session(_ s: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) { refreshReach(s) }
    func sessionReachabilityDidChange(_ s: WCSession) { refreshReach(s) }
    func session(_ s: WCSession, didReceiveMessage m: [String: Any]) { DispatchQueue.main.async { self.apply(m) } }
    func session(_ s: WCSession, didReceiveApplicationContext c: [String: Any]) { DispatchQueue.main.async { self.apply(c) } }
}

struct RemoteView: View {
    @ObservedObject var link: PhoneLink
    @ObservedObject var timer: PresoTimer
    @State private var crown = 0.0
    @State private var crownBase = 0.0
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 4) {
            // 상태 줄: 슬라이드 번호 · 노트 쪽수 · 연결
            HStack(spacing: 4) {
                Circle().fill(link.reachable ? (link.plugin ? .green : .yellow) : .red).frame(width: 6, height: 6)
                Text(link.doc ? link.slide : L("발표 파일 없음")).font(.headline.monospacedDigit()).lineLimit(1)
                Spacer(minLength: 0)
                if !link.noteInfo.isEmpty { Text(link.noteInfo).font(.caption2.monospacedDigit()).foregroundStyle(.secondary) }
                // 타이머가 돌고 있으면 남은 시간
                if timer.used {
                    TimelineView(.periodic(from: .now, by: 1)) { ctx in
                        let left = timer.remaining(at: ctx.date)
                        Text(clock(left)).font(.caption.monospacedDigit().bold())
                            .foregroundStyle(left < 0 ? .red : left <= Double(timer.warnMinutes * 60) ? .orange : .green)
                    }
                }
            }
            // 노트 미리보기 (크라운으로 노트 페이지 넘김)
            Text(link.flash ?? noteText)
                .font(.system(size: 13))
                .foregroundStyle(link.flash != nil ? .orange : .secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .lineLimit(5)
            HStack(spacing: 6) {
                Button { link.send("prev") } label: {
                    Image(systemName: "chevron.left").font(.title3.bold()).frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .buttonStyle(.bordered)
                .frame(width: 48)
                Button { link.send("next") } label: {
                    Text("다음").font(.title2.bold()).frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
                .modifier(DoubleTapPrimary()) // 더블 탭 = 다음
            }
            .frame(height: 74)
        }
        .padding(.horizontal, 4)
        .focusable()
        .focused($focused)
        .digitalCrownRotation($crown, from: -10000, through: 10000, by: 1, sensitivity: .low,
                              isContinuous: true, isHapticFeedbackEnabled: true)
        .onChange(of: crown) { v in
            // 크라운을 한 칸(2단위) 돌릴 때마다 노트 한 페이지
            let d = v - crownBase
            if d >= 2 { crownBase = v; if link.canDown { link.send("noteDown") } }
            else if d <= -2 { crownBase = v; if link.canUp { link.send("noteUp") } }
        }
        .onAppear { focused = true; link.sync() }
        .ignoresSafeArea(edges: .bottom)
    }

    private var noteText: String {
        if !link.reachable { return L("iPhone에서 EvenPptBridge를 열어 두세요") }
        if !link.doc { return L("iPhone에서 발표 파일을 여세요") }
        if !link.notes.isEmpty { return link.notes }
        if !link.title.isEmpty { return link.title }
        return link.plugin ? L("(노트 없음)") : L("안경 노트 연결 없음 · 슬라이드만 넘깁니다")
    }
}
