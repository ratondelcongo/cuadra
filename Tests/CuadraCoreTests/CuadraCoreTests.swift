import CoreGraphics
import Foundation
import Testing

@testable import CuadraCore

private let halves = Layout(trigger: [.command], root: .split(.columns, ratio: 0.5, .zone, .zone))
private let full = Layout(trigger: [.shift], root: .zone)
private let main = Screen(
    frame: CGRect(x: 0, y: 0, width: 1000, height: 800),
    visibleFrame: CGRect(x: 0, y: 24, width: 1000, height: 776)
)
private let left = Screen(
    frame: CGRect(x: -500, y: 0, width: 500, height: 400),
    visibleFrame: CGRect(x: -500, y: 0, width: 500, height: 400)
)
private let window = CGRect(x: 100, y: 100, width: 300, height: 200)

private func dragging() -> DragSession {
    var session = DragSession(layouts: [halves, full], spacing: Spacing(gap: 8, margin: 8))
    session.mouseDown(windowFrame: window)
    session.windowFrameChanged(to: window.offsetBy(dx: 5, dy: 0))
    return session
}

@Suite struct LayoutTests {
    @Test func gapIsUniformBetweenWindowsAndEdges() {
        let area = CGRect(x: 0, y: 0, width: 1000, height: 500)
        let frames = halves.windowFrames(in: area, spacing: Spacing(gap: 8, margin: 8))
        #expect(frames[0] == CGRect(x: 8, y: 8, width: 488, height: 484))
        #expect(frames[1].minX - frames[0].maxX == 8)
        #expect(area.maxX - frames[1].maxX == 8)
    }

    @Test func thirdsLeaveNoHoles() {
        let cells = Config.standard.layouts[0].cells(
            in: CGRect(x: 0, y: 0, width: 1000, height: 500), spacing: Spacing(gap: 0, margin: 0))
        #expect(cells.count == 3)
        #expect(cells[0].maxX == cells[1].minX)
        #expect(cells[1].maxX == cells[2].minX)
        #expect(cells[2].maxX == 1000)
    }
}

@Suite struct SpacingTests {
    private let area = CGRect(x: 0, y: 0, width: 1000, height: 500)

    @Test(arguments: [(CGFloat(0), CGFloat(20)), (20, 0), (10, 30), (0, 0)])
    func gapAndMarginAreIndependent(gap: CGFloat, margin: CGFloat) {
        let frames = halves.windowFrames(in: area, spacing: Spacing(gap: gap, margin: margin))
        #expect(frames[0].minX == margin)
        #expect(frames[0].minY == margin)
        #expect(area.maxX - frames[1].maxX == margin)
        #expect(frames[1].minX - frames[0].maxX == gap)
    }

    @Test func pointerInMarginPicksNearestZone() {
        let spacing = Spacing(gap: 0, margin: 60)
        #expect(halves.zoneIndex(at: CGPoint(x: 0, y: 0), in: area, spacing: spacing) == 0)
        #expect(halves.zoneIndex(at: CGPoint(x: 999, y: 499), in: area, spacing: spacing) == 1)
        #expect(halves.zoneIndex(at: CGPoint(x: 500, y: -5), in: area, spacing: spacing) == nil)
    }

    @Test func tinyZonesNeverGetNegativeSize() {
        let frame = Spacing(gap: 200, margin: 0).windowFrame(in: CGRect(x: 0, y: 0, width: 50, height: 50))
        #expect(frame == CGRect(x: 24.5, y: 24.5, width: 1, height: 1))
    }
}

@Suite struct RegionTests {
    private let area = CGRect(x: 0, y: 0, width: 1000, height: 600)

