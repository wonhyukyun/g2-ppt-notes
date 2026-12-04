import StoreKit
import SwiftUI
import UIKit

/// 개발자 응원 팁 (앱 내 결제, 소모품). 팁은 기능을 열지 않는다.
///
/// - 상품은 App Store Connect 에 같은 ID 로 만들어 둬야 한다 (소모품, 가격 1,100 · 3,300 · 5,500원).
/// - Xcode 에서 실행하면 `ios-bridge/Tips.storekit` 로 App Store Connect 없이 시험할 수 있다.
@MainActor
final class TipJar: ObservableObject {
    static let shared = TipJar()

    struct Tip: Identifiable {
        let id: String
        let emoji: String
        let name: String // L() 키
    }

    static let tips = [
        Tip(id: "com.aikamisama.g2pptbridge.tip.coffee", emoji: "☕", name: "커피 한 잔"),
        Tip(id: "com.aikamisama.g2pptbridge.tip.cake", emoji: "🍰", name: "케이크 한 조각"),
        Tip(id: "com.aikamisama.g2pptbridge.tip.lunch", emoji: "🍱", name: "도시락"),
    ]

    @Published private(set) var products: [String: Product] = [:]
    @Published private(set) var loading = false
    /// 지금 결제 중인 상품 ID
    @Published private(set) var purchasing: String?
    @Published var thanks = false
    @Published var error: String?

    private var updates: Task<Void, Never>?

    /// 앱 시작 때 한 번: 앱 밖에서 끝난 결제(승인 요청 등)도 마무리한다
    func start() {
        guard updates == nil else { return }
        updates = Task.detached {
            for await result in Transaction.updates {
                if case .verified(let t) = result { await t.finish() }
            }
        }
    }

    func load() async {
        guard products.isEmpty, !loading else { return }
        loading = true
        defer { loading = false }
        do {
            let list = try await Product.products(for: Self.tips.map(\.id))
            products = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
        } catch {
            products = [:]
        }
    }

    func buy(_ product: Product) async {
        guard purchasing == nil else { return }
        purchasing = product.id
        defer { purchasing = nil }
        do {
            switch try await product.purchase() {
            case .success(.verified(let t)):
                await t.finish()
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                thanks = true
            case .success(.unverified):
                error = L("결제를 확인하지 못했습니다. 잠시 뒤 다시 시도해 주세요.")
            case .pending, .userCancelled:
                break // 승인 대기(자녀 보호 등) · 취소: 아무것도 하지 않는다
            @unknown default:
                break
            }
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// 설정 화면의 팁 칸
struct TipSection: View {
    @ObservedObject var jar = TipJar.shared

    var body: some View {
        Section {
            // 상품을 못 불러오면 살 수 없는 줄을 늘어놓지 않고 안내만 보인다
            ForEach(jar.loading || !jar.products.isEmpty ? TipJar.tips : []) { tip in
                HStack(spacing: 12) {
                    Text(tip.emoji).font(.title2).accessibilityHidden(true)
                    Text(L(tip.name))
                    Spacer()
                    if jar.purchasing == tip.id {
                        ProgressView()
                    } else if let p = jar.products[tip.id] {
                        Button(p.displayPrice) { Task { await jar.buy(p) } }
                            .buttonStyle(.bordered)
                            .disabled(jar.purchasing != nil)
                            .accessibilityLabel(L("%@ 팁 보내기, %@", L(tip.name), p.displayPrice))
                    } else if jar.loading {
                        ProgressView()
                    }
                }
            }
            if !jar.loading && jar.products.isEmpty {
                Text("지금은 팁을 불러올 수 없습니다.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("개발자 응원하기")
        } footer: {
            Text("이 앱은 무료입니다. 팁은 기능을 열지 않으며, 앱을 계속 만드는 데 쓰입니다.")
        }
        .task { await jar.load() }
        .alert(L("고맙습니다!"), isPresented: $jar.thanks) {
            Button(L("확인"), role: .cancel) {}
        } message: {
            Text("보내 주신 팁은 앱을 계속 만드는 데 큰 힘이 됩니다.")
        }
        .alert(L("결제하지 못했습니다"), isPresented: Binding(get: { jar.error != nil }, set: { if !$0 { jar.error = nil } })) {
            Button(L("확인"), role: .cancel) {}
        } message: {
            Text(jar.error ?? "")
        }
    }
}
