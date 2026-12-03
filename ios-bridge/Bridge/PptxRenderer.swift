import PDFKit
import UIKit
import WebKit

/// .pptx 슬라이드를 그림(PDF)으로 만든다.
/// iOS의 WebKit은 Office 문서를 직접 그려 주므로(내부 미리보기), 화면 밖 WKWebView에 띄운 뒤
/// 슬라이드 요소마다 잘라서 PDF 쪽으로 만든다. 실패하면 nil (노트만 보여 준다).
@MainActor
final class PptxRenderer: NSObject, WKNavigationDelegate {
    private var web: WKWebView?
    private var host: UIWindow?
    private var done: ((PDFDocument?) -> Void)?
    private var expected = 0
    private static var current: PptxRenderer? // 끝날 때까지 붙잡아 둔다

    static func render(_ url: URL, slides: Int, completion: @escaping (PDFDocument?) -> Void) {
        let r = PptxRenderer()
        current = r
        r.start(url, slides: slides) { pdf in
            completion(pdf)
            current = nil
        }
    }

    private func start(_ url: URL, slides: Int, completion: @escaping (PDFDocument?) -> Void) {
        done = completion
        expected = slides
        let w = WKWebView(frame: CGRect(x: 0, y: 0, width: 1280, height: 900))
        w.navigationDelegate = self
        // 화면에 붙어 있어야 그려진다: 보이지 않는 창에 넣는다
        if let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.session.role == .windowApplication }) {
            let win = UIWindow(windowScene: scene)
            win.frame = CGRect(x: -3000, y: 0, width: 1280, height: 900)
            win.alpha = 0.01
            win.isUserInteractionEnabled = false
            win.isHidden = false
            win.addSubview(w)
            host = win
        }
        web = w
        w.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        // 너무 오래 걸리면 포기
        DispatchQueue.main.asyncAfter(deadline: .now() + 40) { [weak self] in self?.finish(nil, why: "timeout") }
    }

    func webView(_ w: WKWebView, didFinish _: WKNavigation!) {
        // 그리기가 끝날 시간을 조금 준다
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self.probe(tries: 8) }
    }

    func webView(_ w: WKWebView, didFail _: WKNavigation!, withError e: Error) { finish(nil, why: "fail \(e)") }
    func webView(_ w: WKWebView, didFailProvisionalNavigation _: WKNavigation!, withError e: Error) { finish(nil, why: "fail \(e)") }

    /// 슬라이드로 보이는 요소들(화면 너비에 가까운, 가로로 긴 사각형)의 위치를 찾는다
    private static let findJS = """
    (() => {
      const W = document.documentElement.scrollWidth || innerWidth;
      const out = [];
      const all = document.querySelectorAll('body *');
      for (const el of all) {
        const r = el.getBoundingClientRect();
        if (r.width < W * 0.5 || r.height < 80) continue;
        const ratio = r.width / r.height;
        if (ratio < 1.0 || ratio > 2.5) continue;
        // 이미 찾은 요소 안에 든 것은 건너뜀
        if (out.some(o => o.el.contains(el))) continue;
        out.push({el, x: r.left + scrollX, y: r.top + scrollY, w: r.width, h: r.height, tag: el.tagName});
      }
      const dump = [...all].slice(0, 40).map(e => { const r = e.getBoundingClientRect();
        return e.tagName + (e.className ? '.' + e.className : '') + (e.id ? '#' + e.id : '') + ' ' + [r.left|0, (r.top+scrollY)|0, r.width|0, r.height|0].join(',') + ' ' + (e.getAttribute('style')||'').slice(0,80); });
      return JSON.stringify({W, H: document.documentElement.scrollHeight, n: all.length, dump,
        boxes: out.map(o => [o.x, o.y, o.w, o.h, o.tag])});
    })()
    """

    private func probe(tries: Int) {
        guard let w = web else { return }
        w.evaluateJavaScript(Self.findJS) { [weak self] res, err in
            guard let self else { return }
            guard let s = res as? String, let d = s.data(using: .utf8),
                  let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                  let boxes = j["boxes"] as? [[Any]] else {
                FileLog.write("pptx render: js \(String(describing: err))")
                return self.finish(nil, why: "js")
            }
            FileLog.write("pptx render: W=\(j["W"] ?? "") H=\(j["H"] ?? "") nodes=\(j["n"] ?? "") boxes=\(boxes.count) expected=\(self.expected) first=\(boxes.prefix(3))")
            if boxes.isEmpty, tries == 0, let dump = j["dump"] as? [String] { FileLog.write("pptx dom:\n" + dump.joined(separator: "\n")) }
            let all = boxes.compactMap { b -> CGRect? in
                guard b.count >= 4, let x = b[0] as? Double, let y = b[1] as? Double, let bw = b[2] as? Double, let bh = b[3] as? Double else { return nil }
                return CGRect(x: x, y: y, width: bw, height: bh)
            }
            let rects = Self.slideRects(all, expected: self.expected)
            if rects.count < self.expected, tries > 0 {
                // 아직 다 안 그려졌을 수 있다
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.probe(tries: tries - 1) }
                return
            }
            guard !rects.isEmpty else { return self.finish(nil, why: "no slides") }
            self.makePDF(rects)
        }
    }

    /// 찾은 사각형 중 슬라이드만 고른다: 슬라이드는 모두 같은 크기이므로 (반올림한) 크기가 같은 묶음 중
    /// 개수가 슬라이드 수에 가장 가까운 묶음을 쓴다. 위에서 아래 순서로.
    static func slideRects(_ all: [CGRect], expected: Int) -> [CGRect] {
        var groups: [String: [CGRect]] = [:]
        for r in all { groups["\(Int(r.width / 4))x\(Int(r.height / 4))", default: []].append(r) }
        let sizes = groups.map { "\($0.key):\($0.value.count)" }.sorted().joined(separator: " ")
        FileLog.write("pptx render: groups \(sizes)")
        guard let best = groups.values.min(by: { a, b in
            let da = abs(a.count - expected), db = abs(b.count - expected)
            return da != db ? da < db : a.count > b.count
        }) else { return [] }
        // 같은 자리에 겹쳐 그려진 요소(한 슬라이드의 여러 겹)는 하나로. WebKit은 숨긴 슬라이드를 그리지 않는다
        var out: [CGRect] = []
        for r in best.sorted(by: { $0.minY < $1.minY }) where out.last.map({ abs($0.minY - r.minY) > 4 }) ?? true {
            out.append(r)
        }
        return out
    }

    /// 슬라이드 사각형마다 한 쪽씩 PDF로
    private func makePDF(_ rects: [CGRect]) {
        guard let w = web else { return }
        let out = PDFDocument()
        func step(_ i: Int) {
            guard i < rects.count else { return finish(out, why: "ok \(rects.count)") }
            let cfg = WKPDFConfiguration()
            cfg.rect = rects[i]
            w.createPDF(configuration: cfg) { r in
                if case let .success(data) = r, let one = PDFDocument(data: data), let pg = one.page(at: 0) {
                    out.insert(pg, at: out.pageCount)
                }
                step(i + 1)
            }
        }
        step(0)
    }

    private func finish(_ pdf: PDFDocument?, why: String) {
        guard let d = done else { return }
        done = nil
        FileLog.write("pptx render: \(why)")
        web?.navigationDelegate = nil
        web?.removeFromSuperview()
        web = nil
        host?.isHidden = true
        host = nil
        d(pdf.flatMap { $0.pageCount > 0 ? $0 : nil })
    }
}
