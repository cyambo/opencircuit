import XCTest
@testable import OpenCircuitKit

final class SpO2ExportSmoothingTests: XCTestCase {
    /// A half-hour boundary.
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func reading(_ minute: Double, _ percent: Double) -> QuantitySample {
        QuantitySample(kind: .spo2, start: start.addingTimeInterval(minute * 60), value: percent / 100)
    }

    func testOneValuePerHalfHourAveragingTheTwoHoursBeforeIt() {
        let readings = [reading(5, 98), reading(20, 90), reading(40, 97), reading(65, 99)]
        let plan = SpO2ExportSmoothing.plan(readings, history: readings)
        XCTAssertEqual(plan.samples, [reading(20, 94), reading(40, 95)])
        XCTAssertEqual(plan.consumed, Array(readings.prefix(3)))
    }

    func testReadingsAlreadyWrittenStillCountAndOlderOnesDoNot() {
        let pending = [reading(200, 90), reading(240, 97)]
        let history = [reading(60, 70), reading(120, 98)] + pending
        XCTAssertEqual(SpO2ExportSmoothing.plan(pending, history: history).samples, [reading(200, 94)])
    }

    func testALowThatLastsStaysLow() {
        let readings = (0..<9).map { reading(Double($0) * 30, 84) }
        XCTAssertEqual(Set(SpO2ExportSmoothing.plan(readings, history: readings).samples.map(\.value)), [0.84])
    }

    func testTheNewestHalfHourWaits() {
        let readings = [reading(5, 98), reading(20, 97)]
        XCTAssertEqual(SpO2ExportSmoothing.plan(readings, history: readings), SpO2ExportSmoothing.Plan())
    }
}
