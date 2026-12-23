import XCTest
@testable import OpenCircuitKit

final class SpO2ExportSmoothingTests: XCTestCase {
    /// A half-hour boundary.
    private let t0 = Date(timeIntervalSince1970: 1_800_000)

    private func reading(_ minute: Double, _ percent: Double) -> QuantitySample {
        QuantitySample(kind: .spo2, start: t0.addingTimeInterval(minute * 60), value: percent / 100)
    }
    private func scores(_ pairs: [(Double, Int)]) -> [Int: Int] {
        Dictionary(uniqueKeysWithValues: pairs.map {
            (SpO2ExportSmoothing.QualityScores.key(for: t0.addingTimeInterval($0.0 * 60)), $0.1)
        })
    }

    func testAveragesPassingReadingsAndLeavesOutLowScores() {
        let pending = [reading(0, 98), reading(5, 80), reading(10, 96), reading(30, 99)]
        let plan = SpO2ExportSmoothing.plan(pending, scores: scores([(0, 10), (5, 2), (10, 10)]), minimumScore: 4)
        XCTAssertEqual(plan.samples, [reading(10, 97)])
        XCTAssertEqual(plan.consumed, Array(pending.prefix(3)))   // the 30-min window is still open
    }

    func testAWellMeasuredLowComesThrough() {
        let pending = [reading(0, 82), reading(5, 80), reading(30, 99)]
        let plan = SpO2ExportSmoothing.plan(pending, scores: scores([(0, 10), (5, 9)]), minimumScore: 4)
        XCTAssertEqual(plan.samples, [reading(5, 81)])
    }

    func testAReadingWithNoScorePasses() {
        let plan = SpO2ExportSmoothing.plan([reading(0, 84), reading(30, 99)], scores: [:], minimumScore: 4)
        XCTAssertEqual(plan.samples, [reading(0, 84)])
    }

    func testAWindowWithNothingPassingIsConsumedButWritesNothing() {
        let plan = SpO2ExportSmoothing.plan([reading(0, 84), reading(30, 99)], scores: scores([(0, 1)]),
                                            minimumScore: 4)
        XCTAssertTrue(plan.samples.isEmpty)
        XCTAssertEqual(plan.consumed, [reading(0, 84)])
    }

    func testNothingIsPlannedFromOneOpenWindow() {
        XCTAssertEqual(SpO2ExportSmoothing.plan([reading(0, 98), reading(29, 97)], scores: [:], minimumScore: 4),
                       SpO2ExportSmoothing.Plan())
    }
}
