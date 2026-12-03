import CoreMotion
import SwiftUI
import UserNotifications
import WatchKit

// MARK: - 더블 탭 (Series 9 · Ultra 2 이상, watchOS 11+): 엄지·검지를 두 번 맞대면 [다음]

struct DoubleTapPrimary: ViewModifier {
    func body(content: Content) -> some View {
        if #available(watchOS 11.0, *) {
            content.handGestureShortcut(.primaryAction)
        } else {
            content
        }
    }
}

// MARK: - 손목 튕기기: 손목을 빠르게 비틀면 다음(반대 방향은 이전)

/// 팔 방향(워치 x축) 둘레로 빠르게 비트는 동작을 찾는다.
/// 비튼 뒤 돌아오는 반대 동작은 잠깐 쉬는 시간(쿨다운)으로 무시한다.
final class WristFlick: ObservableObject {
    private let motion = CMMotionManager()
    private var lastFire = Date.distantPast
    var onFlick: ((_ next: Bool) -> Void)?

    /// 앱이 앞에 있고 설정이 켜져 있을 때만 센서를 켠다 (배터리)
    func setActive(_ on: Bool, reverse: Bool) {
        motion.stopDeviceMotionUpdates()
        guard on, motion.isDeviceMotionAvailable else { return }
        motion.deviceMotionUpdateInterval = 1.0 / 50
        motion.startDeviceMotionUpdates(to: .main) { [weak self] m, _ in
            guard let self, let r = m?.rotationRate else { return }
            let x = r.x, others = max(abs(r.y), abs(r.z))
            // 충분히 빠르고(초당 약 7 라디안) 다른 축보다 확실히 큰 비틀기만
            guard abs(x) > 7, abs(x) > others * 2, Date().timeIntervalSince(self.lastFire) > 0.9 else { return }
            self.lastFire = Date()
            let next = (x > 0) != reverse
            self.onFlick?(next)
        }
    }
}

// MARK: - 발표 세션: 손목 튕기기를 켜 두면 손목을 비틀어 화면이 꺼져도 앱이 계속 돌게 한다

/// 손목을 비틀면 워치가 "손목 내림"으로 보고 앱을 비활성으로 돌려서 iPhone으로 보내기가 실패한다.
/// 확장 실행 세션(physical-therapy, 최대 1시간)을 켜 두면 그동안 센서와 iPhone 연결이 계속 산다.
final class PresentSession: NSObject, ObservableObject, WKExtendedRuntimeSessionDelegate {
    private var session: WKExtendedRuntimeSession?
    @Published private(set) var running = false
    var wanted = false

    /// 앱이 앞에 있을 때만 시작할 수 있다
    func update(want: Bool, active: Bool) {
        wanted = want
        if !want { session?.invalidate(); return }
        guard active, session == nil || session?.state == .invalid else { return }
        let s = WKExtendedRuntimeSession()
        s.delegate = self
        s.start()
        session = s
    }

    func extendedRuntimeSessionDidStart(_ s: WKExtendedRuntimeSession) {
        DispatchQueue.main.async { self.running = true }
    }
    func extendedRuntimeSessionWillExpire(_ s: WKExtendedRuntimeSession) {}
    func extendedRuntimeSession(_ s: WKExtendedRuntimeSession, didInvalidateWith reason: WKExtendedRuntimeSessionInvalidationReason, error: Error?) {
        DispatchQueue.main.async {
            self.running = false
            if self.session === s { self.session = nil }
        }
    }
}

// MARK: - 발표 타이머: 정한 시간에서 거꾸로 세고, 경고 시점·1분 전·시간 끝에 손목 진동

