import Foundation
import Network
import PDFKit
import UIKit

/// 외장 모니터 발표 화면.
/// - 모니터(외장 디스플레이)에는 PDF 슬라이드를 모니터 해상도에 맞춰 전체화면으로 그린다.
/// - 폰 화면에는 넘기기 버튼과 노트만 둔다.
/// - Even 앱의 EvenPptNotes 플러그인이 127.0.0.1:8792 (WebSocket)로 접속해서 슬라이드 위치를 맞춘다.
///   위치의 기준은 플러그인(안경 노트·숨김 슬라이드 처리)이고, 이 앱의 버튼은 플러그인에 명령을 보낸다.
///   플러그인이 연결돼 있지 않으면 이 앱이 직접 넘긴다.
final class Presenter: ObservableObject {
    static let shared = Presenter()
    static let port: UInt16 = 8792

    // 발표 파일
    @Published private(set) var docName = ""
    /// 이 앱에서 직접 연 .pptx 의 슬라이드 (제목·노트·숨김). 플러그인이 없을 때 노트를 여기서 보여 준다
    @Published private(set) var deck: [DeckSlide] = []
    @Published private(set) var deckName = ""
    @Published private(set) var rendering = false // pptx 슬라이드 그림 만드는 중
    @Published private(set) var pageCount = 0
    @Published private(set) var page = 1 // 1부터

    // 플러그인이 보내 주는 표시 정보
    @Published private(set) var slideLabel = ""
    @Published private(set) var title = ""
    @Published private(set) var notes = ""
    @Published private(set) var noteInfo = ""
    @Published private(set) var canNoteUp = false
    @Published private(set) var canNoteDown = false

    // 상태
    @Published private(set) var pluginConnected = false
    @Published private(set) var listening = false
    @Published private(set) var externalSize: CGSize? // 모니터 픽셀 크기
    @Published private(set) var externalImage: UIImage?
    @Published private(set) var previewImage: UIImage?
    @Published private(set) var nextImage: UIImage?
    @Published private(set) var receiving = false
    /// 화면 꺼지지 않음 (모니터가 연결돼 있으면 이 값과 상관없이 항상 켜 둠)
    @Published var keepScreenOn = UserDefaults.standard.bool(forKey: "keepScreenOn") {
        didSet { UserDefaults.standard.set(keepScreenOn, forKey: "keepScreenOn"); updateIdleTimer() }
    }

    /// 모니터 연결 중이거나 '화면 꺼지지 않음'이 켜져 있으면 자동 잠금을 막는다
    func updateIdleTimer() {
        let on = externalSize != nil || keepScreenOn
        DispatchQueue.main.async { UIApplication.shared.isIdleTimerDisabled = on }
    }

    var onLog: ((String) -> Void)?

    private var doc: PDFDocument?
    private var docSize = 0
    private var localMoved = false

    private let q = DispatchQueue(label: "presenter.net")
    private let renderQ = DispatchQueue(label: "presenter.render", qos: .userInitiated)
    private var listener: NWListener?
    private var clients: [NWConnection] = [] // q 에서만
    private var pendingPdf: (name: String, size: Int)?
    private var renderGen = 0

    private static let fileURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("presentation.pdf")
    private static let pptxURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("presentation.pptx")

