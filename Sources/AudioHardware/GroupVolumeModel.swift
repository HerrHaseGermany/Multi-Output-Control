import Foundation

/// A normalized master and per-channel gains. Rebase only after external edits or membership changes.
public struct GroupVolumeModel: Sendable {
    public private(set) var master: Double = 0
    public private(set) var gains: [String: [UInt32: Double]] = [:]
    private var lastAudibleMaster: Double = 1.0 / 16
    public init() {}

    public mutating func synchronize(_ levels: [String: [UInt32: Double]]) {
        // Some USB endpoints quantize scalar levels to 1%. Do not repeatedly
        // rebase gains on the rounded readback of our own writes.
        let expected = targets
        let matches = levels.keys == expected.keys && levels.allSatisfy { uid, channels in
            guard let previous = expected[uid], previous.keys == channels.keys else { return false }
            return channels.allSatisfy { element, value in abs(value - previous[element]!) <= 0.0051 }
        }
        guard !matches else { return }
        master = levels.values.flatMap { $0.values }.max() ?? 0
        if master == 0 {
            let previous = gains
            gains = Dictionary(uniqueKeysWithValues: levels.map { uid, channels in
                (uid, Dictionary(uniqueKeysWithValues: channels.keys.map { element in
                    // Keep muted members at their remembered ratios. A newly joining
                    // zero-level output remains silent until adjusted individually.
                    (element, previous[uid]?[element] ?? (previous.isEmpty ? 1 : 0))
                }))
            })
            if levels.isEmpty { lastAudibleMaster = 1.0 / 16 }
        } else {
            gains = levels.mapValues { $0.mapValues { $0 / master } }
        }
        if master > 0 { lastAudibleMaster = master }
    }

    public mutating func setMaster(_ value: Double) {
        guard value.isFinite else { return }
        if master > 0 { lastAudibleMaster = master }
        master = min(1, max(0, value))
    }

    public mutating func toggleMute() {
        setMaster(master > 0 ? 0 : lastAudibleMaster)
    }

    public var targets: [String: [UInt32: Double]] {
        gains.mapValues { $0.mapValues { min(1, max(0, $0 * master)) } }
    }
}
