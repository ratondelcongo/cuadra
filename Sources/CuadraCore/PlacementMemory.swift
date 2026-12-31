import CoreGraphics

/// Remembers where Cuadra placed each window and its size before it entered a zone.
public struct PlacementMemory: Sendable {
    public struct Placement: Equatable, Sendable {
        public var original: CGSize
        /// Requested frame: that of the zone or zones.
        public var target: CGRect
        /// Frame the window accepted, not always the requested one.
        public var accepted: CGRect
        public var trigger: Set<Modifier>

        public init(original: CGSize, target: CGRect, accepted: CGRect, trigger: Set<Modifier>) {
            self.original = original
            self.target = target
            self.accepted = accepted
            self.trigger = trigger
        }
    }

    private var placements: [UInt32: Placement] = [:]

    public init() {}

    public mutating func record(_ window: UInt32, _ placement: Placement) { placements[window] = placement }

    public mutating func forget(_ window: UInt32) { placements[window] = nil }

    /// `nil` if it isn't in a zone or was resized by hand afterwards.
    public func original(of window: UInt32, currentSize: CGSize) -> CGSize? {
        guard let p = placements[window],
            abs(p.accepted.width - currentSize.width) <= 2, abs(p.accepted.height - currentSize.height) <= 2
        else { return nil }
        return p.original
    }

    /// `nil` if the window is no longer where it was placed.
    public func placement(of window: UInt32, currentFrame: CGRect) -> Placement? {
        guard let p = placements[window], Geometry.isClose(p.accepted, currentFrame) else { return nil }
        return p
    }

    public func trigger(of window: UInt32) -> Set<Modifier>? { placements[window]?.trigger }
}
