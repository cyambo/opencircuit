import Foundation
import HealthKit
import OpenCircuitKit

/// The optional SpO₂ smoothing's switch. Off by default.
enum SpO2SmoothingDefaults {
    static let isOnKey = "health.spo2.smoothing.v1"

    static func isOn(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: isOnKey)
    }
}

enum SpO2SmoothingCopy {
    static let switchTitle = String(localized: "Smooth blood oxygen")

    static let switchFooter = String(localized: "Writes one blood oxygen value per half hour to Apple Health, the average of the past two hours. Brief drops are softened there. OpenCircuit keeps every reading while this is on, and nothing already in Apple Health changes.")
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
        let history: [QuantitySample]
        if let first = pending.map(\.start).min(), let last = pending.map(\.start).max() {
            history = (try? store.samples(kind: .spo2,
                                          from: first.addingTimeInterval(-SpO2ExportSmoothing.window),
                                          to: last.addingTimeInterval(1))) ?? pending
        } else {
            history = pending
        }
        let plan = SpO2ExportSmoothing.plan(pending, history: history)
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
