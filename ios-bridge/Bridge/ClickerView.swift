import SwiftUI
import UIKit

/// 클리커 모드 화면: 이전·다음, 공중 마우스(누르고 있는 동안), 트랙패드, 클릭
struct ClickerView: View {
    @ObservedObject var c: Clicker
    @ObservedObject var p = Presenter.shared // 안경 노트 쪽수 (노트가 2쪽 이상일 때 넘기기 버튼)
    @State private var lastDrag: CGSize = .zero

    var body: some View {
        VStack(spacing: 12) {
            // 연결 상태
            HStack(spacing: 8) {
                StatusChip(text: c.usbPeer.map { L("USB · %@", $0) } ?? L("USB 없음"),
                           systemImage: "cable.connector", on: c.usbPeer != nil)
                StatusChip(text: c.bleConnected ? L("블루투스 연결") : L("블루투스 대기"),
                           systemImage: "antenna.radiowaves.left.and.right", on: c.bleConnected)
                Spacer(minLength: 0)
            }
            if !c.connected {
                Text(L("PC·Mac에서 EvenPptClicker 앱을 실행하세요. USB 케이블로 연결하거나, 블루투스로 자동 연결됩니다."))
                    .font(.footnote).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !c.bleState.isEmpty {
                Label(c.bleState, systemImage: "exclamationmark.triangle")
                    .font(.footnote).foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            // 트랙패드: 끌면 커서 이동, 탭하면 클릭
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(.secondarySystemBackground))
                Text(L("트랙패드 · 끌어서 이동 · 탭 = 클릭")).font(.caption).foregroundStyle(.secondary)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        let d = CGSize(width: g.translation.width - lastDrag.width, height: g.translation.height - lastDrag.height)
                        lastDrag = g.translation
                        c.move(dx: d.width * 2.2, dy: d.height * 2.2)
                    }
                    .onEnded { g in
                        // 거의 움직이지 않았으면 탭 = 클릭
                        if abs(g.translation.width) < 6 && abs(g.translation.height) < 6 { c.click() }
                        lastDrag = .zero
                    }
            )
            .accessibilityElement()
            .accessibilityLabel(L("트랙패드"))
            .accessibilityAddTraits(.allowsDirectInteraction)

            // 공중 마우스 + 클릭
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.blue.opacity(c.airActive ? 0.45 : 0.18))
                    Label(c.airActive ? L("움직이는 중…") : L("공중 마우스 (누르고 있기)"),
                          systemImage: "dot.radiowaves.forward")
                        .font(.subheadline.bold())
                        .foregroundStyle(.primary)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in c.setAir(true) }
                        .onEnded { _ in c.setAir(false) }
                )
                .accessibilityElement()
                .accessibilityLabel(L("공중 마우스 (누르고 있기)"))
                .accessibilityAddTraits(.allowsDirectInteraction)

                Button { c.click() } label: {
                    Text(L("클릭")).font(.headline).frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle(radius: 14))
                .frame(width: 96)
            }
            .frame(height: 64)

            // 공중 마우스 감도
            HStack(spacing: 10) {
                Image(systemName: "tortoise").foregroundStyle(.secondary).accessibilityHidden(true)
                Slider(value: $c.sensitivity, in: 0.3...3)
                    .accessibilityLabel(L("공중 마우스 감도"))
                Image(systemName: "hare").foregroundStyle(.secondary).accessibilityHidden(true)
            }

            HStack(spacing: 12) {
                Button { c.blank() } label: {
                    Label(L("화면 가리기"), systemImage: "rectangle.slash").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                GotoSlideButton(total: p.slideTotal) { c.goto($0) }
            }

            Toggle(isOn: $c.syncPresentation) {
                Text(L("발표 슬라이드·안경 노트도 같이 넘기기")).font(.subheadline)
            }

            // 안경 노트 넘기기: 지금 슬라이드의 노트가 2쪽 이상일 때만
            if p.canNoteUp || p.canNoteDown {
                HStack(spacing: 12) {
                    Button { p.perform(.noteUp) } label: {
                        Label(L("노트"), systemImage: "chevron.up").frame(maxWidth: .infinity)
                    }
                    .disabled(!p.canNoteUp)
                    .accessibilityLabel(L("노트 이전 쪽"))
                    Text(p.noteInfo).font(.caption.monospacedDigit()).foregroundStyle(.secondary).fixedSize()
                    Button { p.perform(.noteDown) } label: {
                        Label(L("노트"), systemImage: "chevron.down").frame(maxWidth: .infinity)
                    }
                    .disabled(!p.canNoteDown)
                    .accessibilityLabel(L("노트 다음 쪽"))
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }

            SlideButtons(prev: { c.prev() }, next: { c.next() })
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
}
