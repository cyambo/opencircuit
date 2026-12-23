import Foundation
import OpenCircuitKit

// ExportCategory — the kinds of data the export screen lets the user leave out of a file.
//
// A category that is left out keeps its section in the file with no rows, so the CSV's positional
// layout does not move, and `meta.excludedData` names it, so an empty section cannot be read as
// "nothing was recorded".
enum ExportCategory: String, CaseIterable, Identifiable, Sendable {
    case heartRate
    case hrv
    case bloodOxygen
    case respiratoryRate
    case skinTemperature
    case steps
    case sleep
    case naps
    case syncDiagnostics

    var id: String { rawValue }

    static let all = Set(allCases)

    var label: String {
        switch self {
        case .heartRate:       return String(localized: "Heart rate")
        case .hrv:             return String(localized: "HRV")
        case .bloodOxygen:     return String(localized: "Blood oxygen")
        case .respiratoryRate: return String(localized: "Respiratory rate")
        case .skinTemperature: return String(localized: "Skin temperature")
        case .steps:           return String(localized: "Steps")
        case .sleep:           return String(localized: "Sleep")
        case .naps:            return String(localized: "Naps")
        case .syncDiagnostics: return String(localized: "Sync diagnostics")
        }
    }

    /// The category a stored sample kind belongs to, nil for a kind no export carries.
    init?(sampleKind: MetricKind) {
        switch sampleKind {
        case .heartRate:       self = .heartRate
        case .hrvSDNN:         self = .hrv
        case .spo2:            self = .bloodOxygen
        case .respiratoryRate: self = .respiratoryRate
        case .temperature:     self = .skinTemperature
        default:               return nil
        }
    }

    // MARK: - The saved choice

    /// The screen stores what was turned OFF, so a category added later starts out included.
    static let excludedDefaultsKey = "export.excludedData.v1"

    /// The saved choice, for callers that are not a view (the Shortcuts action).
    static func saved(_ defaults: UserDefaults = .standard) -> Set<ExportCategory> {
        included(excluded: defaults.string(forKey: excludedDefaultsKey) ?? "")
    }

    static func included(excluded stored: String) -> Set<ExportCategory> {
        all.subtracting(stored.split(separator: ",").compactMap { ExportCategory(rawValue: String($0)) })
    }

    static func excludedStorage(included: Set<ExportCategory>) -> String {
        excludedNames(included: included).joined(separator: ",")
    }

    /// Raw values of the categories NOT in `included`, in declaration order.
    static func excludedNames(included: Set<ExportCategory>) -> [String] {
        allCases.filter { !included.contains($0) }.map(\.rawValue)
    }
}
