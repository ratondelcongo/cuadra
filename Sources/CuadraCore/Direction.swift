import CoreGraphics

public enum Direction: CaseIterable, Sendable { case left, right, up, down }

extension Layout {
    /// Zone for a window centered on `center`: the neighbour in that direction or, if there is none,
    /// the zone it is already in. With several neighbours, the one sharing the longest edge wins.
    public func zoneIndex(from center: CGPoint, toward direction: Direction, in area: CGRect, spacing: Spacing) -> Int?
    {
        let inside = CGPoint(
            x: min(max(center.x, area.minX), area.maxX - 1), y: min(max(center.y, area.minY), area.maxY - 1))
        guard let current = zoneIndex(at: inside, in: area, spacing: spacing) else { return nil }
        let cells = cells(in: area, spacing: spacing)
        let from = cells[current]
        func sharedEdge(_ cell: CGRect) -> CGFloat {
            let touches =
                switch direction {
                case .left: abs(cell.maxX - from.minX) < 1
                case .right: abs(cell.minX - from.maxX) < 1
                case .up: abs(cell.maxY - from.minY) < 1
                case .down: abs(cell.minY - from.maxY) < 1
                }
            guard touches else { return 0 }
            return switch direction {
            case .left, .right: min(cell.maxY, from.maxY) - max(cell.minY, from.minY)
            case .up, .down: min(cell.maxX, from.maxX) - max(cell.minX, from.minX)
            }
        }
        var best = (index: current, edge: CGFloat(0.5))
        for index in cells.indices {
            let edge = sharedEdge(cells[index])
            if edge > best.edge { best = (index, edge) }
        }
        return best.index
    }
}
