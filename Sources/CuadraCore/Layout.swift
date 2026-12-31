import CoreGraphics

public enum Modifier: String, Hashable, Sendable, CaseIterable, Codable {
    case command, shift, option, control
}

public enum Axis: String, Sendable, Codable {
    /// Side by side, with a vertical line between the two parts.
    case columns
    /// One above the other, with a horizontal line.
    case rows

    public var other: Axis { self == .columns ? .rows : .columns }
}

public enum Side: Hashable, Sendable { case first, second }

/// A region is either a zone or split into two regions, which can be split again.
public indirect enum Region: Equatable, Sendable {
    case zone
    case split(Axis, ratio: CGFloat, Region, Region)

    /// Path from the root to a region.
    public typealias Path = [Side]

    public struct Placed: Equatable, Sendable {
        public var path: Path
        public var rect: CGRect
    }

    public struct Divider: Equatable, Sendable {
        public var path: Path
        public var axis: Axis
        /// The region it divides.
        public var region: CGRect
        public var position: CGFloat
    }

    /// Zones in order: left to right and top to bottom within each split.
    public func zones(in rect: CGRect, path: Path = []) -> [Placed] {
        guard case .split(let axis, let ratio, let a, let b) = self else { return [Placed(path: path, rect: rect)] }
        let parts = Self.divide(rect, axis, ratio)
        return a.zones(in: parts.0, path: path + [.first]) + b.zones(in: parts.1, path: path + [.second])
    }

    public func dividers(in rect: CGRect, path: Path = []) -> [Divider] {
        guard case .split(let axis, let ratio, let a, let b) = self else { return [] }
        let parts = Self.divide(rect, axis, ratio)
        let own = Divider(
            path: path, axis: axis, region: rect,
            position: axis == .columns ? parts.0.maxX : parts.0.maxY)
        return [own] + a.dividers(in: parts.0, path: path + [.first])
            + b.dividers(in: parts.1, path: path + [.second])
    }

    /// Replaces the region at a path. A path that doesn't exist changes nothing.
    public func replacing(_ path: some Collection<Side>, _ change: (Region) -> Region) -> Region {
        guard let side = path.first else { return change(self) }
        guard case .split(let axis, let ratio, let a, let b) = self else { return self }
        let rest = path.dropFirst()
        return side == .first
            ? .split(axis, ratio: ratio, a.replacing(rest, change), b)
            : .split(axis, ratio: ratio, a, b.replacing(rest, change))
    }

    public func splitting(_ path: Path, _ axis: Axis, ratio: CGFloat) -> Region {
        replacing(path) { $0 == .zone ? .split(axis, ratio: ratio, .zone, .zone) : $0 }
    }

    /// Moves only that line: the others on the same axis stay where they are.
    /// `rect` is the area taken by the root.
    public func movingDivider(_ path: Path, to ratio: CGFloat, in rect: CGRect) -> Region {
        guard let line = dividers(in: rect).first(where: { $0.path == path }) else { return self }
        return replacing(path) {
            guard case .split(let axis, let old, let a, let b) = $0 else { return $0 }
            let before = Self.divide(line.region, axis, old)
            let after = Self.divide(line.region, axis, ratio)
            return .split(
                axis, ratio: ratio, a.resized(axis, from: before.0, to: after.0),
                b.resized(axis, from: before.1, to: after.1))
        }
    }

    /// Allowed positions for a line: it can't cross its neighbours or get too close to them.
    public func limits(ofDivider path: Path, in rect: CGRect) -> ClosedRange<CGFloat>? {
        let all = dividers(in: rect)
        guard let line = all.first(where: { $0.path == path }) else { return nil }
        let start = line.axis == .columns ? line.region.minX : line.region.minY
        let end = line.axis == .columns ? line.region.maxX : line.region.maxY
        func positions(_ side: Side) -> [CGFloat] {
            all.filter { $0.axis == line.axis && $0.path.starts(with: path + [side]) }.map(\.position)
        }
        let low = (positions(.first).max() ?? start) + DividerSnap.minimumZone
        let high = (positions(.second).min() ?? end) - DividerSnap.minimumZone
        return low <= high ? low...high : nil
    }

    /// Adjusts the ratios so that lines along `moved` keep their position on screen.
    private func resized(_ moved: Axis, from old: CGRect, to new: CGRect) -> Region {
        guard old != new, case .split(let axis, let ratio, let a, let b) = self else { return self }
        var updated = ratio
        if axis == moved {
            updated =
                axis == .columns
                ? (old.minX + old.width * ratio - new.minX) / new.width
                : (old.minY + old.height * ratio - new.minY) / new.height
        }
        let before = Self.divide(old, axis, ratio)
        let after = Self.divide(new, axis, updated)
        return .split(
            axis, ratio: updated, a.resized(moved, from: before.0, to: after.0),
            b.resized(moved, from: before.1, to: after.1))
    }

    /// Merges everything on both sides of the divider into a single zone.
    public func removingDivider(_ path: Path) -> Region {
        replacing(path) { _ in .zone }
    }

    /// Evens out all the consecutive parts on the same axis that the divider belongs to: three
    /// columns become thirds, whatever order they were created in.
    public func distributing(_ path: Path) -> Region {
        guard case .split(let axis, _, _, _) = region(at: path) else { return self }
        var top = path
        while !top.isEmpty, case .split(axis, _, _, _) = region(at: top.dropLast()) { top.removeLast() }
        return replacing(top) { $0.equalized(axis) }
    }

    private func region(at path: some Collection<Side>) -> Region {
        guard let side = path.first, case .split(_, _, let a, let b) = self else { return self }
        return (side == .first ? a : b).region(at: path.dropFirst())
    }

    private func parts(_ axis: Axis) -> Int {
        guard case .split(axis, _, let a, let b) = self else { return 1 }
        return a.parts(axis) + b.parts(axis)
    }

    private func equalized(_ axis: Axis) -> Region {
        guard case .split(axis, _, let a, let b) = self else { return self }
        return .split(axis, ratio: CGFloat(a.parts(axis)) / CGFloat(parts(axis)), a.equalized(axis), b.equalized(axis))
    }

    private static func divide(_ rect: CGRect, _ axis: Axis, _ ratio: CGFloat) -> (CGRect, CGRect) {
        // Rounding the shared line, not the sizes, avoids holes between zones.
        switch axis {
        case .columns:
            let x = (rect.minX + rect.width * ratio).rounded()
            return (
                CGRect(x: rect.minX, y: rect.minY, width: x - rect.minX, height: rect.height),
                CGRect(x: x, y: rect.minY, width: rect.maxX - x, height: rect.height)
            )
        case .rows:
            let y = (rect.minY + rect.height * ratio).rounded()
            return (
                CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: y - rect.minY),
                CGRect(x: rect.minX, y: y, width: rect.width, height: rect.maxY - y)
            )
        }
    }
}

