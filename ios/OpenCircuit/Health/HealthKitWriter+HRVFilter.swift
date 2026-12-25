import Foundation

/// The optional HRV quality filter's switch (`HRVExportFilter`). Off by default.
enum HRVFilterDefaults {
    static let isOnKey = "health.hrv.qualityFilter.v1"

    static func isOn(_ defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: isOnKey)
    }
}

enum HRVFilterCopy {
    static let switchTitle = String(localized: "Only send high-quality HRV")

    static let switchFooter = String(localized: "Sends Apple Health only the HRV readings the ring rates high for signal quality, whatever their value. Few daytime readings get through. OpenCircuit keeps every reading while this is on, and nothing already in Apple Health changes.")
}
