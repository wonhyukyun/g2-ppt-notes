import SwiftUI

/// 메뉴 막대 앱: 아이콘을 누르면 연결 상태와 권한 안내가 보인다
@main
struct EvenPptClickerApp: App {
    @ObservedObject private var core = ClickerCore.shared

    init() { ClickerCore.shared.start() }

    var body: some Scene {
        MenuBarExtra {
            StatusView(core: core)
        } label: {
            Image(systemName: core.usbDevice != nil || core.bleDevice != nil ? "cursorarrow.rays" : "cursorarrow")
        }
        .menuBarExtraStyle(.window)
    }
}

struct StatusView: View {
    @ObservedObject var core: ClickerCore

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("EvenPptClicker").font(.headline)
            row("cable.connector", L("USB"), core.usbDevice.map { L("연결됨 · %@", String($0.suffix(6))) } ?? L("없음"), core.usbDevice != nil)
            row("dot.radiowaves.left.and.right", L("블루투스"), core.bleDevice.map { L("연결됨 · %@", $0) } ?? (core.bleStatus.isEmpty ? L("없음") : core.bleStatus), core.bleDevice != nil)
            if !core.lastEvent.isEmpty {
                Text(L("마지막 입력: %@", core.lastEvent)).font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            if core.trusted {
                Label(L("손쉬운 사용 권한 있음"), systemImage: "checkmark.seal").foregroundStyle(.green).font(.callout)
            } else {
                Text(L("키 입력과 커서 이동을 하려면 손쉬운 사용 권한이 필요합니다.")).font(.callout)
                Button(L("손쉬운 사용 권한 열기")) { core.askAccessibility() }
            }
            Text(L("iPhone의 EvenPptBridge → PC 연결 탭 → 클리커 모드를 켜세요. USB 케이블을 꽂거나, 블루투스로 자동 연결됩니다."))
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Divider()
            Button(L("종료")) { NSApp.terminate(nil) }
        }
        .padding(14)
        .frame(width: 300)
    }

    private func row(_ icon: String, _ title: String, _ value: String, _ ok: Bool) -> some View {
        HStack {
            Image(systemName: icon).frame(width: 18)
            Text(title)
            Spacer()
            Text(value).foregroundStyle(ok ? .green : .secondary).lineLimit(1)
        }
    }
}
