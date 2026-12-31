import CuadraCore
import Foundation

/// Reads and writes config.json. If the file is invalid, keeps the last valid configuration.
@MainActor
final class ConfigStore {
    private(set) var config = Config.standard
    private(set) var error: String?
    let url: URL

    init(url: URL = .applicationSupportDirectory.appending(path: "Cuadra/config.json")) {
        self.url = url
        reload()
    }

    func reload() {
        guard FileManager.default.fileExists(atPath: url.path) else {
            error = nil
            return
        }
        do {
            config = try Config.decode(Data(contentsOf: url))
            error = nil
        } catch {
            self.error = (error as? Config.Invalid).map(Strings.describe) ?? error.localizedDescription
        }
    }

    func save(_ new: Config) throws {
        let files = FileManager.default
        try files.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        // Don't lose a hand-edited file that couldn't be read.
        if error != nil, files.fileExists(atPath: url.path) {
            let stamp = Int(Date().timeIntervalSince1970)
            try files.moveItem(
                at: url, to: url.deletingLastPathComponent().appending(path: "config-invalid-\(stamp).json"))
        }
        try new.encoded().write(to: url, options: .atomic)
        config = new
        error = nil
    }
}
