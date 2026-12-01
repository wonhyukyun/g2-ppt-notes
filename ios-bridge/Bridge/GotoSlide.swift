import SwiftUI

/// "번호로 이동" 버튼: 누르면 슬라이드 번호를 입력받아 바로 이동
struct GotoSlideButton: View {
    let total: Int
    let action: (Int) -> Void
    @State private var show = false
    @State private var text = ""

    var body: some View {
        Button { text = ""; show = true } label: {
            Label(L("번호로 이동"), systemImage: "number")
        }
        .buttonStyle(.bordered)
        .alert(L("슬라이드 번호로 이동"), isPresented: $show) {
            TextField(total > 0 ? "1–\(total)" : "1", text: $text)
                .keyboardType(.numberPad)
            Button(L("이동")) {
                if let n = Int(text.trimmingCharacters(in: .whitespaces)), n > 0 { action(total > 0 ? min(n, total) : n) }
            }
            Button(L("취소"), role: .cancel) {}
        } message: {
            Text(total > 0 ? L("1부터 %d까지", total) : L("이동할 슬라이드 번호"))
        }
    }
}
