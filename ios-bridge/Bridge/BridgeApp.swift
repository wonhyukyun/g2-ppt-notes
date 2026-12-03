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
    @ObservedObject private var clicker = Clicker.shared
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            TabView(selection: $tab) {
                NavigationStack {
                    PresenterView(p: presenter).navigationTitle("발표").navigationBarTitleDisplayMode(.inline)
                }
                .tabItem { Label("발표", systemImage: "play.rectangle") }
                .tag("present")
                ContentView(relay: relay, keepAlive: keepAlive, keepAliveOn: $keepAliveOn, pcMode: $pcMode, clicker: clicker)
                    .tabItem { Label("PC 연결", systemImage: pcMode == "clicker" ? "cursorarrow.rays" : "cable.connector") }
                    .tag("relay")
            }
                // 블루투스 프레젠터(키보드처럼 동작)의 키를 받는다
                .background(PresenterKeyCatcher().frame(width: 0, height: 0))
                .preferredColorScheme(.dark)
                .onAppear {
                    keepAlive.onLog = { relay.note($0) }
                    presenter.onLog = { relay.note($0) }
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
                    #endif
                    clicker.onLog = { relay.note($0) }
                    clicker.setRunning(pcMode == "clicker")
                    relay.start()
                    // 화면이 먼저 뜨도록 오디오 세션은 잠깐 뒤에 시작
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        keepAlive.setEnabled(keepAliveOn)
                    }
                }
                .onChange(of: keepAliveOn) { keepAlive.setEnabled($0) }
                .onChange(of: pcMode) { clicker.setRunning($0 == "clicker") }
                // pptbridge://present : EvenPptNotes 에서 파일을 열면 이 앱의 발표 화면으로
                .onOpenURL { url in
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
                    if p == .active { relay.ensureListening(); presenter.start(); presenter.updateIdleTimer() }
                    if p == .background && !keepAliveOn {
                        relay.note(L("백그라운드 유지가 꺼져 있어 곧 중계가 멈춥니다"))
                    }
                }
        }
    }
}

struct ContentView: View {
    @ObservedObject var relay: Relay
    @ObservedObject var keepAlive: KeepAlive
    @Binding var keepAliveOn: Bool
    @Binding var pcMode: String
    @ObservedObject var clicker: Clicker
    @State private var copied = false

    private let pluginURL = "http://127.0.0.1:\(Relay.pluginPort)"

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 서버 모드: EvenPptNotes 플러그인 ↔ 노트북 서버 중계 / 클리커 모드: 이 폰이 PC·Mac 리모컨 + 공중 마우스
                Picker("", selection: $pcMode) {
                    Text("서버 모드").tag("server")
                    Text("클리커 모드").tag("clicker")
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 12).padding(.vertical, 8)
                if pcMode == "clicker" {
                    ClickerView(c: clicker)
                } else {
                    serverList
                }
            }
            .navigationTitle("PC 연결")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var serverList: some View {
            List {
                Section("상태") {
                    row("노트북 (USB)",
                        relay.laptopConnected ? "연결됨" : "기다리는 중",
                        relay.laptopConnected ? .green : .orange)
                    row("플러그인 연결", L("%d개", relay.activeTunnels), relay.activeTunnels > 0 ? .green : .secondary)
                    row("대기 중인 USB 연결", L("%d개", relay.idleUplinks), .secondary)
                    row("중계 포트", relay.listening ? "열림" : "닫힘", relay.listening ? .green : .red)
                }

                Section {
                    Toggle("백그라운드에서 계속 실행", isOn: $keepAliveOn)
                    row("무음 오디오", keepAlive.running ? "재생 중" : "꺼짐", keepAlive.running ? .green : .secondary)
                } header: {
                    Text("백그라운드 유지")
                } footer: {
                    Text("발표 중에는 Even 앱이 앞에 있어서 이 앱은 백그라운드로 갑니다. 켜 두면 무음 오디오로 앱이 멈추지 않게 합니다. 이 앱을 앱 전환기에서 위로 밀어 종료하면 중계도 멈춥니다.")
                }

                Section {
                    HStack {
                        Text(pluginURL).font(.system(.body, design: .monospaced))
                        Spacer()
                        Button(copied ? L("복사됨") : L("복사")) {
                            UIPasteboard.general.string = pluginURL
                            copied = true
                        }
                    }
                } header: {
                    Text("EvenPptNotes 플러그인 설정")
                } footer: {
                    Text("Even 앱의 EvenPptNotes → 설정 → 서버 주소에 위 주소를 넣고, 토큰은 노트북 서버 터미널에 표시된 값을 넣으세요.")
                }

                Section("사용 순서") {
                    Label("이 앱을 한 번 열어 둡니다", systemImage: "1.circle")
                    Label("노트북에 iPhone을 USB로 연결합니다 (처음엔 ‘이 컴퓨터 신뢰’)", systemImage: "2.circle")
                    Label("노트북에서 서버를 실행합니다", systemImage: "3.circle")
                    Label("Even 앱에서 EvenPptNotes를 엽니다", systemImage: "4.circle")
                }

                Section("기록") {
                    if relay.log.isEmpty { Text("-").foregroundStyle(.secondary) }
                    ForEach(Array(relay.log.enumerated()), id: \.offset) { _, line in
                        Text(line).font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary)
                    }
                }
            }
    }

    private func row(_ title: String, _ value: String, _ color: Color) -> some View {
        HStack {
            Text(L(title))
            Spacer()
            Text(L(value)).foregroundStyle(color)
        }
    }
}
