import Foundation

/// The optional HRV quality filter (off by default): Apple Health gets only the readings whose ring
/// signal-quality score (`BulkRecord.confidence`) is high. The app's own store keeps every reading.
///
/// The VALUE is never looked at, so a well-measured low or high comes through. A ring reading with no
/// recorded score (one synced before scores were kept) is left out, so a backlog waiting for Health
/// can't arrive unfiltered. A device that reports no score (the Helio Strap) is not filtered.
///
/// 🟡 One wearer's Gen 2 Air (FR04.012), against their watch's RMSSD: of 230 scored readings, the 196
/// at 9 or more had a median of 7 ms with 1 % above 30 ms; readings below 9 ran far higher. Almost no
/// awake reading scored that high, so this leaves little daytime HRV.
public enum HRVExportFilter {
    public static let minimumScore = 9

    /// Splits `pending` into what to write and the HRV readings to leave out of Health. Other metrics
    /// are always in `kept`.
    public static func split(_ pending: [QuantitySample], scores: [Int: Int], requiresScore: Bool)
        -> (kept: [QuantitySample], skipped: [QuantitySample]) {
        var kept: [QuantitySample] = [], skipped: [QuantitySample] = []
        for sample in pending {
            let score = scores[Scores.key(for: sample.start)]
            if sample.kind == .hrvSDNN, score.map({ $0 < minimumScore }) ?? requiresScore {
                skipped.append(sample)
            } else {
                kept.append(sample)
            }
        }
        return (kept, skipped)
    }

    /// The ring's quality score per HRV reading. `StoredSample` has no column for it, and adding one
    /// is a schema migration, so it is kept beside the store in `UserDefaults`.
    public struct Scores {
        static let defaultsKey = "health.hrv.qualityScores.v1"
        /// The raw sample retention.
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

        /// Remember the score of every HRV reading in `records`. Recorded whether or not the filter
        /// is on, so turning it on also judges what is already waiting.
        public func record(_ records: [BulkRecord], epoch: Int = Command.syncEpoch, now: Date = Date()) {
            let new = records.compactMap { record -> (Int, Int)? in
                guard record.measuredHRVRMSSD != nil, let score = record.confidence else { return nil }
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
