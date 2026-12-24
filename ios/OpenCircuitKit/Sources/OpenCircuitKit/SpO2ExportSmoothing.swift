import Foundation

/// The optional SpO₂ smoothing (off by default): instead of every reading, Apple Health gets one value
/// per half hour, the average of the readings of the two hours up to it. The app's own store keeps
/// every reading.
///
/// An average, not a score or value cutoff: every reading counts, so a single stray one is softened
/// and a low that lasts stays low. A brief drop is softened too.
public enum SpO2ExportSmoothing {
    /// How far back each value's average reaches.
    public static let window: TimeInterval = 2 * 3600
    /// One value at most per this long.
    public static let interval: TimeInterval = 30 * 60

    public struct Plan: Equatable {
        /// What to write, oldest first, each stamped at the last reading of its half hour.
        public var samples: [QuantitySample] = []
        /// The raw readings this pass accounts for, so the Health watermark moves past them once
        /// `samples` has saved.
        public var consumed: [QuantitySample] = []
        public init() {}
    }

    /// `pending` is what Health has not had yet; `history` is the stored readings around it, which the
    /// average reaches back into. A half hour is planned once a later reading exists, so it is final.
    public static func plan(_ pending: [QuantitySample], history: [QuantitySample]) -> Plan {
        var plan = Plan()
        let readings = pending.filter { $0.kind == .spo2 }.sorted { $0.start < $1.start }
        guard let newest = readings.last else { return plan }
        let complete = readings.filter { slot($0.start) < slot(newest.start) }
        plan.consumed = complete
        let all = history.filter { $0.kind == .spo2 }
        for (_, group) in Dictionary(grouping: complete, by: { slot($0.start) }).sorted(by: { $0.key < $1.key }) {
            guard let last = group.last else { continue }
            let from = last.start.addingTimeInterval(-window)
            let averaged = all.filter { $0.start > from && $0.start <= last.start }
            let values = (averaged.isEmpty ? group : averaged).map(\.value)
            let mean = values.reduce(0, +) / Double(values.count)
            // Whole percent, as the device reports it (the stored value is a 0…1 fraction).
            plan.samples.append(QuantitySample(kind: .spo2, start: last.start,
                                               value: (mean * 100).rounded() / 100))
        }
        return plan
    }

    private static func slot(_ date: Date) -> Int {
        Int((date.timeIntervalSince1970 / interval).rounded(.down))
    }
}