    @Test func subdividingOnlyAffectsOneZone() {
        let region = Region.zone.splitting([], .columns, ratio: 0.5).splitting([.second], .rows, ratio: 0.25)
        #expect(
            region.zones(in: area).map(\.rect) == [
                CGRect(x: 0, y: 0, width: 500, height: 600),
                CGRect(x: 500, y: 0, width: 500, height: 150),
                CGRect(x: 500, y: 150, width: 500, height: 450),
            ])
        #expect(region.dividers(in: area).map(\.position) == [500, 150])
    }

    @Test func movingDividerLeavesOtherLinesInPlace() {
        // Columns at 500 and 750; the second also has rows with a column inside, at 600.
        let nested = Region.split(.rows, ratio: 0.5, .zone, .split(.columns, ratio: 0.4, .zone, .zone))
        let region = Region.split(.columns, ratio: 0.5, .zone, .split(.columns, ratio: 0.5, nested, .zone))
        #expect(region.dividers(in: area).map(\.position) == [500, 750, 300, 600])
        let moved = region.movingDivider([], to: 0.2, in: area)
        #expect(moved.dividers(in: area).map(\.position) == [200, 750, 300, 600])
    }

    @Test func dividerCannotCrossNeighbours() {
        let region = Region.split(
            .columns, ratio: 0.5, .split(.columns, ratio: 0.5, .zone, .zone), .split(.columns, ratio: 0.5, .zone, .zone)
        )
        #expect(region.limits(ofDivider: [], in: area) == 330...670)
        #expect(region.limits(ofDivider: [.first], in: area) == 80...420)
    }

    /// Both lines of three columns, created in either order.
    @Test(arguments: [
        (Region.split(.columns, ratio: 0.2, .zone, .split(.columns, ratio: 0.7, .zone, .zone)), Region.Path([])),
        (.split(.columns, ratio: 0.2, .zone, .split(.columns, ratio: 0.7, .zone, .zone)), [.second]),
        (.split(.columns, ratio: 0.6, .split(.columns, ratio: 0.7, .zone, .zone), .zone), []),
        (.split(.columns, ratio: 0.6, .split(.columns, ratio: 0.7, .zone, .zone), .zone), [.first]),
    ])
    func distributingThreeColumnsGivesThirds(region: Region, path: Region.Path) {
        let positions = region.distributing(path).dividers(in: CGRect(x: 0, y: 0, width: 900, height: 600)).map(
            \.position)
        #expect(positions.sorted() == [300, 600])
    }

    @Test func distributingLeavesOtherAxisAlone() {
        let rows = Region.split(.rows, ratio: 0.3, .zone, .split(.columns, ratio: 0.2, .zone, .zone))
        let region = Region.split(.columns, ratio: 0.2, .zone, rows)
        #expect(region.distributing([]) == .split(.columns, ratio: 0.5, .zone, rows))
        #expect(
            region.distributing([.second, .second])
                == .split(
                    .columns, ratio: 0.2, .zone,
                    .split(.rows, ratio: 0.3, .zone, .split(.columns, ratio: 0.5, .zone, .zone))))
    }

    @Test func removingDividerMergesItsRegion() {
        let region = Region.zone.splitting([], .columns, ratio: 0.5).splitting([.second], .rows, ratio: 0.5)
        #expect(region.removingDivider([.second]) == .split(.columns, ratio: 0.5, .zone, .zone))
        #expect(region.removingDivider([]) == .zone)
    }

    @Test func snapsToFractionsGuidesAndLimits() {
        func ratio(_ x: CGFloat, guides: [CGFloat] = []) -> CGFloat? {
            DividerSnap.ratio(at: x, axis: .columns, region: area, guides: guides)
        }
        #expect(ratio(507) == 0.5)
        #expect(ratio(330) == CGFloat(1) / 3)
        #expect(ratio(420) == 0.42)
        #expect(ratio(424, guides: [420]) == 0.42)
        #expect(ratio(5) == 0.08)
        #expect(DividerSnap.ratio(at: 50, axis: .columns, region: CGRect(x: 0, y: 0, width: 100, height: 100)) == nil)
    }
}

@Suite struct ConfigTests {
    @Test func roundTrips() throws {
        #expect(try Config.decode(Config.standard.encoded()) == .standard)
    }

