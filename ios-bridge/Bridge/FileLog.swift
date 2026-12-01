import Foundation

/// 앱 기록을 Documents/bridge.log 에도 남긴다 (실제 iPhone에서 문제를 확인할 때 Mac으로 가져와 봄)
enum FileLog {
    private static let q = DispatchQueue(label: "filelog")
    private static let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("bridge.log")
    private static var handle: FileHandle? = {
        // 너무 커지면 새로 시작
        if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > 512 * 1024 {
            try? FileManager.default.removeItem(at: url)
        }
        if !FileManager.default.fileExists(atPath: url.path) { FileManager.default.createFile(atPath: url.path, contents: nil) }
        let h = try? FileHandle(forWritingTo: url)
        h?.seekToEndOfFile()
        return h
    }()

    static func write(_ s: String) {
        let f = DateFormatter()
        f.dateFormat = "MM-dd HH:mm:ss.SSS"
        let line = "\(f.string(from: Date())) \(s)\n"
        q.async { handle?.write(Data(line.utf8)) }
    }
}
