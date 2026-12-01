import SwiftUI
import UIKit

/// 아이폰에 블루투스로 연결한 프레젠터(리모컨) 지원.
/// 프레젠터는 블루투스 키보드처럼 PageDown/PageUp · 방향키 · B 등을 보낸다.
/// 이 앱이 앞에 있을 때 그 키를 받아서:
/// - 클리커 모드로 PC·Mac에 붙어 있으면 → PC로 (다음·이전·화면 가리기)
/// - 아니면 → 발표 화면(모니터 슬라이드·안경 노트)을 넘긴다
enum PresenterKey {
    case next, prev, blank

    static func handle(_ k: PresenterKey) {
        let c = Clicker.shared
        if c.running && c.connected {
            switch k {
            case .next: c.next()
            case .prev: c.prev()
            case .blank: c.blank()
            }
        } else {
            switch k {
            case .next: Presenter.shared.perform(.next)
            case .prev: Presenter.shared.perform(.prev)
            case .blank: break
            }
        }
    }
}

/// 화면에 보이지 않는 키 받이: 첫 응답자(first responder)가 되어 하드웨어 키를 받는다
struct PresenterKeyCatcher: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> KeyVC { KeyVC() }
    func updateUIViewController(_ vc: KeyVC, context: Context) {}

    final class KeyVC: UIViewController {
        override var canBecomeFirstResponder: Bool { true }

        /// iOS 27부터는 외장 모니터 장면을 받으려면 "scene accessory"를 등록해야 한다.
        /// (Info.plist 선언만으로는 장면이 오지 않고 화면이 미러링만 됨) 이 뷰 컨트롤러는 앱 내내 살아 있으므로 여기서 등록한다.
        private var externalAccessory: AnyObject?

        override func viewDidLoad() {
            super.viewDidLoad()
            if #available(iOS 27.0, *) {
                let config = UISceneConfiguration(name: "External Display", sessionRole: .windowExternalDisplayNonInteractive)
                config.delegateClass = ExternalSceneDelegate.self
                let reg = registerSceneAccessory(.externalNonInteractive(sceneConfiguration: config))
                reg.isEnabled = true
                externalAccessory = reg
                FileLog.write("registered external display scene accessory (available=\(reg.isAvailable))")
            }
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            becomeFirstResponder()
        }

        override var keyCommands: [UIKeyCommand]? {
            let next: [String] = [UIKeyCommand.inputPageDown, UIKeyCommand.inputRightArrow, UIKeyCommand.inputDownArrow, " ", "\r", "n"]
            let prev: [String] = [UIKeyCommand.inputPageUp, UIKeyCommand.inputLeftArrow, UIKeyCommand.inputUpArrow, "p"]
            let blank: [String] = ["b", "."]
            func cmds(_ keys: [String], _ sel: Selector) -> [UIKeyCommand] {
                keys.map {
                    let c = UIKeyCommand(input: $0, modifierFlags: [], action: sel)
                    c.wantsPriorityOverSystemBehavior = true
                    return c
                }
            }
            return cmds(next, #selector(onNext)) + cmds(prev, #selector(onPrev)) + cmds(blank, #selector(onBlank))
        }

        @objc private func onNext() { PresenterKey.handle(.next) }
        @objc private func onPrev() { PresenterKey.handle(.prev) }
        @objc private func onBlank() { PresenterKey.handle(.blank) }
    }
}