    @Test func oldFilesUseGapAsMargin() throws {
        let config = try Config.decode(Data(#"{"version":1,"gap":12,"layouts":[]}"#.utf8))
        #expect(config.spacing == Spacing(gap: 12, margin: 12))
        #expect(config.arrowModifiers == [.control, .option])
    }

    @Test(arguments: [
        (#"{"version":2,"gap":8,"layouts":[]}"#, Config.Invalid.version(2)),
        (#"{"version":1,"gap":8,"layouts":[{"trigger":[],"root":"zone"}]}"#, .emptyTrigger),
        (
            #"{"version":1,"gap":8,"layouts":[{"trigger":["shift"],"root":"zone"},{"trigger":["shift"],"root":"zone"}]}"#,
            .duplicateTrigger
        ),
        (
            #"{"version":1,"gap":8,"layouts":[{"trigger":["shift"],"root":{"split":"rows","ratio":1,"first":"zone","second":"zone"}}]}"#,
            .ratio(1)
        ),
    ])
    func rejectsInvalid(json: String, expected: Config.Invalid) {
        #expect(throws: expected) { try Config.decode(Data(json.utf8)) }
    }
}

@Suite struct DirectionTests {
    private let area = CGRect(x: 0, y: 0, width: 1000, height: 1000), none = Spacing(gap: 0, margin: 0)
    /// 0: left column. 1 and 2: right column, split at 30%.
    private let layout = Layout(
        trigger: [.command],
        root:
            .split(.columns, ratio: 0.5, .zone, .split(.rows, ratio: 0.3, .zone, .zone)))

    private func go(_ x: CGFloat, _ y: CGFloat, _ direction: Direction) -> Int? {
        layout.zoneIndex(from: CGPoint(x: x, y: y), toward: direction, in: area, spacing: none)
    }

    @Test func goesToNeighbourSharingMostEdge() {
        #expect(go(250, 500, .right) == 2)
        #expect(go(750, 650, .up) == 1)
        #expect(go(750, 150, .down) == 2)
        #expect(go(750, 150, .left) == 0)
    }

    @Test func staysWhenThereIsNoNeighbour() {
        #expect(go(250, 500, .left) == 0)
        #expect(go(250, 500, .up) == 0)
        #expect(go(-300, 500, .left) == 0)
    }
}

@Suite struct SizeMemoryTests {
    private let original = CGSize(width: 600, height: 300), placed = CGSize(width: 1200, height: 900)

    @Test func remembersUntilResizedOrForgotten() {
        var memory = PlacementMemory()
        let accepted = CGRect(origin: .zero, size: placed)
        memory.record(1, .init(original: original, target: accepted, accepted: accepted, trigger: [.command]))
        #expect(memory.placement(of: 1, currentFrame: accepted) != nil)
        #expect(memory.placement(of: 1, currentFrame: accepted.offsetBy(dx: 50, dy: 0)) == nil)
        #expect(memory.original(of: 1, currentSize: placed) == original)
        #expect(memory.original(of: 1, currentSize: CGSize(width: 1000, height: 900)) == nil)
        #expect(memory.original(of: 2, currentSize: placed) == nil)
        memory.forget(1)
        #expect(memory.original(of: 1, currentSize: placed) == nil)
    }

    @Test func restoredWindowStaysUnderPointer() {
        let visible = CGRect(x: 0, y: 0, width: 4000, height: 1000)
        let current = CGRect(x: 1000, y: 100, width: 1200, height: 900)
        let frame = Geometry.restoredFrame(
            size: original, current: current, pointer: CGPoint(x: 1900, y: 110), visible: visible)
        #expect(frame == CGRect(x: 1450, y: 100, width: 600, height: 300))
    }
}

@Suite struct GeometryTests {
    @Test func flipHandlesScreenAbovePrimary() {
        let above = CGRect(x: 0, y: 800, width: 500, height: 400)
        let flipped = Geometry.flip(above, primaryScreenHeight: 800)
        #expect(flipped == CGRect(x: 0, y: -400, width: 500, height: 400))
        #expect(Geometry.flip(flipped, primaryScreenHeight: 800) == above)
    }

    @Test func oversizedWindowStaysOnScreen() {
        let origin = Geometry.fallbackOrigin(
            size: CGSize(width: 700, height: 300),
            zone: CGRect(x: 504, y: 32, width: 488, height: 760), visible: main.visibleFrame)
        #expect(origin == CGPoint(x: 300, y: 32))
    }
}

@Suite struct DragSessionTests {
    @Test func dropsInZoneUnderPointer() {
        var session = dragging()
        session.update(pointer: CGPoint(x: 900, y: 300), modifiers: [.command], screens: [main])
        #expect(session.overlay?.zoneIndex == 1)
        let drop = session.mouseUp()
        #expect(drop?.frame == CGRect(x: 504, y: 32, width: 488, height: 760))
        #expect(session.state == .idle)
    }

    @Test func resizingIsNotDragging() {
        var session = DragSession(layouts: [halves], spacing: Spacing(gap: 8, margin: 8))
        session.mouseDown(windowFrame: window)
        // Resizing from the left edge moves the origin and changes the width.
        for step in 1...3 {
            let d = CGFloat(step * 10)
            session.windowFrameChanged(to: CGRect(x: 100 - d, y: 100, width: 300 + d, height: 200))
        }
        session.update(pointer: .zero, modifiers: [.command], screens: [main])
        #expect(session.overlay == nil)
    }

    @Test func restoredSizeStillCountsAsDragging() {
        var session = DragSession(layouts: [halves], spacing: Spacing(gap: 8, margin: 8))
        session.mouseDown(windowFrame: window)
        session.windowFrameChanged(to: CGRect(x: 110, y: 110, width: 500, height: 400))
        session.windowFrameChanged(to: CGRect(x: 120, y: 110, width: 500, height: 400))
        #expect(session.state == .dragging)
    }

    @Test func releasingKeyCancelsButDragContinues() {
        var session = dragging()
        let point = CGPoint(x: 100, y: 300)
        session.update(pointer: point, modifiers: [.command], screens: [main])
        session.update(pointer: point, modifiers: [], screens: [main])
        #expect(session.overlay == nil)
        session.update(pointer: point, modifiers: [.command], screens: [main])
        #expect(session.overlay != nil)
        session.update(pointer: point, modifiers: [], screens: [main])
        #expect(session.mouseUp() == nil)
    }

    @Test func switchingKeySwitchesLayout() {
        var session = dragging()
        let point = CGPoint(x: 100, y: 300)
        session.update(pointer: point, modifiers: [.command], screens: [main])
        session.update(pointer: point, modifiers: [.shift], screens: [main])
        #expect(session.overlay?.layout == full)
    }

    private static let thirds = Config.standard.layouts[0]

    private func showingThirds(extra: [Layout] = []) -> DragSession {
        var session = DragSession(layouts: [Self.thirds] + extra, spacing: Spacing(gap: 8, margin: 8))
        session.mouseDown(windowFrame: window)
        session.windowFrameChanged(to: window.offsetBy(dx: 5, dy: 0))
        session.update(pointer: CGPoint(x: 100, y: 300), modifiers: [.command], screens: [main, left])
        return session
    }

    @Test func secondKeyExtendsOverSeveralZones() {
        var session = showingThirds()
        let middle = CGPoint(x: 500, y: 300)
        session.update(pointer: CGPoint(x: 100, y: 300), modifiers: [.command, .shift], screens: [main])
        #expect(session.overlay?.selection == [0])
        session.update(pointer: middle, modifiers: [.command, .shift], screens: [main])
        #expect(session.overlay?.selection == [0, 1])
        let frames = Self.thirds.windowFrames(in: main.visibleFrame, spacing: session.spacing)
        #expect(session.mouseUp()?.frame == frames[0].union(frames[1]))
    }

    @Test func releasingSecondKeyReturnsToOneZone() {
        var session = showingThirds()
        session.update(pointer: CGPoint(x: 900, y: 300), modifiers: [.command, .shift], screens: [main])
        #expect(session.overlay?.selection == [0, 1, 2])
        session.update(pointer: CGPoint(x: 900, y: 300), modifiers: [.command], screens: [main])
        #expect(session.overlay?.selection == [2])
        #expect(session.overlay?.anchor == nil)
    }

    @Test func layoutForTheCombinationWins() {
        let combo = Layout(trigger: [.command, .shift], root: .zone)
        var session = showingThirds(extra: [combo])
        session.update(pointer: CGPoint(x: 500, y: 300), modifiers: [.command, .shift], screens: [main])
        #expect(session.overlay?.layout == combo)
    }

    @Test func combinationWithoutVisibleLayoutDoesNothing() {
        var session = dragging()
        session.update(pointer: CGPoint(x: 100, y: 300), modifiers: [.shift, .command], screens: [main])
        #expect(session.overlay == nil)
    }

    @Test func extendingRestartsOnAnotherScreen() {
        var session = showingThirds()
        session.update(pointer: CGPoint(x: 100, y: 300), modifiers: [.command, .shift], screens: [main, left])
        session.update(pointer: CGPoint(x: -10, y: 300), modifiers: [.command, .shift], screens: [main, left])
        #expect(session.overlay?.selection == [2])
    }

    /// Left split at 50% and right at 30%: joining two diagonal zones pulls in all of them.
    @Test func irregularSelectionGrowsToWholeZones() {
        let layout = Layout(
            trigger: [.command],
            root: .split(
                .columns, ratio: 0.5,
                .split(.rows, ratio: 0.5, .zone, .zone), .split(.rows, ratio: 0.3, .zone, .zone)))
        let area = CGRect(x: 0, y: 0, width: 1000, height: 1000)
        let none = Spacing(gap: 0, margin: 0)
        #expect(layout.zones(from: 0, to: 1, in: area, spacing: none) == [0, 1])
        #expect(layout.zones(from: 0, to: 2, in: area, spacing: none) == [0, 1, 2, 3])
    }

    @Test func overlayFollowsPointerToOtherScreen() {
        var session = dragging()
        session.update(pointer: CGPoint(x: 100, y: 300), modifiers: [.command], screens: [main, left])
        session.update(pointer: CGPoint(x: -400, y: 300), modifiers: [.command], screens: [main, left])
        #expect(session.overlay?.screen == left)
        #expect(session.overlay?.zoneIndex == 0)
    }

    @Test func clickWithoutWindowDoesNothing() {
        var session = DragSession(layouts: [halves], spacing: Spacing(gap: 8, margin: 8))
        session.mouseDown(windowFrame: nil)
        session.windowFrameChanged(to: window)
        session.update(pointer: .zero, modifiers: [.command], screens: [main])
        #expect(session.mouseUp() == nil)
    }
}
