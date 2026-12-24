import Foundation

/// The optional SpO₂ trend export (off by default): instead of every reading, Apple Health gets each
/// day's median while asleep and median while awake. The app's own store keeps every reading.
///
/// A median, not a score or value cutoff: a few stray readings don't move it, and a change in the
/// usual level does. A drop shorter than about half of a group's readings does NOT show.
public enum SpO2ExportSmoothing {
    /// Fewer readings than this make no value: two or three readings are not a day's level.
    public static let minimumReadings = 5
    /// A day is planned once this long after it ended, so the night that began that evening is known.
    public static let settleAfterDayEnd: TimeInterval = 12 * 3600

    public struct Plan: Equatable {
        /// What to write: up to two per day, each stamped at its group's last reading.
        public var samples: [QuantitySample] = []
        /// The raw readings this pass accounts for, so the Health watermark moves past them once
        /// `samples` has saved.
        public var consumed: [QuantitySample] = []
        public init() {}
    }

    /// `inBed` is the recorded in-bed windows; a reading inside one counts as asleep. A day is planned
    /// only after `settleAfterDayEnd` AND once a later day's reading shows it has been synced.
    public static func plan(_ pending: [QuantitySample], inBed: [DateInterval], now: Date,
                            calendar: Calendar = .current) -> Plan {
        var plan = Plan()
        let readings = pending.filter { $0.kind == .spo2 }.sorted { $0.start < $1.start }
        guard let newest = readings.last?.start else { return plan }
        let newestDay = calendar.startOfDay(for: newest)
        let days = Dictionary(grouping: readings) { calendar.startOfDay(for: $0.start) }
        for day in days.keys.sorted() {
            guard day < newestDay,
                  let end = calendar.date(byAdding: .day, value: 1, to: day),
                  now >= end.addingTimeInterval(settleAfterDayEnd) else { break }
            let group = days[day] ?? []
            plan.consumed += group
            let asleep = group.filter { reading in inBed.contains { $0.contains(reading.start) } }
            let awake = group.filter { reading in !inBed.contains { $0.contains(reading.start) } }
            plan.samples += [asleep, awake].compactMap(median).sorted { $0.start < $1.start }
        }
        return plan
    }

    private static func median(_ group: [QuantitySample]) -> QuantitySample? {
        guard group.count >= minimumReadings, let last = group.last else { return nil }
        let values = group.map(\.value).sorted()
        let middle = values.count / 2
        let value = values.count.isMultiple(of: 2) ? (values[middle - 1] + values[middle]) / 2 : values[middle]
        // Whole percent, as the device reports it (the stored value is a 0…1 fraction).
        return QuantitySample(kind: .spo2, start: last.start, value: (value * 100).rounded() / 100)
    }
}
