import SwiftUI
import UIKit

@main
struct BridgeApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var relay = Relay()
    @ObservedObject private var presenter = Presenter.shared
    @AppStorage("tab") private var tab = "present"
    @StateObject private var keepAlive = KeepAlive()
    @AppStorage("keepAlive") private var keepAliveOn = true
    @AppStorage("pcMode") private var pcMode = "server" // server | clicker
    /// 베타 기능(PC 연결 탭: USB 중계 · 클리커 모드). 꺼져 있으면 탭도 보이지 않고 관련 포트·블루투스도 열지 않는다
    @AppStorage("beta") private var beta = false
    @ObservedObject private var clicker = Clicker.shared
    @Environment(\.scenePhase) private var phase
    @State private var showSettings = false

    var body: some Scene {
        WindowGroup {
            root
                // 블루투스 프레젠터(키보드처럼 동작)의 키를 받는다
                .background(PresenterKeyCatcher().frame(width: 0, height: 0))
                .tint(.green)
                .sheet(isPresented: $showSettings) {
                    SettingsView(presenter: presenter, relay: relay, keepAlive: keepAlive,
                                 keepAliveOn: $keepAliveOn, beta: $beta)
                }
                .onAppear {
                    keepAlive.onLog = { relay.note($0) }
                    presenter.onLog = { relay.note($0) }
                    clicker.onLog = { relay.note($0) }
                    TipJar.shared.start()
                    presenter.start()
                    ExternalDisplay.shared.start()
                    WatchLink.shared.start()
                    #if DEBUG
                    // 시뮬레이터 시험용: -openFile /경로/파일.pptx
                    if let i = ProcessInfo.processInfo.arguments.firstIndex(of: "-openFile"),
                       i + 1 < ProcessInfo.processInfo.arguments.count {
                        let path = ProcessInfo.processInfo.arguments[i + 1]
                        // 상대 경로는 앱의 Documents 기준 (실기기 시험용)
                        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                        presenter.open(url: path.hasPrefix("/") ? URL(fileURLWithPath: path) : docs.appendingPathComponent(path))
                    }
                    // 시뮬레이터 시험용: -openSettings 로 설정 화면을 연 채 시작
                    if ProcessInfo.processInfo.arguments.contains("-openSettings") { showSettings = true }
                    #endif
                    applyPCLink()
                    // 화면이 먼저 뜨도록 오디오 세션은 잠깐 뒤에 시작
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        keepAlive.setEnabled(keepAliveOn)
                    }
                }
                .onChange(of: keepAliveOn) { keepAlive.setEnabled($0) }
                .onChange(of: pcMode) { _ in applyPCLink() }
                .onChange(of: beta) { _ in applyPCLink() }
                // pptbridge://present : EvenPptNotes 에서 파일을 열면 이 앱의 발표 화면으로
                .onOpenURL { url in
                    showSettings = false
                    // 파일 앱·공유 시트에서 "EvenPptBridge로 열기"
                    if url.isFileURL {
                        tab = "present"
                        presenter.open(url: url)
                        return
                    }
                    if url.host == "present" { tab = "present" }
                    presenter.note(L("EvenPptNotes에서 열림: %@", url.absoluteString))
                    presenter.start()
                }
                .onChange(of: phase) { p in
                    if p == .active {
                        if beta { relay.ensureListening() }
                        presenter.start()
                        presenter.updateIdleTimer()
                    }
                    if p == .background && beta && !keepAliveOn {
                        relay.note(L("백그라운드 유지가 꺼져 있어 곧 중계가 멈춥니다"))
                    }
                }
        }
    }

    /// 탭이 하나뿐이면 탭 막대를 두지 않는다 (베타를 켜면 발표 · PC 연결 두 탭)
    @ViewBuilder private var root: some View {
        if beta {
            TabView(selection: $tab) {
                presentTab
                    .tabItem { Label("발표", systemImage: "play.rectangle") }
                    .tag("present")
                PCLinkView(relay: relay, pcMode: $pcMode, clicker: clicker, showSettings: $showSettings)
                    .tabItem { Label("PC 연결", systemImage: pcMode == "clicker" ? "cursorarrow.rays" : "cable.connector") }
                    .tag("relay")
            }
        } else {
            presentTab
        }
    }

    private var presentTab: some View {
        NavigationStack {
            PresenterView(p: presenter, showSettings: $showSettings)
                .navigationTitle("발표")
                .navigationBarTitleDisplayMode(.inline)
        }
    }

    /// PC 연결 기능은 베타를 켰을 때만 동작시킨다
    private func applyPCLink() {
        if beta {
            relay.ensureListening()
            clicker.setRunning(pcMode == "clicker")
        } else {
            clicker.setRunning(false)
            relay.stop()
            tab = "present"
        }
    }
}
