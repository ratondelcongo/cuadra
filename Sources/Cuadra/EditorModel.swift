import CuadraCore
import Observation

/// The editor's working copy. Nothing is written until the user saves.
@MainActor
@Observable
final class EditorModel {
    private(set) var config: Config
    var modifier = Modifier.command
    var axis = Axis.columns
    var error: String?
    private var history: [(modifier: Modifier, config: Config)] = []

    init(config: Config) { self.config = config }

    var region: Region { config[[modifier]] }
    /// When false, the key shows nothing while dragging.
    var isActive: Bool { config.hasLayout([modifier]) }

    func setActive(_ active: Bool) {
        guard active != isActive else { return }
        checkpoint()
        if active { set(.zone) } else { config.removeLayout([modifier]) }
    }

    var canUndo: Bool { !history.isEmpty }

    var spacing: Spacing {
        get { config.spacing }
        set { config.spacing = newValue }
    }

    /// Records the current state for undo. A whole drag counts as one step.
    func checkpoint() { history.append((modifier, config)) }

    /// Drops the last checkpoint if nothing changed, for example after a click without a drag.
    func dropUnchangedCheckpoint() {
        if history.last?.config == config { history.removeLast() }
    }

    func set(_ region: Region) { config[[modifier]] = region }

    func change(_ region: Region) {
        guard region != self.region else { return }
        checkpoint()
        set(region)
    }

    func undo() {
        guard let last = history.popLast() else { return }
        modifier = last.modifier
        config = last.config
    }
}
