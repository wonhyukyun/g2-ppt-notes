import SwiftUI
import UIKit
import UniformTypeIdentifiers

extension UTType {
    static let pptx = UTType("org.openxmlformats.presentationml.presentation") ?? UTType(filenameExtension: "pptx")!
}

/// 폰 화면: 넘기기 버튼과 노트 (슬라이드 전체화면은 모니터에만)
struct PresenterView: View {
    @ObservedObject var p: Presenter
    @Binding var showSettings: Bool
    @State private var picking = false

    var body: some View {
        Group {
            if p.pageCount == 0 { emptyState } else { deck }
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button { showSettings = true } label: { Label(L("설정"), systemImage: "gearshape") }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { picking = true } label: { Label(L("파일 열기"), systemImage: "folder") }
            }
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.pdf, .pptx]) { r in
            if case let .success(url) = r { p.open(url: url) }
        }
    }

    // MARK: - 발표 파일이 없을 때

    private var emptyState: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "rectangle.on.rectangle")
                .font(.system(size: 52))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(p.receiving ? L("EvenPptNotes에서 PDF 받는 중…") : L("발표 파일이 없습니다"))
                .font(.title2.bold())
                .multilineTextAlignment(.center)
            Text(L(".pptx(슬라이드 노트) 또는 .pdf를 여세요. Even G2 없이도 이 앱에서 노트를 보며 발표할 수 있습니다. Even 앱의 EvenPptNotes에서 연 파일은 자동으로 받아 옵니다."))
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if p.receiving {
                ProgressView()
            } else {
                Button { picking = true } label: {
                    Label(L("파일 열기"), systemImage: "folder").frame(maxWidth: 260)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            Spacer()
            statusRow
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
    }

    // MARK: - 발표 중

    private var deck: some View {
        VStack(spacing: 12) {
            statusRow

            // 현재 / 다음 슬라이드
            HStack(alignment: .top, spacing: 8) {
                slide(p.previewImage, title: p.title)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(L("지금 슬라이드"))
                // 다음 슬라이드 그림이 있을 때만 (노트만 있는 발표에서는 빈 칸을 두지 않는다)
                if p.nextImage != nil || p.rendering {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("다음").font(.caption2).foregroundStyle(.secondary)
                        slide(p.nextImage, title: "")
                            .accessibilityLabel(L("다음 슬라이드"))
                    }
                    .frame(width: 110)
                }
            }

            HStack(spacing: 8) {
                Text(p.slideLabel).font(.headline.monospacedDigit())
                Text(p.title).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                Spacer(minLength: 0)
                if !p.noteInfo.isEmpty {
                    Text(p.noteInfo).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                GotoSlideButton(total: p.slideTotal) { p.goto($0) }.labelStyle(.iconOnly)
            }

            // 노트 (플러그인이 있으면 지금 안경에 떠 있는 페이지, 없으면 이 앱에서 연 .pptx 의 노트)
            ScrollView {
                Text(p.notes.isEmpty ? notesPlaceholder : p.notes)
                    .font(.body)
                    .foregroundStyle(p.notes.isEmpty ? .secondary : .primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            // 안경 노트 넘기기: 지금 슬라이드의 노트가 2쪽 이상일 때만
            if p.canNoteUp || p.canNoteDown {
                HStack(spacing: 12) {
                    Button { tap(); p.perform(.noteUp) } label: {
                        Label(L("노트"), systemImage: "chevron.up").frame(maxWidth: .infinity)
                    }
                    .disabled(!p.canNoteUp)
                    .accessibilityLabel(L("노트 이전 쪽"))
                    Button { tap(); p.perform(.noteDown) } label: {
                        Label(L("노트"), systemImage: "chevron.down").frame(maxWidth: .infinity)
                    }
                    .disabled(!p.canNoteDown)
                    .accessibilityLabel(L("노트 다음 쪽"))
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }

            SlideButtons(prev: { p.perform(.prev) }, next: { p.perform(.next) })
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private var notesPlaceholder: String {
        p.pluginConnected || !p.deck.isEmpty
            ? L("(노트 없음)")
            : L("Even 앱에서 EvenPptNotes를 열거나 .pptx 파일을 열면 노트가 여기에 나옵니다")
    }

    private var statusRow: some View {
        HStack(spacing: 8) {
            StatusChip(text: p.externalSize.map { L("모니터 %d×%d", Int($0.width), Int($0.height)) } ?? L("모니터 없음"),
                       systemImage: "display", on: p.externalSize != nil)
            StatusChip(text: p.pluginConnected ? L("안경 노트 연결") : L("안경 노트 없음"),
                       systemImage: "eyeglasses", on: p.pluginConnected)
            Spacer(minLength: 0)
        }
    }

    private func slide(_ img: UIImage?, title: String) -> some View {
        ZStack {
            // 그림이 있으면 검은 바탕(레터박스), 없으면 시스템 배경색 위에 제목만
            if img != nil { Color.black } else { Color(.secondarySystemBackground) }
            if let img {
                Image(uiImage: img).resizable().scaledToFit()
            } else if p.rendering {
                ProgressView()
            } else if !title.isEmpty {
                Text(title).font(.headline)
                    .multilineTextAlignment(.center).padding(8).minimumScaleFactor(0.5)
            }
        }
        .aspectRatio(16 / 9, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .accessibilityElement(children: .ignore)
    }

    private func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
}

/// 연결 상태 표시: 색만으로 구분하지 않도록 아이콘과 글자를 함께 쓴다
struct StatusChip: View {
    let text: String
    let systemImage: String
    let on: Bool

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: systemImage).foregroundStyle(on ? Color.green : Color.secondary)
            Text(text).foregroundStyle(on ? Color.primary : Color.secondary)
        }
        .font(.caption)
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Color(.secondarySystemBackground), in: Capsule())
        .accessibilityElement(children: .combine)
    }
}

/// 이전 · 다음: 보지 않고도 누를 수 있게 크게. [다음]이 주 동작
struct SlideButtons: View {
    let prev: () -> Void
    let next: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                prev()
            } label: {
                Label(L("이전"), systemImage: "chevron.left")
                    .font(.title3)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .buttonStyle(.bordered)
            .frame(width: 132)

            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                next()
            } label: {
                HStack(spacing: 6) {
                    Text(L("다음"))
                    Image(systemName: "chevron.right")
                }
                .font(.title2.bold())
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
        .buttonBorderShape(.roundedRectangle(radius: 14))
        .frame(height: 88)
    }
}
