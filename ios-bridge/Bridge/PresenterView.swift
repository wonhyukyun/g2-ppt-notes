import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    static let pptx = UTType("org.openxmlformats.presentationml.presentation") ?? UTType(filenameExtension: "pptx")!
}

/// 폰 화면: 넘기기 버튼과 노트 (슬라이드 전체화면은 모니터에만)
struct PresenterView: View {
    @ObservedObject var p: Presenter
    @State private var picking = false

    var body: some View {
        VStack(spacing: 10) {
            // 상태
            HStack(spacing: 6) {
                pill(p.externalSize.map { L("모니터 %d×%d", Int($0.width), Int($0.height)) } ?? L("모니터 없음"), p.externalSize != nil)
                pill(p.pluginConnected ? L("안경 노트 연결") : L("안경 노트 없음"), p.pluginConnected)
                Spacer()
                Button { picking = true } label: { Label(L("열기"), systemImage: "folder") }
                    .buttonStyle(.bordered)
            }

            Toggle(isOn: Binding(get: { p.keepScreenOn || p.externalSize != nil }, set: { p.keepScreenOn = $0 })) {
                Label(p.externalSize != nil ? L("화면 꺼지지 않음 (모니터 연결 중엔 항상)") : L("화면 꺼지지 않음"),
                      systemImage: "sun.max")
                    .font(.subheadline)
            }
            .disabled(p.externalSize != nil)
            .tint(.green)

            if p.pageCount == 0 {
                Spacer()
                VStack(spacing: 10) {
                    Image(systemName: "rectangle.on.rectangle").font(.system(size: 44)).foregroundStyle(.secondary)
                    Text(p.receiving ? L("EvenPptNotes에서 PDF 받는 중…") : L("발표 파일이 없습니다")).font(.headline)
                    Text(L("위의 열기 버튼으로 .pptx(슬라이드 노트) 또는 .pdf를 고르세요. Even G2 없이도 이 앱에서 노트를 보며 발표할 수 있습니다. Even 앱의 EvenPptNotes에서 연 파일은 자동으로 받아 옵니다."))
                        .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                .padding()
                Spacer()
            } else {
                // 현재 / 다음 슬라이드
                HStack(alignment: .top, spacing: 8) {
                    slide(p.previewImage, title: p.title).frame(maxWidth: .infinity)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("다음").font(.caption2).foregroundStyle(.secondary)
                        slide(p.nextImage, title: "").opacity(0.85)
                    }
                    .frame(width: 110)
                }
                HStack {
                    Text(p.slideLabel).font(.headline.monospacedDigit())
                    Text(p.title).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                    Spacer()
                    if !p.noteInfo.isEmpty { Text(p.noteInfo).font(.caption.monospacedDigit()).foregroundStyle(.secondary) }
                    GotoSlideButton(total: p.slideTotal) { p.goto($0) }.labelStyle(.iconOnly)
                }

                // 노트 (플러그인이 보내 준 지금 안경에 떠 있는 페이지)
                ScrollView {
                    Text(p.notes.isEmpty ? (p.pluginConnected || !p.deck.isEmpty ? L("(노트 없음)") : L("Even 앱에서 EvenPptNotes를 열거나, 위의 열기 버튼으로 .pptx를 고르면 노트가 여기에 나옵니다")) : p.notes)
                        .font(.body)
                        .foregroundStyle(p.notes.isEmpty ? .secondary : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                }
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))

                // 넘기기
                HStack(spacing: 8) {
                    bigButton("▲ 노트", enabled: p.canNoteUp) { p.perform(.noteUp) }
                    bigButton("노트 ▼", enabled: p.canNoteDown) { p.perform(.noteDown) }
                }
                .frame(height: 50)
                HStack(spacing: 8) {
                    bigButton("◀ 이전", enabled: true) { p.perform(.prev) }
                        .frame(width: 120)
                    bigButton("다음 ▶", enabled: true, primary: true) { p.perform(.next) }
                }
                .frame(height: 96)
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .fileImporter(isPresented: $picking, allowedContentTypes: [.pdf, .pptx]) { r in
            if case let .success(url) = r { p.open(url: url) }
        }
    }

    private func slide(_ img: UIImage?, title: String) -> some View {
        ZStack {
            Color.black
            if let img {
                Image(uiImage: img).resizable().scaledToFit()
            } else if p.rendering {
                ProgressView()
            } else if !title.isEmpty {
                // 슬라이드 그림이 없으면 제목만
                Text(title).font(.headline).multilineTextAlignment(.center).padding(8).minimumScaleFactor(0.5)
            }
        }
        .aspectRatio(16 / 9, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private func pill(_ s: String, _ ok: Bool) -> some View {
        Text(s).font(.caption)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .foregroundStyle(ok ? .green : .secondary)
            .overlay(Capsule().stroke(ok ? Color.green.opacity(0.5) : Color.secondary.opacity(0.4)))
    }

    private func bigButton(_ title: String, enabled: Bool, primary: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(L(title)).font(primary ? .title2.bold() : .title3)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.plain)
        .background(primary ? Color.green.opacity(0.28) : Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
        .opacity(enabled ? 1 : 0.35)
        .disabled(!enabled)
    }
}
