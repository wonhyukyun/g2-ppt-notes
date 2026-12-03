import SwiftUI
import UIKit

/// 외장 모니터가 연결되면 iOS가 미러링 대신 이 장면(scene)을 모니터에 띄운다.
final class AppDelegate: NSObject, UIApplicationDelegate {
    /// 워치가 메시지로 이 앱을 백그라운드에서 깨울 때는 화면(onAppear)이 안 뜨므로 여기서 워치 연결을 연다
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        WatchLink.shared.start()
        return true
    }

    func application(_ application: UIApplication,
                     configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        FileLog.write("configurationForConnecting role=\(session.role.rawValue)")
        if session.role == .windowExternalDisplayNonInteractive {
            let c = UISceneConfiguration(name: "External Display", sessionRole: session.role)
            c.delegateClass = ExternalSceneDelegate.self
            return c
        }
        return UISceneConfiguration(name: "Default Configuration", sessionRole: session.role)
    }
}

final class ExternalSceneDelegate: NSObject, UIWindowSceneDelegate {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        FileLog.write("ExternalSceneDelegate willConnect role=\(session.role.rawValue)")
        ExternalDisplay.shared.attach(scene)
    }
    func sceneDidDisconnect(_ scene: UIScene) { ExternalDisplay.shared.detach(scene) }
}

/// SwiftUI 앱에서는 위 delegate 가 불리지 않을 때가 있어서, 장면 연결 알림을 직접 보고 모니터 장면에 창을 붙인다
final class ExternalDisplay {
    static let shared = ExternalDisplay()
    private var windows: [ObjectIdentifier: UIWindow] = [:]

    func start() {
        let nc = NotificationCenter.default
        for name in [UIScene.willConnectNotification, UIScene.didActivateNotification, UIScene.willEnterForegroundNotification] {
            nc.addObserver(forName: name, object: nil, queue: .main) { [weak self] n in
                if let sc = n.object as? UIScene {
                    FileLog.write("\(name.rawValue) role=\(sc.session.role.rawValue) state=\(sc.activationState.rawValue) delegate=\(String(describing: sc.delegate.map { type(of: $0) }))")
                    self?.attach(sc)
                }
            }
        }
        nc.addObserver(forName: UIScene.didDisconnectNotification, object: nil, queue: .main) { [weak self] n in
            if let sc = n.object as? UIScene { self?.detach(sc) }
        }
        // 모니터 해상도가 연결 직후 바뀌는 경우(처음엔 임시 크기로 연결됨)
        nc.addObserver(forName: UIScreen.modeDidChangeNotification, object: nil, queue: .main) { [weak self] _ in self?.relayout() }
        // 화면(UIScreen) 연결 알림도 기록 (장면 없이 미러링만 되는 경우 확인용)
        nc.addObserver(forName: UIScreen.didConnectNotification, object: nil, queue: .main) { n in
            let s = n.object as? UIScreen
            FileLog.write("UIScreen.didConnect bounds=\(s?.bounds ?? .zero) mirrored=\(String(describing: s?.mirrored)) scenes=\(UIApplication.shared.connectedScenes.map { $0.session.role.rawValue })")
        }
        nc.addObserver(forName: UIScreen.didDisconnectNotification, object: nil, queue: .main) { _ in FileLog.write("UIScreen.didDisconnect") }
        // 화면 수가 바뀌는지 2초마다 확인해 기록 (알림이 안 오는 경우 확인용)
        var lastSig = ""
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
            let sig = "screens=\(UIScreen.screens.count) scenes=\(UIApplication.shared.connectedScenes.map { $0.session.role.rawValue })"
            if sig != lastSig { lastSig = sig; FileLog.write("check " + sig + " main.mirrored=\(String(describing: UIScreen.main.mirrored))") }
        }
        FileLog.write("ExternalDisplay.start scenes=\(UIApplication.shared.connectedScenes.map { $0.session.role.rawValue }) screens=\(UIScreen.screens.count)")
        // 앱을 열 때 이미 모니터가 꽂혀 있던 경우
        UIApplication.shared.connectedScenes.forEach { attach($0) }
    }

    func attach(_ scene: UIScene) {
        guard let ws = scene as? UIWindowScene,
              ws.session.role == .windowExternalDisplayNonInteractive,
              windows[ObjectIdentifier(ws)] == nil else { return }
        let screen = ws.screen
        screen.overscanCompensation = .none
        // 외장 화면은 낮은 해상도 모드로 시작할 수 있어서, 가장 선명한(해상도가 가장 높은) 모드로 바꾼다
        if let best = screen.availableModes.max(by: { $0.size.width * $0.size.height < $1.size.width * $1.size.height }),
           screen.currentMode != best {
            screen.currentMode = best
        }
        Presenter.shared.note(L("모니터 모드: ") + screen.availableModes.map { "\(Int($0.size.width))×\(Int($0.size.height))" }.joined(separator: ", ")
                              + " → \(Int(screen.currentMode?.size.width ?? 0))×\(Int(screen.currentMode?.size.height ?? 0))")
        let w = UIWindow(windowScene: ws)
        let host = UIHostingController(rootView: ExternalSlideView(p: .shared))
        host.view.backgroundColor = .black
        w.rootViewController = host
        w.isHidden = false
        windows[ObjectIdentifier(ws)] = w
        relayout()
        // 해상도가 늦게 확정되는 경우를 대비해 잠시 뒤 한 번 더
        for t in [0.5, 1.5, 3.0] { DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in self?.relayout() } }
    }

    /// 창을 모니터 전체 크기로 맞추고, 그 픽셀 크기로 슬라이드를 다시 그린다
    private func relayout() {
        for w in windows.values {
            guard let ws = w.windowScene else { continue }
            let b = ws.coordinateSpace.bounds, sc = ws.screen.scale
            if w.frame != b { w.frame = b }
            let px = CGSize(width: b.width * sc, height: b.height * sc)
            if Presenter.shared.externalSize != px { Presenter.shared.setExternal(px) }
        }
    }

    func detach(_ scene: UIScene) {
        guard windows.removeValue(forKey: ObjectIdentifier(scene)) != nil else { return }
        if windows.isEmpty { Presenter.shared.setExternal(nil) }
    }
}

/// 모니터 화면: 검은 바탕에 슬라이드만
struct ExternalSlideView: View {
    @ObservedObject var p: Presenter

    var body: some View {
        ZStack {
            Color.black
            if let img = p.externalImage {
                Image(uiImage: img).resizable().interpolation(.high).scaledToFit()
            } else {
                Text(p.pageCount == 0 ? L("EvenPptBridge · 발표 파일을 기다리는 중") : "")
                    .font(.title2).foregroundStyle(.gray)
            }
        }
        .ignoresSafeArea()
        .statusBarHidden()
    }
}
