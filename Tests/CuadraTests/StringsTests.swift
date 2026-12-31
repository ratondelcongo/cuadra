import Foundation
import Testing

/// Keeps Strings.swift and every translation in step.
@Suite struct StringsTests {
    private static let root = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func table(_ language: String) throws -> [String: String] {
        let url = Self.root.appending(path: "Resources/\(language).lproj/Localizable.strings")
        let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil)
        return try #require(plist as? [String: String])
    }

    private func keysInSource() throws -> Set<String> {
        let source = try String(contentsOf: Self.root.appending(path: "Sources/Cuadra/Strings.swift"), encoding: .utf8)
        return Set(
            source.matches(of: /String\(\s*localized:\s*"([^"]*)"\s*\)/).map {
                String($0.output.1).replacing(/\\\(\w+\)/, with: "%@")
            })
    }

    @Test(arguments: ["en", "es"])
    func everyTextIsTranslated(language: String) throws {
        let table = try table(language)
        let keys = try keysInSource()
        #expect(!keys.isEmpty)
        #expect(keys.subtracting(table.keys) == [], "Missing in \(language)")
        #expect(Set(table.keys).subtracting(keys) == [], "Unused in \(language)")
        for (key, value) in table {
            #expect(!value.isEmpty)
            #expect(key.matches(of: /%@/).count == value.matches(of: /%@/).count, "Placeholders differ in \(key)")
        }
    }
}
