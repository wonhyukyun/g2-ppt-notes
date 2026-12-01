import SwiftUI

/// 클리커 모드 화면: 이전·다음, 공중 마우스(누르고 있는 동안), 트랙패드, 클릭
struct ClickerView: View {
    @ObservedObject var c: Clicker
    @ObservedObject var p = Presenter.shared // 안경 노트 쪽수 (노트가 2쪽 이상일 때 넘기기 버튼)
    @State private var lastDrag: CGSize = .zero

    var body: some View {
        VStack(spacing: 10) {
            // 연결 상태
            HStack(spacing: 6) {
                pill(c.usbPeer.map { L("USB · %@", $0) } ?? L("USB 없음"), c.usbPeer != nil)
                pill(c.bleConnected ? L("블루투스 연결") : L("블루투스 대기"), c.bleConnected)
                Spacer()
            }
            if !c.connected {
                Text(L("PC·Mac에서 EvenPptClicker 앱을 실행하세요. USB 케이블로 연결하거나, 블루투스로 자동 연결됩니다."))
                    .font(.footnote).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !c.bleState.isEmpty {
                Text(c.bleState).font(.footnote).foregroundStyle(.orange).frame(maxWidth: .infinity, alignment: .leading)
            }

            // 트랙패드: 끌면 커서 이동, 탭하면 클릭
            ZStack {
                RoundedRectangle(cornerRadius: 16).fill(Color.white.opacity(0.06))
                RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.12))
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

            // 공중 마우스 + 클릭
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14).fill(c.airActive ? Color.blue.opacity(0.55) : Color.blue.opacity(0.22))
                    VStack(spacing: 2) {
                        Image(systemName: "dot.radiowaves.forward").font(.title3)
                        Text(c.airActive ? L("움직이는 중…") : L("공중 마우스 (누르고 있기)")).font(.subheadline.bold())
                    }
                }
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in c.setAir(true) }
                        .onEnded { _ in c.setAir(false) }
                )
                Button { c.click() } label: {
                    Text(L("클릭")).font(.headline).frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .buttonStyle(.plain)
                .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
                .frame(width: 90)
            }
            .frame(height: 70)

            HStack {
                Image(systemName: "tortoise").foregroundStyle(.secondary)
                Slider(value: $c.sensitivity, in: 0.3...3)
                Image(systemName: "hare").foregroundStyle(.secondary)
                Button { c.blank() } label: { Image(systemName: "rectangle.slash") }
                    .buttonStyle(.bordered)
                    .accessibilityLabel(L("화면 가리기"))
            }

            HStack {
                Spacer()
                GotoSlideButton(total: p.slideTotal) { c.goto($0) }
            }

            Toggle(isOn: $c.syncPresentation) {
                Label(L("발표 슬라이드·안경 노트도 같이 넘기기"), systemImage: "rectangle.on.rectangle").font(.subheadline)
            }
            .tint(.green)

            // 안경 노트 넘기기: 지금 슬라이드의 노트가 2쪽 이상일 때만
            if p.canNoteUp || p.canNoteDown {
                HStack(spacing: 8) {
                    noteButton(L("▲ 노트"), enabled: p.canNoteUp) { p.perform(.noteUp) }
                    Text(p.noteInfo).font(.caption.monospacedDigit()).foregroundStyle(.secondary).fixedSize()
                    noteButton(L("노트 ▼"), enabled: p.canNoteDown) { p.perform(.noteDown) }
                }
                .frame(height: 48)
            }

            // 이전 · 다음
            HStack(spacing: 8) {
                big(L("◀ 이전"), primary: false) { c.prev() }.frame(width: 120)
                big(L("다음 ▶"), primary: true) { c.next() }
            }
            .frame(height: 96)
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    private func noteButton(_ t: String, enabled: Bool, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Text(t).font(.headline).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.plain)
        .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
        .opacity(enabled ? 1 : 0.35)
        .disabled(!enabled)
    }

    private func pill(_ s: String, _ ok: Bool) -> some View {
        Text(s).font(.caption)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .foregroundStyle(ok ? .green : .secondary)
            .overlay(Capsule().stroke(ok ? Color.green.opacity(0.5) : Color.secondary.opacity(0.4)))
    }

    private func big(_ t: String, primary: Bool, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Text(t).font(primary ? .title2.bold() : .title3).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.plain)
        .background(primary ? Color.green.opacity(0.28) : Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
    }
}
