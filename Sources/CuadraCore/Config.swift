import CoreGraphics
import Foundation

public struct Config: Equatable, Sendable, Codable {
    public var version = 1
    public var spacing: Spacing
    public var layouts: [Layout]
    /// Modifiers that move the active window when combined with an arrow. Empty disables them.
    public var arrowModifiers: Set<Modifier> = [.control, .option]

    public init(spacing: Spacing, layouts: [Layout]) {
        self.spacing = spacing
        self.layouts = layouts
    }

    private enum CodingKeys: String, CodingKey { case version, gap, margin, layouts, arrowModifiers }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decode(Int.self, forKey: .version)
        let gap = try c.decode(CGFloat.self, forKey: .gap)
        // Files written before `margin` existed used `gap` for the edges too.
        spacing = Spacing(gap: gap, margin: try c.decodeIfPresent(CGFloat.self, forKey: .margin) ?? gap)
        layouts = try c.decode([Layout].self, forKey: .layouts)
        arrowModifiers = try c.decodeIfPresent(Set<Modifier>.self, forKey: .arrowModifiers) ?? [.control, .option]
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(version, forKey: .version)
        try c.encode(spacing.gap, forKey: .gap)
        try c.encode(spacing.margin, forKey: .margin)
        try c.encode(layouts, forKey: .layouts)
        try c.encode(arrowModifiers, forKey: .arrowModifiers)
    }

    public static let standard = Config(
        spacing: Spacing(gap: 8, margin: 8),
        layouts: [
            // Three thirds.
            Layout(
                trigger: [.command],
                root:
                    .split(.columns, ratio: 1 / 3, .zone, .split(.columns, ratio: 0.5, .zone, .zone))),
            // Wide center with two sides.
            Layout(
                trigger: [.shift],
                root:
                    .split(.columns, ratio: 0.25, .zone, .split(.columns, ratio: 2 / 3, .zone, .zone))),
            // Four quarters.
            Layout(
                trigger: [.option],
                root:
                    .split(
                        .columns, ratio: 0.5, .split(.rows, ratio: 0.5, .zone, .zone),
                        .split(.rows, ratio: 0.5, .zone, .zone))),
        ])

    /// A trigger's layout. Reading one that doesn't exist returns the undivided screen.
    public subscript(trigger: Set<Modifier>) -> Region {
        get { layouts.first { $0.trigger == trigger }?.root ?? .zone }
        set {
            if let index = layouts.firstIndex(where: { $0.trigger == trigger }) {
                layouts[index].root = newValue
            } else {
                layouts.append(Layout(trigger: trigger, root: newValue))
            }
        }
    }

    public func hasLayout(_ trigger: Set<Modifier>) -> Bool { layouts.contains { $0.trigger == trigger } }

    public mutating func removeLayout(_ trigger: Set<Modifier>) { layouts.removeAll { $0.trigger == trigger } }

    public enum Invalid: Error, Equatable {
        case version(Int)
        case spacing, emptyTrigger, duplicateTrigger
        case ratio(CGFloat)
    }

    public static func decode(_ data: Data) throws -> Config {
        let config = try JSONDecoder().decode(Config.self, from: data)
        guard config.version == 1 else { throw Invalid.version(config.version) }
        guard (0...200).contains(config.spacing.gap), (0...200).contains(config.spacing.margin) else {
            throw Invalid.spacing
        }
        guard !config.layouts.contains(where: \.trigger.isEmpty) else { throw Invalid.emptyTrigger }
        guard Set(config.layouts.map(\.trigger)).count == config.layouts.count else { throw Invalid.duplicateTrigger }
        for layout in config.layouts { try layout.root.validate() }
        return config
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }
}

/// In JSON a zone is `"zone"` and a split is an object.
extension Region: Codable {
    private enum Key: String, CodingKey { case split, ratio, first, second }

    public init(from decoder: Decoder) throws {
        if let value = try? decoder.singleValueContainer().decode(String.self) {
            guard value == "zone" else {
                throw DecodingError.dataCorrupted(
                    .init(codingPath: decoder.codingPath, debugDescription: "expected \"zone\""))
            }
            self = .zone
            return
        }
        let c = try decoder.container(keyedBy: Key.self)
        self = .split(
            try c.decode(Axis.self, forKey: .split), ratio: try c.decode(CGFloat.self, forKey: .ratio),
            try c.decode(Region.self, forKey: .first), try c.decode(Region.self, forKey: .second))
    }

    public func encode(to encoder: Encoder) throws {
        switch self {
        case .zone:
            var c = encoder.singleValueContainer()
            try c.encode("zone")
        case .split(let axis, let ratio, let a, let b):
            var c = encoder.container(keyedBy: Key.self)
            try c.encode(axis, forKey: .split)
            try c.encode(ratio, forKey: .ratio)
            try c.encode(a, forKey: .first)
            try c.encode(b, forKey: .second)
        }
    }

    fileprivate func validate() throws {
        guard case .split(_, let ratio, let a, let b) = self else { return }
        guard ratio > 0, ratio < 1 else { throw Config.Invalid.ratio(ratio) }
        try a.validate()
        try b.validate()
    }
}
