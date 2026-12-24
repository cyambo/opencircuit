import XCTest
@testable import OpenCircuitKit

final class SpO2ExportSmoothingTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()
    /// A UTC midnight.
    private let day = Date(timeIntervalSince1970: 1_800_057_600)

    private func reading(_ hour: Double, _ percent: Double) -> QuantitySample {
        QuantitySample(kind: .spo2, start: day.addingTimeInterval(hour * 3600), value: percent / 100)
    }
    private func plan(_ pending: [QuantitySample], inBed: [DateInterval] = [], nowHour: Double) -> SpO2ExportSmoothing.Plan {
        SpO2ExportSmoothing.plan(pending, inBed: inBed, now: day.addingTimeInterval(nowHour * 3600),
                                 calendar: calendar)
    }
    private var night: DateInterval { DateInterval(start: day, duration: 6 * 3600) }

    func testOneMedianAsleepAndOneAwake() {
        let asleep = [99, 98, 80, 99, 98].enumerated().map { reading(1 + Double($0.offset) / 10, Double($0.element)) }
        let awake = [89, 76, 90, 91, 88].enumerated().map { reading(10 + Double($0.offset) / 10, Double($0.element)) }
        let result = plan(asleep + awake + [reading(25, 97)], inBed: [night], nowHour: 36)
        XCTAssertEqual(result.samples.map(\.value), [0.98, 0.89])
        XCTAssertEqual(result.consumed, asleep + awake)
    }

    func testASustainedDropMovesTheMedian() {
        let readings = [84, 83, 85, 84, 97].enumerated().map { reading(10 + Double($0.offset), Double($0.element)) }
        XCTAssertEqual(plan(readings + [reading(25, 97)], nowHour: 36).samples.map(\.value), [0.84])
    }

    func testADayIsHeldUntilItHasSettledAndALaterReadingExists() {
        let readings = (0..<5).map { reading(10 + Double($0), 97) }
        XCTAssertEqual(plan(readings + [reading(25, 97)], nowHour: 35), SpO2ExportSmoothing.Plan())
        XCTAssertEqual(plan(readings, nowHour: 48), SpO2ExportSmoothing.Plan())
    }

    func testTooFewReadingsWriteNothingButAreAccountedFor() {
        let result = plan([reading(10, 97), reading(25, 97)], nowHour: 36)
        XCTAssertTrue(result.samples.isEmpty)
        XCTAssertEqual(result.consumed, [reading(10, 97)])
    }
}
