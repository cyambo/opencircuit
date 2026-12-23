import Foundation
import HealthKit
import OpenCircuitKit

/// The optional SpO₂ export smoothing's two settings. Off by default.
enum SpO2SmoothingDefaults {
    static let isOnKey = "health.spo2.smoothing.v1"
    static let minimumScoreKey = "health.spo2.smoothing.minimumScore.v1"

    static func isOn(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: isOnKey)
    }

    static func minimumScore(_ defaults: UserDefaults = .standard) -> Int {
        defaults.object(forKey: minimumScoreKey) as? Int ?? SpO2ExportSmoothing.defaultMinimumScore
    }
}

enum SpO2SmoothingCopy {
    static let switchTitle = String(localized: "Smooth blood oxygen")

    static func minimumScore(_ score: Int) -> String {
        String(localized: "Minimum signal quality: \(String(score))")
    }

    static let switchFooter = String(localized: "Writes at most one blood oxygen value to Apple Health every 30 minutes, leaving out readings your ring scored as poor signal. Daytime readings often score poorly, so few may get through. OpenCircuit keeps every reading, and nothing already in Apple Health changes.")
}

extension HealthKitWriter {
    private static let smoothedSpO2Type = HKQuantityType(.oxygenSaturation)

    static func smoothedSpO2Sample(_ s: QuantitySample, device: HKDevice?) -> HKQuantitySample? {
        HKQuantitySample(type: Self.smoothedSpO2Type,
                         quantity: HKQuantity(unit: unit(for: .spo2), doubleValue: s.value),
                         start: s.start, end: s.end, device: device,
                         metadata: HealthAlgorithmVersion.spo2Smoothing.tagging())
    }

    /// The SpO₂ part of `flushScalars` with smoothing on. The watermark moves over the RAW readings
    /// the pass accounted for, and only when every planned sample saved.
    func writeSmoothedSpO2(_ pending: [QuantitySample], store: LocalStore, device: SyncDeviceID,
                           into outcome: inout ScalarWriteOutcome) async {
        let plan = SpO2ExportSmoothing.plan(pending,
                                            scores: SpO2ExportSmoothing.QualityScores().all(),
                                            minimumScore: SpO2SmoothingDefaults.minimumScore())
        guard !plan.consumed.isEmpty else { return }
        if !plan.samples.isEmpty {
            let result = await write(plan.samples, timeline: device, sample: Self.smoothedSpO2Sample)
            outcome.written += result.written
            outcome.failed.formUnion(result.failed)
            guard result.failed.isEmpty else { return }
        }
        try? store.markHealthWritten(plan.consumed, device: device)
    }
}
