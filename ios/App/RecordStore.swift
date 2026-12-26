import Foundation

/// Tempat catatan pengguna: satu berkas per kunci di dalam aplikasi.
/// Menggantikan localStorage, sehingga tidak dibatasi 5 MB dan ikut cadangan iCloud milik iPhone.
final class RecordStore {
    private let folder: URL

    init() {
        folder = URL.applicationSupportDirectory.appending(path: "catatan", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    private func file(for key: String) -> URL {
        let name = Data(key.utf8).map { String(format: "%02x", $0) }.joined()
        // Nama berkas dibatasi 255 huruf; kunci terpanjang adalah awalan ditambah alamat email.
        return folder.appending(path: name.count <= 240 ? name : "h" + String(stableHash(key), radix: 16))
    }

    private func stableHash(_ text: String) -> UInt64 {
        text.utf8.reduce(0xcbf29ce484222325) { ($0 ^ UInt64($1)) &* 0x100000001b3 }
    }

    private struct Record: Codable { let key: String; let value: String }

    func all() -> [String: String] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        var result: [String: String] = [:]
        for url in files {
            guard let data = try? Data(contentsOf: url), let record = try? JSONDecoder().decode(Record.self, from: data) else { continue }
            result[record.key] = record.value
        }
        return result
    }

    func set(_ value: String, for key: String) throws {
        let data = try JSONEncoder().encode(Record(key: key, value: value))
        try data.write(to: file(for: key), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    func remove(_ key: String) throws {
        let url = file(for: key)
        if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
    }
}