    private init() {
        // 지난번에 연 pptx (노트)
        let pptxName = UserDefaults.standard.string(forKey: "pptxName") ?? ""
        if !pptxName.isEmpty, let d = try? Pptx.read(Presenter.pptxURL) {
            deck = d
            deckName = pptxName
            pageCount = visibleCount
            page = min(max(1, UserDefaults.standard.integer(forKey: "pdfPage")), max(1, pageCount))
            if pageCount > 0 { DispatchQueue.main.async { self.setPage(self.page) } }
        }
        // 지난번 발표 파일로 바로 시작
        let name = UserDefaults.standard.string(forKey: "pdfName") ?? ""
        if !name.isEmpty, let d = PDFDocument(url: Presenter.fileURL) {
            doc = d
            docName = name
            docSize = (try? Presenter.fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            pageCount = d.pageCount
            if !deck.isEmpty && !deckMatches(d.pageCount) { deck = []; deckName = "" }
            page = min(max(1, UserDefaults.standard.integer(forKey: "pdfPage")), d.pageCount)
            // 미리보기와 슬라이드 번호를 바로 그린다 (플러그인이 붙기 전에도 보이도록)
            DispatchQueue.main.async { self.setPage(self.page) }
        }
    }

    // MARK: - 파일

    /// 이 앱에서 직접 고른 PDF·PPTX (파일 앱·공유·파일 선택)
    func open(url: URL) {
        let ok = url.startAccessingSecurityScopedResource()
        defer { if ok { url.stopAccessingSecurityScopedResource() } }
        if url.pathExtension.lowercased() == "pptx" { return openPptx(url) }
        do {
            let data = try Data(contentsOf: url)
            load(data: data, name: url.lastPathComponent)
            sendState()
        } catch {
            log(L("PDF를 열지 못했습니다: %@", error.localizedDescription))
        }
    }

    // MARK: - PPTX (Even G2 없이 이 앱만으로 슬라이드 노트 보기)

    /// 숨기지 않은 슬라이드 수 (발표할 때 보이는 슬라이드)
    private var visibleCount: Int { deck.filter { !$0.hidden }.count }

    /// PDF 쪽수가 이 pptx 와 맞는지 (숨김 포함 전체, 또는 숨김 뺀 수)
    private func deckMatches(_ pdfPages: Int) -> Bool { pdfPages == deck.count || pdfPages == visibleCount }

    /// 지금 쪽(1부터)에 해당하는 pptx 슬라이드
    private func deckSlide(_ p: Int) -> DeckSlide? {
        guard !deck.isEmpty else { return nil }
        let list = (doc != nil && doc!.pageCount == deck.count) ? deck : deck.filter { !$0.hidden }
        return p >= 1 && p <= list.count ? list[p - 1] : nil
    }

    private func openPptx(_ url: URL) {
        let name = url.lastPathComponent
        do {
            let tmp = Presenter.pptxURL.appendingPathExtension("tmp")
            try? FileManager.default.removeItem(at: tmp)
            try FileManager.default.copyItem(at: url, to: tmp)
            let slides = try Pptx.read(tmp)
            _ = try FileManager.default.replaceItemAt(Presenter.pptxURL, withItemAt: tmp)
            UserDefaults.standard.set(name, forKey: "pptxName")
            // 예전 PDF는 다른 발표일 수 있으니 내려놓고, 슬라이드 그림은 새로 만든다
            doc = nil; docName = ""; docSize = 0
            UserDefaults.standard.removeObject(forKey: "pdfName")
            deck = slides
            deckName = name
            pageCount = visibleCount
            page = 0
            setPage(1)
            let hidden = slides.count - visibleCount
            log(hidden > 0 ? L("발표 파일: %@ (슬라이드 %d장, 숨김 %d장 제외)", name, visibleCount, hidden)
                           : L("발표 파일: %@ (슬라이드 %d장)", name, visibleCount))
            renderPptx(name: name)
            sendState()
        } catch {
            log(L("PPTX를 열지 못했습니다: %@", error.localizedDescription))
        }
    }

    /// 슬라이드 그림(폰 미리보기·외장 모니터용)을 WebKit으로 만든다. 안 되면 노트만으로도 쓸 수 있다
    private func renderPptx(name: String) {
        rendering = true
        let total = deck.count
        MainActor.assumeIsolated {
        PptxRenderer.render(Presenter.pptxURL, slides: total) { [weak self] pdf in
            guard let self else { return }
            self.rendering = false
            guard self.deckName == name else { return } // 그사이 다른 파일을 열었음
            guard let pdf, let data = pdf.dataRepresentation(), self.deckMatches(pdf.pageCount) else {
                self.log(L("슬라이드 그림을 만들지 못했습니다. 노트만 보여 줍니다 (같은 발표의 PDF를 열면 그림도 나옵니다)"))
                return
            }
            // 숨김 슬라이드까지 그려졌으면 숨김을 빼고 쓴다 (발표 순서와 맞추기)
            var use = pdf
            if pdf.pageCount == self.deck.count && self.visibleCount != self.deck.count {
                let v = PDFDocument()
                for (i, s) in self.deck.enumerated() where !s.hidden { if let pg = pdf.page(at: i) { v.insert(pg, at: v.pageCount) } }
                use = v
            }
            let pdfName = (name as NSString).deletingPathExtension + ".pdf"
            let bytes = use.dataRepresentation() ?? data
            try? bytes.write(to: Presenter.fileURL, options: .atomic)
            UserDefaults.standard.set(pdfName, forKey: "pdfName")
            self.doc = use
            self.docName = pdfName
            self.docSize = bytes.count
            self.pageCount = use.pageCount
            let cur = self.page
            self.page = 0
            self.setPage(cur)
            self.log(L("슬라이드 그림 %d장 준비됨", use.pageCount))
            self.sendState()
        }
        }
    }

    private func load(data: Data, name: String) {
        guard let d = PDFDocument(data: data) else { log(L("PDF 형식이 아닙니다: %@", name)); return }
        try? data.write(to: Presenter.fileURL, options: .atomic)
        UserDefaults.standard.set(name, forKey: "pdfName")
        let run = {
            self.doc = d
            self.docName = name
            self.docSize = data.count
            // 열어 둔 pptx 와 쪽수가 안 맞으면 다른 발표: pptx 노트는 내려놓는다
            if !self.deck.isEmpty && !self.deckMatches(d.pageCount) {
                self.deck = []; self.deckName = ""
                UserDefaults.standard.removeObject(forKey: "pptxName")
            }
            self.pageCount = d.pageCount
            self.page = 0
            self.setPage(1)
            self.log(L("발표 파일: %@ (%d쪽)", name, d.pageCount))
        }
        if Thread.isMainThread { run() } else { DispatchQueue.main.sync(execute: run) }
    }

    // MARK: - 넘기기

    enum Action: String { case next, prev, noteUp, noteDown }

    func perform(_ a: Action) {
        if pluginConnected {
            send(["type": "cmd", "action": a.rawValue])
            return
        }
        // 플러그인 없이 단독으로: 슬라이드만 넘김
        switch a {
        case .next: setPage(page + 1); localMoved = true
        case .prev: setPage(page - 1); localMoved = true
        default: break
        }
    }

    /// 지금 발표의 전체 슬라이드 수 (플러그인이 보낸 "3 / 40"의 40, 없으면 PDF 쪽수)
    var slideTotal: Int {
        if let t = slideLabel.split(separator: "/").last.flatMap({ Int($0.trimmingCharacters(in: .whitespaces)) }) { return t }
        return pageCount
    }

    /// 슬라이드 번호로 바로 이동 (플러그인이 있으면 플러그인이 숨긴 슬라이드까지 맞춰 이동, 없으면 PDF 쪽으로)
    func goto(_ n: Int) {
        guard n > 0 else { return }
        // 화면(폰 미리보기·모니터)은 바로 그 쪽으로 옮긴다
        setPage(n)
        if pluginConnected {
            // 플러그인(EvenPptNotes 0.9.0+)이 숨긴 슬라이드까지 맞춰 정확한 쪽과 안경 노트를 다시 보내 준다
            send(["type": "cmd", "action": "goto", "slide": n])
            log(L("슬라이드 %d로 이동", n))
        } else {
            localMoved = true
        }
    }

    private func setPage(_ p: Int) {
        guard pageCount > 0 else { return }
        let np = min(max(1, p), pageCount)
        if np != page || externalImage == nil || previewImage == nil {
            page = np
            UserDefaults.standard.set(np, forKey: "pdfPage")
            renderAll()
        }
        if !pluginConnected {
            slideLabel = "\(page) / \(pageCount)"
            // 직접 연 pptx 가 있으면 그 노트를 보여 준다 (안경 없이도)
            let s = deckSlide(page)
            title = s?.title ?? ""; notes = s?.notes ?? ""
            noteInfo = ""; canNoteUp = false; canNoteDown = false
        }
    }

    // MARK: - 외장 모니터

    func setExternal(_ size: CGSize?) {
        externalSize = size
        if let s = size { log(L("모니터 연결됨 %d×%d", Int(s.width), Int(s.height))) } else { log(L("모니터 연결 끊김")); externalImage = nil }
        updateIdleTimer()
        renderAll()
    }

    private func renderAll() {
        guard let doc else { externalImage = nil; previewImage = nil; nextImage = nil; return }
        renderGen += 1
        let gen = renderGen, cur = page, ext = externalSize
        renderQ.async {
            let big = ext.flatMap { Presenter.render(doc, cur, fitting: $0) }
            let small = Presenter.render(doc, cur, fitting: CGSize(width: 1200, height: 1200))
            let next = cur < doc.pageCount ? Presenter.render(doc, cur + 1, fitting: CGSize(width: 600, height: 600)) : nil
            DispatchQueue.main.async {
                guard gen == self.renderGen else { return }
                self.externalImage = big
                self.previewImage = small
                self.nextImage = next
            }
        }
    }

    /// PDF 한 쪽을 주어진 픽셀 크기 안에 꽉 차게 그린다
    static func render(_ doc: PDFDocument, _ pageNo: Int, fitting px: CGSize) -> UIImage? {
        guard let pg = doc.page(at: pageNo - 1) else { return nil }
        var box = pg.bounds(for: .mediaBox).size
        if pg.rotation % 180 != 0 { box = CGSize(width: box.height, height: box.width) }
        guard box.width > 0, box.height > 0 else { return nil }
        let s = min(px.width / box.width, px.height / box.height)
        let size = CGSize(width: floor(box.width * s), height: floor(box.height * s))
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1
        fmt.opaque = true
        return UIGraphicsImageRenderer(size: size, format: fmt).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            let cg = ctx.cgContext
            cg.interpolationQuality = .high
            cg.translateBy(x: 0, y: size.height)
            cg.scaleBy(x: s, y: -s)
            pg.draw(with: .mediaBox, to: cg)
        }
    }

