import AVFoundation

/// 백그라운드 유지: 무음 오디오를 계속 재생해서 iOS가 앱을 멈추지 않게 한다.
/// (Info.plist UIBackgroundModes = audio 필요. 다른 앱 소리와 섞이도록 mixWithOthers 사용)
final class KeepAlive: ObservableObject {
    @Published private(set) var running = false
    var onLog: ((String) -> Void)?

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var wired = false
    private var wanted = false

    init() {
        let nc = NotificationCenter.default
        nc.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] n in
            guard let self, let raw = n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
            if type == .ended, self.wanted {
                self.onLog?(L("오디오 중단 끝 → 백그라운드 유지 다시 시작"))
                self.restart()
            } else if type == .began {
                self.running = false
            }
        }
        nc.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self, self.wanted else { return }
            self.onLog?(L("오디오 서비스 재시작 → 백그라운드 유지 다시 시작"))
            self.wired = false
            self.restart()
        }
        nc.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            guard let self, self.wanted else { return }
            self.restart()
        }
    }

    func setEnabled(_ on: Bool) {
        wanted = on
        #if targetEnvironment(simulator)
        // 시뮬레이터는 오디오 장치 초기화가 시간 초과로 앱을 죽이는 경우가 있어 건너뜀 (백그라운드 제한도 없음)
        onLog?(on ? L("시뮬레이터: 백그라운드 유지(무음 오디오) 생략") : L("백그라운드 유지 꺼짐"))
        #else
        on ? start() : stop()
        #endif
    }

    private func start() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            let fmt = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
            if !wired {
                engine.attach(player)
                engine.connect(player, to: engine.mainMixerNode, format: fmt)
                wired = true
            }
            // 1초짜리 무음 버퍼를 무한 반복
            let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: 44_100)!
            buf.frameLength = 44_100
            player.stop()
            player.scheduleBuffer(buf, at: nil, options: .loops)
            if !engine.isRunning { try engine.start() }
            player.play()
            running = true
            onLog?(L("백그라운드 유지 켜짐 (무음 오디오)"))
        } catch {
            running = false
            onLog?(L("백그라운드 유지 실패: %@", error.localizedDescription))
        }
    }

    private func restart() {
        player.stop()
        engine.stop()
        start()
    }

    private func stop() {
        player.stop()
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        running = false
        onLog?(L("백그라운드 유지 꺼짐"))
    }
}
