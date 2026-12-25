import XCTest
@testable import OpenCircuitKit

final class HRVExportFilterTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func sample(_ kind: MetricKind, _ minute: Double, _ value: Double) -> QuantitySample {
        QuantitySample(kind: kind, start: start.addingTimeInterval(minute * 60), value: value)
    }
    private func score(_ s: QuantitySample) -> Int { HRVExportFilter.Scores.key(for: s.start) }

    func testOnlyTheScoreDecidesAndOnlyForHRV() {
        let low = sample(.hrvSDNN, 0, 3), spike = sample(.hrvSDNN, 5, 90)
        let unscored = sample(.hrvSDNN, 10, 60), heart = sample(.heartRate, 5, 80)
        let pending = [low, spike, unscored, heart], scores = [score(low): 9, score(spike): 8]
        let ring = HRVExportFilter.split(pending, scores: scores, requiresScore: true)
        XCTAssertEqual(ring.kept, [low, heart])
        XCTAssertEqual(ring.skipped, [spike, unscored])
        let strap = HRVExportFilter.split(pending, scores: scores, requiresScore: false)
        XCTAssertEqual(strap.kept, [low, unscored, heart])
    }
}