/// 진동은 알림으로 예약해 두어서 손목을 내려 앱이 뒤로 가도 울린다.
final class PresoTimer: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    @AppStorage("timerMinutes") var minutes = 20 { willSet { objectWillChange.send() } }
    @AppStorage("timerWarn") var warnMinutes = 5 { willSet { objectWillChange.send() } }
    @Published private(set) var startedAt: Date?      // 돌고 있으면 시작(재개) 시각
    @Published private(set) var elapsedBefore: TimeInterval = 0 // 멈추기 전까지 흐른 시간

    var running: Bool { startedAt != nil }
    var used: Bool { running || elapsedBefore > 0 }
    var total: TimeInterval { TimeInterval(minutes * 60) }

    func elapsed(at now: Date = Date()) -> TimeInterval {
        elapsedBefore + (startedAt.map { now.timeIntervalSince($0) } ?? 0)
    }
    func remaining(at now: Date = Date()) -> TimeInterval { total - elapsed(at: now) }

    override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    func toggle() { running ? pause() : start() }

    func start() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
        startedAt = Date()
        schedule()
        WKInterfaceDevice.current().play(.start)
    }

    func pause() {
        elapsedBefore = elapsed()
        startedAt = nil
        cancel()
        WKInterfaceDevice.current().play(.stop)
    }

    func reset() {
        startedAt = nil
        elapsedBefore = 0
        cancel()
    }

    private let ids = ["timer.warn", "timer.oneMinute", "timer.end"]

    private func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }

    /// 남은 시간 기준으로 경고·1분 전·끝 알림을 예약
    private func schedule() {
        cancel()
        let left = remaining()
        let marks: [(String, TimeInterval, String)] = [
            (ids[0], TimeInterval(warnMinutes * 60), L("발표 %d분 남았습니다", warnMinutes)),
            (ids[1], 60, L("발표 1분 남았습니다")),
            (ids[2], 0, L("발표 시간이 끝났습니다")),
        ]
        for (id, before, text) in marks where before < left && (id != ids[0] || warnMinutes > 1) {
            let c = UNMutableNotificationContent()
            c.title = L("발표 타이머")
            c.body = text
            c.sound = .default
            let t = UNTimeIntervalNotificationTrigger(timeInterval: max(1, left - before), repeats: false)
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c, trigger: t))
        }
    }

    // 앱이 앞에 있을 때도 진동·배너
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent n: UNNotification,
                                withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        let end = n.request.identifier == "timer.end"
        WKInterfaceDevice.current().play(end ? .failure : .notification)
        if end { DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { WKInterfaceDevice.current().play(.failure) } }
        done([.banner, .sound])
    }
}

/// 00:00 형식 (넘기면 앞에 +)
func clock(_ t: TimeInterval) -> String {
    let s = Int(abs(t).rounded(.down))
    return (t < 0 ? "+" : "") + String(format: "%d:%02d", s / 60, s % 60)
}

// MARK: - 타이머 화면

struct TimerView: View {
    @ObservedObject var timer: PresoTimer

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let left = timer.remaining(at: ctx.date)
            VStack(spacing: 6) {
                Text(clock(left))
                    .font(.system(size: 44, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(left < 0 ? .red : left <= Double(timer.warnMinutes * 60) && timer.used ? .orange : .primary)
                    .minimumScaleFactor(0.6)
                if !timer.used {
                    HStack {
                        Button { timer.minutes = max(1, timer.minutes - 1) } label: { Image(systemName: "minus") }
                        Text(L("%d분", timer.minutes)).font(.headline.monospacedDigit()).frame(minWidth: 50)
                        Button { timer.minutes = min(180, timer.minutes + 1) } label: { Image(systemName: "plus") }
                    }
                    .buttonStyle(.bordered)
                }
                HStack(spacing: 6) {
                    Button { timer.toggle() } label: {
                        Image(systemName: timer.running ? "pause.fill" : "play.fill").frame(maxWidth: .infinity)
                    }
                    .tint(timer.running ? .orange : .green)
                    .buttonStyle(.borderedProminent)
                    if timer.used {
                        Button { timer.reset() } label: { Image(systemName: "arrow.counterclockwise").frame(maxWidth: .infinity) }
                            .buttonStyle(.bordered)
                    }
                }
            }
        }
        .navigationTitle(L("타이머"))
    }
}

// MARK: - 설정 화면

struct SettingsView: View {
    @ObservedObject var timer: PresoTimer
    @AppStorage("flick") private var flick = false
    @AppStorage("flickReverse") private var flickReverse = false

    var body: some View {
        List {
            Section {
                Toggle(L("손목 튕기기"), isOn: $flick)
                if flick { Toggle(L("방향 반대로"), isOn: $flickReverse) }
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("손목을 빠르게 바깥으로 비틀면 다음, 안쪽으로 비틀면 이전 슬라이드입니다."))
                    // watchOS 26+ 시스템 손목 튕기기가 같은 동작으로 앱을 닫고 시계 화면으로 보낸다
                    if flick {
                        Text(L("시계 화면으로 돌아가 버리면 워치의 설정 → 제스처 → 손목 튕기기를 끄세요."))
                            .foregroundStyle(.orange)
                    }
                }
            }
            Section {
                HStack {
                    Text(L("경고 %d분 전", timer.warnMinutes)).font(.body.monospacedDigit())
                    Spacer()
                    Button { timer.warnMinutes = max(1, timer.warnMinutes - 1) } label: { Image(systemName: "minus") }
                        .buttonStyle(.bordered).frame(width: 40)
                    Button { timer.warnMinutes = min(30, timer.warnMinutes + 1) } label: { Image(systemName: "plus") }
                        .buttonStyle(.bordered).frame(width: 40)
                }
            } header: {
                Text(L("타이머"))
            } footer: {
                Text(L("경고 시점, 1분 전, 시간이 끝날 때 손목에 진동이 옵니다."))
            }
            Section {
                Text(L("엄지와 검지를 두 번 맞대면(더블 탭) 다음 슬라이드로 넘어갑니다. Series 9 · Ultra 2 이상"))
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .navigationTitle(L("설정"))
    }
}
