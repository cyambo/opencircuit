import Foundation

/// Optional smoothing of SpO₂ on its way to Apple Health (off by default).
///
/// Two steps over the readings still waiting for Health. The app's own store is never changed.
///
/// 1. Readings whose ring signal-quality score (`BulkRecord.confidence`, `[6]`) is below a minimum
///    are left out. The VALUE is never looked at, so a well-measured low comes through. A reading
///    with no recorded score (a live read, the Helio Strap) passes.
/// 2. What passes is averaged into at most one sample per half hour.
///
/// 🟡 One wearer's Gen 2 Air night (FR04.012, 2026-12-22/23): still sleeping readings scored mostly
/// 10, while 11 of 12 readings below 90 % scored 1–3. No reference oximeter, so a low score is NOT
/// proof a reading is wrong.
public enum SpO2ExportSmoothing {
    public static let window: TimeInterval = 30 * 60
    public static let defaultMinimumScore = 4

    public struct Plan: Equatable {
        /// What to write: one averaged sample per window with a passing reading, stamped at that
        /// window's last passing reading.
        public var samples: [QuantitySample] = []
        /// The raw readings this pass accounts for, left-out ones included, so the Health watermark
        /// moves past them once `samples` has saved.
        public var consumed: [QuantitySample] = []
        public init() {}
    }

    /// `scores` is keyed by `QualityScores.key(for:)`. A window is planned only once a reading at or
    /// past its end exists, so a half hour still filling up is held for a later flush.
    public static func plan(_ pending: [QuantitySample], scores: [Int: Int], minimumScore: Int) -> Plan {
        var plan = Plan()
        let readings = pending.filter { $0.kind == .spo2 }.sorted { $0.start < $1.start }
        guard let newest = readings.last?.start else { return plan }
        func index(_ date: Date) -> Int { Int((date.timeIntervalSince1970 / window).rounded(.down)) }
        let openWindow = index(newest)
        let groups = Dictionary(grouping: readings.filter { index($0.start) < openWindow }) { index($0.start) }
        for key in groups.keys.sorted() {
            let group = groups[key] ?? []
            plan.consumed += group
            let passing = group.filter { reading in
                guard let score = scores[QualityScores.key(for: reading.start)] else { return true }
                return score >= minimumScore
            }
            guard let last = passing.last else { continue }
            let mean = passing.reduce(0) { $0 + $1.value } / Double(passing.count)
            // Whole percent, as the device reports it (the stored value is a 0…1 fraction).
            plan.samples.append(QuantitySample(kind: .spo2, start: last.start,
                                               value: (mean * 100).rounded() / 100))
        }
        return plan
    }

    /// The ring's quality score per SpO₂ reading. `StoredSample` has no column for it, and adding one
    /// is a schema migration, so it is kept beside the store in `UserDefaults`.
    public struct QualityScores {
        static let defaultsKey = "health.spo2.qualityScores.v1"
        /// The raw sample retention: nothing older can still be waiting.
        static let retention: TimeInterval = 30 * 86_400

        private let defaults: UserDefaults
        public init(_ defaults: UserDefaults = .standard) { self.defaults = defaults }

        public static func key(for date: Date) -> Int { Int(date.timeIntervalSince1970.rounded()) }

        public func all() -> [Int: Int] {
            let stored = defaults.dictionary(forKey: Self.defaultsKey) as? [String: Int] ?? [:]
            return Dictionary(uniqueKeysWithValues: stored.compactMap { key, score in
                Int(key).map { ($0, score) }
            })
        }

        /// Remember the score of every SpO₂ reading in `records`. Recorded whether or not smoothing
        /// is on, so turning it on also judges what is already waiting.
        public func record(_ records: [BulkRecord], epoch: Int = Command.syncEpoch, now: Date = Date()) {
            let new = records.compactMap { record -> (Int, Int)? in
                guard record.spo2Percent != nil, let score = record.confidence else { return nil }
                return (Self.key(for: record.date(epoch: epoch)), score)
            }
            guard !new.isEmpty else { return }
            var merged = all()
            for (key, score) in new { merged[key] = score }
            let floor = Self.key(for: now.addingTimeInterval(-Self.retention))
            let kept = merged.filter { $0.key >= floor }
            defaults.set(Dictionary(uniqueKeysWithValues: kept.map { (String($0.key), $0.value) }),
                         forKey: Self.defaultsKey)
        }
    }
}