    // MARK: - 플러그인 연결 (WebSocket, 루프백 전용)

    func start() {
        q.async { if self.listener == nil { self.listen() } }
    }

    private func listen() {
        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true
        params.requiredInterfaceType = .loopback
        let ws = NWProtocolWebSocket.Options()
        ws.autoReplyPing = true
        ws.maximumMessageSize = 300 * 1024 * 1024 // PDF를 통째로 받는다
        params.defaultProtocolStack.applicationProtocols.insert(ws, at: 0)
        do {
            let l = try NWListener(using: params, on: NWEndpoint.Port(rawValue: Presenter.port)!)
            l.newConnectionHandler = { [weak self] c in
                guard let self else { return }
                guard Presenter.isLoopback(c.endpoint) else { c.cancel(); return }
                self.accept(c)
            }
            l.stateUpdateHandler = { [weak self] st in
                guard let self else { return }
                switch st {
                case .ready:
                    DispatchQueue.main.async { self.listening = true }
                    self.log(L("발표 화면 포트 %d 대기 중", Int(Presenter.port)))
                case .failed(let e):
                    self.log(L("발표 화면 포트 오류: %@ — 1초 뒤 재시도", "\(e)"))
                    l.cancel()
                    self.listener = nil
                    DispatchQueue.main.async { self.listening = false }
                    self.q.asyncAfter(deadline: .now() + 1) { if self.listener == nil { self.listen() } }
                default: break
                }
            }
            l.start(queue: q)
            listener = l
        } catch {
            log(L("발표 화면 포트 열기 실패: %@", "\(error)"))
        }
    }

