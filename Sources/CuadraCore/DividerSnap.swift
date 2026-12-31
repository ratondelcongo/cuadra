import CoreGraphics

/// Where a divider lands when it is dragged or created.
public enum DividerSnap {
    public static let minimumZone: CGFloat = 80
    static let distance: CGFloat = 10
    public static let fractions: [CGFloat] = [1 / 4, 1 / 3, 1 / 2, 2 / 3, 3 / 4]

    /// Ratio for a line at `position`. Snaps to common fractions of its region and to other lines
    /// (`guides`), so they can be aligned. `limits` are the allowed positions; by default, the whole
    /// region minus a minimum zone on each side. `nil` if it can't be split.
    public static func ratio(
        at position: CGFloat, axis: Axis, region: CGRect, guides: [CGFloat] = [],
        limits allowed: ClosedRange<CGFloat>? = nil
    ) -> CGFloat? {
        let start = axis == .columns ? region.minX : region.minY
        let length = axis == .columns ? region.width : region.height
        guard length >= minimumZone * 2 else { return nil }
        let candidates = fractions + guides.map { ($0 - start) / length }
        let limits =
            allowed.map { (($0.lowerBound - start) / length)...(($0.upperBound - start) / length) }
            ?? (minimumZone / length)...(1 - minimumZone / length)
        let raw = (position - start) / length
        let nearest =
            candidates
            .filter { limits.contains($0) && abs($0 - raw) * length <= distance }
            .min { abs($0 - raw) < abs($1 - raw) }
        return nearest ?? min(max(raw, limits.lowerBound), limits.upperBound)
    }
}
