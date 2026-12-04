import SwiftUI

/// 설정 (시트): 화면·백그라운드 유지, 베타 기능, 기록
struct SettingsView: View {
    @ObservedObject var presenter: Presenter
    @ObservedObject var relay: Relay
    @ObservedObject var keepAlive: KeepAlive
    @Binding var keepAliveOn: Bool
    @Binding var beta: Bool
    @Environment(\.dismiss) private var dismiss


    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "-"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle(L("화면 꺼지지 않음"),
                           isOn: Binding(get: { presenter.keepScreenOn || presenter.externalSize != nil },
                                         set: { presenter.keepScreenOn = $0 }))
                        .disabled(presenter.externalSize != nil)
                } header: {
                    Text("발표")
                } footer: {
                    Text("외장 모니터가 연결돼 있는 동안에는 이 설정과 상관없이 화면이 꺼지지 않습니다.")
                }

                Section {
                    Toggle(L("백그라운드에서 계속 실행"), isOn: $keepAliveOn)
                    HStack {
                        Text("무음 오디오")
                        Spacer()
                        Text(keepAlive.running ? L("재생 중") : L("꺼짐"))
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                } footer: {
                    Text("발표 중 Even 앱이 앞에 있으면 이 앱은 백그라운드로 갑니다. 켜 두면 무음 오디오로 앱이 멈추지 않게 합니다. 앱 전환기에서 이 앱을 위로 밀어 종료하면 연결도 끝납니다.")
                }

                Section {
                    Toggle(L("베타 기능 사용"), isOn: $beta)
                } header: {
                    Text("베타")
                } footer: {
                    Text("PC·Mac과 연결하는 ‘PC 연결’ 탭(USB 중계 · 클리커 모드)이 나타납니다. 베타 기능은 동작이 바뀔 수 있습니다.")
                }

                // 개발자 응원 팁 (앱 내 결제)
                TipSection()

                Section {
                    NavigationLink(L("기록")) { LogView(relay: relay) }
                    HStack {
                        Text("버전")
                        Spacer()
                        Text(version).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .navigationTitle("설정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("완료")) { dismiss() }
                }
            }
        }
    }
}

/// 문제 확인용 기록 (최근 것이 위)
struct LogView: View {
    @ObservedObject var relay: Relay

    var body: some View {
        List {
            if relay.log.isEmpty {
                Text("기록이 없습니다").foregroundStyle(.secondary)
            }
            ForEach(Array(relay.log.enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }
        .navigationTitle("기록")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                ShareLink(item: relay.log.joined(separator: "\n"))
                    .disabled(relay.log.isEmpty)
            }
        }
    }
}