/// Spacing, in points.
public struct Spacing: Equatable, Sendable {
    /// Between windows.
    public var gap: CGFloat
    /// Between windows and the screen edges.
    public var margin: CGFloat

    public init(gap: CGFloat, margin: CGFloat) {
        self.gap = gap
        self.margin = margin
    }

    /// Area shared out among the zones. Each window then shrinks by half a `gap` per side.
    public func grid(in area: CGRect) -> CGRect {
        Self.inset(area, by: margin - gap / 2)
    }

    public func windowFrame(in cell: CGRect) -> CGRect { Self.inset(cell, by: gap / 2) }

    /// Like `insetBy`, but never produces a negative size.
    private static func inset(_ rect: CGRect, by amount: CGFloat) -> CGRect {
        rect.insetBy(dx: min(amount, max(0, rect.width - 1) / 2), dy: min(amount, max(0, rect.height - 1) / 2))
    }
}

public struct Layout: Equatable, Sendable, Codable {
    public var trigger: Set<Modifier>
    public var root: Region

    public init(trigger: Set<Modifier>, root: Region) {
        self.trigger = trigger
        self.root = root
    }

    /// Full area of each zone, without spacing. Decides which zone is under the pointer.
    public func cells(in area: CGRect, spacing: Spacing) -> [CGRect] {
        root.zones(in: spacing.grid(in: area)).map(\.rect)
    }

    /// Frames the windows will take, with spacing applied.
    public func windowFrames(in area: CGRect, spacing: Spacing) -> [CGRect] {
        cells(in: area, spacing: spacing).map(spacing.windowFrame)
    }

    /// In the margin the nearest zone counts, so the screen edge isn't a dead area.
    public func zoneIndex(at point: CGPoint, in area: CGRect, spacing: Spacing) -> Int? {
        guard area.contains(point) else { return nil }
        let grid = spacing.grid(in: area)
        let inside = CGPoint(
            x: min(max(point.x, grid.minX), grid.maxX - 0.5),
            y: min(max(point.y, grid.minY), grid.maxY - 0.5))
        return cells(in: area, spacing: spacing).firstIndex { $0.contains(inside) }
    }

    /// Zones forming the smallest rectangle that contains the two given. If that rectangle cuts
    /// through another zone it grows to include it, so zones are never left half covered.
    public func zones(from a: Int, to b: Int, in area: CGRect, spacing: Spacing) -> [Int] {
        let cells = cells(in: area, spacing: spacing)
        var union = cells[a].union(cells[b])
        while true {
            let covered = cells.indices.filter { cells[$0].insetBy(dx: 0.5, dy: 0.5).intersects(union) }
            let grown = covered.reduce(union) { $0.union(cells[$1]) }
            if grown == union { return covered }
            union = grown
        }
    }
}
