import SwiftUI
import UIKit

/// PC 연결 탭 (베타): 서버 모드 = EvenPptNotes 플러그인 ↔ 노트북 서버 USB 중계,
/// 클리커 모드 = 이 폰이 PC·Mac 리모컨 + 공중 마우스
struct PCLinkView: View {
    @ObservedObject var relay: Relay
    @Binding var pcMode: String
    @ObservedObject var clicker: Clicker
    @Binding var showSettings: Bool
    @State private var copied = false

    private let pluginURL = "http://127.0.0.1:\(Relay.pluginPort)"

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker(L("모드"), selection: $pcMode) {
                    Text("서버 모드").tag("server")
                    Text("클리커 모드").tag("clicker")
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16).padding(.vertical, 8)
                if pcMode == "clicker" {
                    ClickerView(c: clicker)
                } else {
                    serverList
                }
            }
            .navigationTitle("PC 연결")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button { showSettings = true } label: { Label(L("설정"), systemImage: "gearshape") }
                }
            }
        }
    }

    private var serverList: some View {
        List {
            Section {
                row("노트북 (USB)",
                    relay.laptopConnected ? "연결됨" : "기다리는 중",
                    relay.laptopConnected ? .green : .orange)
                row("플러그인 연결", L("%d개", relay.activeTunnels), relay.activeTunnels > 0 ? .green : .secondary)
                row("대기 중인 USB 연결", L("%d개", relay.idleUplinks), .secondary)
                row("중계 포트", relay.listening ? "열림" : "닫힘", relay.listening ? .green : .red)
            } header: {
                Text("상태")
            } footer: {
                Text("PC 연결은 베타 기능입니다. 발표 중에는 설정의 ‘백그라운드에서 계속 실행’을 켜 두세요.")
            }

            Section {
                HStack {
                    Text(pluginURL).font(.system(.body, design: .monospaced))
                        .textSelection(.enabled)
                    Spacer()
                    Button(copied ? L("복사됨") : L("복사")) {
                        UIPasteboard.general.string = pluginURL
                        copied = true
                    }
                    .buttonStyle(.bordered)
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
        }
        .listStyle(.insetGrouped)
    }

    private func row(_ title: String, _ value: String, _ color: Color) -> some View {
        HStack {
            Text(L(title))
            Spacer()
            Text(L(value)).foregroundStyle(color)
        }
        .accessibilityElement(children: .combine)
    }
}
