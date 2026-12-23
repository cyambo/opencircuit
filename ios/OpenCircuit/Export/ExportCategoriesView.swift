import SwiftUI

/// Picks which kinds of data go into an export file. Reached from the Data Export screen.
struct ExportCategoriesView: View {
    @AppStorage(ExportCategory.excludedDefaultsKey) private var excluded = ""

    var body: some View {
        Form {
            Section {
                ForEach(ExportCategory.allCases) { category in
                    Toggle(category.label, isOn: binding(for: category))
                }
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    Text("These choices also apply to the Shortcuts export.")
                    Text("Sleep includes each night's own heart rate, skin temperature and SpO₂ figures.")
                    Text("Sync diagnostics contain raw device records, which can hold readings you turned off here.")
                }
            }

            Section {
                Button("Select all") { excluded = "" }
                    .disabled(excluded.isEmpty)
            }
        }
        .navigationTitle("Data to include")
    }

    private func binding(for category: ExportCategory) -> Binding<Bool> {
        Binding(
            get: { ExportCategory.included(excluded: excluded).contains(category) },
            set: { isOn in
                var included = ExportCategory.included(excluded: excluded)
                if isOn { included.insert(category) } else { included.remove(category) }
                excluded = ExportCategory.excludedStorage(included: included)
            })
    }
}