    private static func isLoopback(_ ep: NWEndpoint) -> Bool {
        guard case let .hostPort(host, _) = ep else { return true }
        switch host {
        case .ipv4(let a): return a.isLoopback
        case .ipv6(let a): return a.isLoopback || a.asIPv4?.isLoopback == true
        case .name(let n, _): return n == "localhost"
        @unknown default: return false
        }
    }

    private func accept(_ c: NWConnection) {
        c.stateUpdateHandler = { [weak self] st in
            guard let self else { return }
            switch st {
            case .ready:
                self.clients.append(c)
                self.publishClients()
                self.receive(c)
            case .failed, .cancelled:
                self.drop(c)
            default: break
            }
        }
        c.start(queue: q)
    }

    private func drop(_ c: NWConnection) {
        let had = clients.contains { $0 === c }
        clients.removeAll { $0 === c }
        c.cancel()
        if had { publishClients() }
    }

    private func publishClients() {
        let n = clients.count
        DispatchQueue.main.async {
            let was = self.pluginConnected
            self.pluginConnected = n > 0
            if was != self.pluginConnected { self.log(n > 0 ? L("EvenPptNotes 플러그인 연결됨") : L("EvenPptNotes 플러그인 연결 끊김")) }
            if n == 0 { self.setPage(self.page) }
        }
    }

