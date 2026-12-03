import Compression
import Foundation

/// .pptx 파일에서 슬라이드 순서·제목·숨김 여부·발표자 노트를 읽는다 (plugin/src/pptx.ts 와 같은 방식).
/// 이미지·동영상은 건드리지 않고 필요한 XML만 zip 에서 꺼낸다.
struct DeckSlide: Codable, Equatable {
    var title: String
    var notes: String
    var hidden: Bool
}

enum PptxError: LocalizedError {
    case notZip, entry(String), method(Int), noSlides
    var errorDescription: String? {
        switch self {
        case .notZip: return L("pptx(zip) 형식이 아닙니다")
        case .entry(let n): return L("zip 항목을 읽지 못했습니다: %@", n)
        case .method(let m): return L("지원하지 않는 압축 방식: %d", m)
        case .noSlides: return L("슬라이드를 찾지 못했습니다")
        }
    }
}

enum Pptx {
    static func read(_ url: URL) throws -> [DeckSlide] {
        let data = try Data(contentsOf: url, options: .alwaysMapped)
        let files = try zipEntries(data) { name in
            name == "ppt/presentation.xml" || name == "ppt/_rels/presentation.xml.rels"
                || name.range(of: #"^ppt/slides/(_rels/)?slide\d+\.xml(\.rels)?$"#, options: .regularExpression) != nil
                || name.range(of: #"^ppt/notesSlides/notesSlide\d+\.xml$"#, options: .regularExpression) != nil
        }
        let slides = parse(files)
        if slides.isEmpty { throw PptxError.noSlides }
        return slides
    }

    // MARK: zip

    private static func u16(_ d: Data, _ i: Int) -> Int { Int(d[d.startIndex + i]) | Int(d[d.startIndex + i + 1]) << 8 }
    private static func u32(_ d: Data, _ i: Int) -> Int { u16(d, i) | u16(d, i + 2) << 16 }
    private static func u64(_ d: Data, _ i: Int) -> Int { u32(d, i) | u32(d, i + 4) << 32 }

    static func zipEntries(_ d: Data, wanted: (String) -> Bool) throws -> [String: String] {
        let n = d.count
        guard n >= 22 else { throw PptxError.notZip }
        var eocd = -1
        var i = n - 22
        let lowest = max(0, n - 65536 - 22)
        while i >= lowest { if u32(d, i) == 0x06054b50 { eocd = i; break }; i -= 1 }
        guard eocd >= 0 else { throw PptxError.notZip }
        var cdSize = u32(d, eocd + 12), cdOff = u32(d, eocd + 16)
        if cdOff == 0xFFFF_FFFF || cdSize == 0xFFFF_FFFF {
            let loc = eocd - 20
            guard loc >= 0, u32(d, loc) == 0x07064b50 else { throw PptxError.notZip }
            let z = u64(d, loc + 8)
            cdSize = u64(d, z + 40); cdOff = u64(d, z + 48)
        }
        var out: [String: String] = [:]
        var p = cdOff
        while p + 46 <= min(n, cdOff + cdSize), u32(d, p) == 0x02014b50 {
            let method = u16(d, p + 10), csize = u32(d, p + 20), usize = u32(d, p + 24)
            let nameLen = u16(d, p + 28), extraLen = u16(d, p + 30), commentLen = u16(d, p + 32)
            let off = u32(d, p + 42)
            let name = String(decoding: d.subdata(in: (p + 46)..<(p + 46 + nameLen)), as: UTF8.self)
            p += 46 + nameLen + extraLen + commentLen
            guard wanted(name) else { continue }
            guard off + 30 <= n, u32(d, off) == 0x04034b50 else { throw PptxError.entry(name) }
            let start = off + 30 + u16(d, off + 26) + u16(d, off + 28)
            guard start + csize <= n else { throw PptxError.entry(name) }
            let raw = d.subdata(in: start..<(start + csize))
            switch method {
            case 0: out[name] = String(decoding: raw, as: UTF8.self)
            case 8: out[name] = String(decoding: try inflate(raw, size: usize), as: UTF8.self)
            default: throw PptxError.method(method)
            }
        }
        return out
    }

    /// raw deflate 풀기 (COMPRESSION_ZLIB = 헤더 없는 deflate)
    private static func inflate(_ src: Data, size: Int) throws -> Data {
        if size == 0 { return Data() }
        var dst = Data(count: size)
        let got = dst.withUnsafeMutableBytes { (o: UnsafeMutableRawBufferPointer) in
            src.withUnsafeBytes { (s: UnsafeRawBufferPointer) in
                compression_decode_buffer(o.bindMemory(to: UInt8.self).baseAddress!, size,
                                          s.bindMemory(to: UInt8.self).baseAddress!, src.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard got == size else { throw PptxError.entry("inflate") }
        return dst
    }

    // MARK: XML

    private static func attr(_ s: String, _ name: String) -> String {
        guard let r = s.range(of: "\\b\(name)=\"([^\"]*)\"", options: .regularExpression) else { return "" }
        let m = s[r]
        return String(m[m.index(after: m.firstIndex(of: "\"")!)..<m.index(before: m.endIndex)])
    }

    private static func matches(_ s: String, _ pattern: String) -> [String] {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return [] }
        return re.matches(in: s, range: NSRange(s.startIndex..., in: s)).compactMap { Range($0.range, in: s).map { String(s[$0]) } }
    }

    private static func relMap(_ xml: String, byType: Bool) -> [String: String] {
        var out: [String: String] = [:]
        for r in matches(xml, #"<Relationship\b[^>]*>"#) {
            let target = attr(r, "Target")
            var k = byType ? attr(r, "Type") : attr(r, "Id")
            if byType, let slash = k.lastIndex(of: "/") { k = String(k[k.index(after: slash)...]) }
            if !k.isEmpty, !target.isEmpty, out[k] == nil { out[k] = target }
        }
        return out
    }

    private static func resolve(_ base: String, _ target: String) -> String {
        if target.hasPrefix("/") { return String(target.dropFirst()) }
        var out: [Substring] = []
        for part in (base + target).split(separator: "/") {
            if part == ".." { _ = out.popLast() } else if part != "." { out.append(part) }
        }
        return out.joined(separator: "/")
    }

    private static func shapes(_ xml: String) -> [String] { matches(xml, #"<p:sp\b[\s\S]*?</p:sp>"#) }

    private static func placeholderType(_ sp: String) -> String? {
        guard let ph = matches(sp, #"<p:ph\b[^>]*>"#).first else { return nil }
        let t = attr(ph, "type")
        return t.isEmpty ? "body" : t
    }

    private static func unescape(_ s: String) -> String {
        var t = s.replacingOccurrences(of: "&lt;", with: "<").replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"").replacingOccurrences(of: "&apos;", with: "'")
        for m in matches(t, #"&#x?[0-9a-fA-F]+;"#) {
            let hex = m.hasPrefix("&#x")
            let num = m.dropFirst(hex ? 3 : 2).dropLast()
            if let v = UInt32(num, radix: hex ? 16 : 10), let u = Unicode.Scalar(v) { t = t.replacingOccurrences(of: m, with: String(u)) }
        }
        return t.replacingOccurrences(of: "&amp;", with: "&")
    }

    /// 문단(<a:p>)마다 한 줄, <a:br/>는 줄바꿈
    private static func shapeText(_ sp: String) -> String {
        matches(sp, #"<a:p\b[\s\S]*?</a:p>|<a:p\s*/>"#).map { p in
            var t = ""
            for m in matches(p, #"<a:t>[\s\S]*?</a:t>|<a:t/>|<a:br\b[^>]*/>"#) {
                if m.hasPrefix("<a:br") { t += "\n" } else if m.hasPrefix("<a:t>") { t += m.dropFirst(5).dropLast(6) }
            }
            return unescape(t)
        }.joined(separator: "\n")
    }

    private static func title(_ xml: String) -> String {
        let sps = shapes(xml)
        for sp in sps where ["title", "ctrTitle"].contains(placeholderType(sp) ?? "") {
            let s = shapeText(sp).trimmingCharacters(in: .whitespacesAndNewlines)
            if !s.isEmpty { return String(s.split(separator: "\n").first ?? "") }
        }
        for sp in sps {
            let s = shapeText(sp).trimmingCharacters(in: .whitespacesAndNewlines)
            if !s.isEmpty { return String(s.split(separator: "\n").first ?? "") }
        }
        return ""
    }

    private static func notes(_ xml: String) -> String {
        for sp in shapes(xml) where placeholderType(sp) == "body" {
            return shapeText(sp).replacingOccurrences(of: #"\s+$"#, with: "", options: .regularExpression)
        }
        return ""
    }

    static func parse(_ files: [String: String]) -> [DeckSlide] {
        let pres = files["ppt/presentation.xml"] ?? ""
        let presRels = relMap(files["ppt/_rels/presentation.xml.rels"] ?? "", byType: false)
        var order: [String] = []
        for sid in matches(pres, #"<p:sldId\b[^>]*>"#) {
            if let t = presRels[attr(sid, "r:id")] { order.append(resolve("ppt/", t)) }
        }
        return order.map { path in
            let xml = files[path] ?? ""
            let file = (path as NSString).lastPathComponent
            let rels = relMap(files["ppt/slides/_rels/\(file).rels"] ?? "", byType: true)
            let notesPath = rels["notesSlide"].map { resolve("ppt/slides/", $0) } ?? ""
            let hidden = !matches(xml, #"<p:sld\b[^>]*\bshow="(0|false)""#).isEmpty
            return DeckSlide(title: title(xml), notes: notes(files[notesPath] ?? ""), hidden: hidden)
        }
    }
}