    private func receive(_ c: NWConnection) {
        c.receiveMessage { [weak self] data, ctx, _, err in
            guard let self else { return }
            if err != nil { self.drop(c); return }
            if let meta = ctx?.protocolMetadata(definition: NWProtocolWebSocket.definition) as? NWProtocolWebSocket.Metadata {
                switch meta.opcode {
                case .text: if let data { self.handleText(data) }
                case .binary: if let data { self.handleBinary(data) }
                case .close: self.drop(c); return
                default: break
                }
            }
            self.receive(c)
        }
    }

    private func handleText(_ data: Data) {
        guard let m = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any], let type = m["type"] as? String else { return }
        switch type {
        case "hello":
            sendState()
        case "pdf":
            pendingPdf = (m["name"] as? String ?? L("발표.pdf"), m["size"] as? Int ?? 0)
            DispatchQueue.main.async { self.receiving = true }
            log(L("EvenPptNotes에서 PDF 받는 중: %@", pendingPdf!.name))
        case "show":
            let pg = m["page"] as? Int ?? 0
            DispatchQueue.main.async {
                self.localMoved = false
                self.slideLabel = m["slide"] as? String ?? ""
                self.title = m["title"] as? String ?? ""
                self.notes = m["notes"] as? String ?? ""
                self.noteInfo = m["noteInfo"] as? String ?? ""
                self.canNoteUp = m["canUp"] as? Bool ?? false
                self.canNoteDown = m["canDown"] as? Bool ?? false
                if pg > 0 { self.setPage(pg) }
            }
        default: break
        }
    }

    private func handleBinary(_ data: Data) {
        guard let p = pendingPdf else { return }
        pendingPdf = nil
        load(data: data, name: p.name)
        DispatchQueue.main.async { self.receiving = false }
    }

    /// 이 앱이 가진 파일과 위치를 플러그인에 알린다 (플러그인이 파일이 다르면 PDF를 보내 준다)
    private func sendState() {
        DispatchQueue.main.async {
            var m: [String: Any] = ["type": "state", "page": self.page, "localMoved": self.localMoved]
            if self.doc != nil { m["pdf"] = ["name": self.docName, "size": self.docSize] }
            self.send(m)
        }
    }

    private func send(_ obj: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: obj) else { return }
        q.async {
            let meta = NWProtocolWebSocket.Metadata(opcode: .text)
            let ctx = NWConnection.ContentContext(identifier: "msg", metadata: [meta])
            for c in self.clients {
                c.send(content: data, contentContext: ctx, isComplete: true, completion: .idempotent)
            }
        }
    }

    private func log(_ s: String) { onLog?(s) }
    func note(_ s: String) { log(s) }
}
