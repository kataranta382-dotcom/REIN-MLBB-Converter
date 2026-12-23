import SwiftUI

/// Reusable editor for catalog display labels. Saving changes only the local
/// presentation names; it does not rewrite source metadata or game identifiers.
struct REINCatalogNameEditor: View {
    @Environment(\.presentationMode) private var presentationMode
    @State private var heroName: String
    @State private var skinName: String

    let title: String
    let onSave: (String, String) -> Void

    init(
        title: String,
        heroName: String,
        skinName: String,
        onSave: @escaping (String, String) -> Void
    ) {
        self.title = title
        _heroName = State(initialValue: heroName)
        _skinName = State(initialValue: skinName)
        self.onSave = onSave
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("HERO DISPLAY NAME")) {
                    TextField("Hero name", text: $heroName)
                        .textInputAutocapitalization(.words)
                }
                Section(header: Text("SKIN DISPLAY NAME")) {
                    TextField("Skin name", text: $skinName)
                        .textInputAutocapitalization(.words)
                }
                Section {
                    Text("These labels are saved on this device. Original catalog IDs, download URLs, ZIP filenames and game metadata remain unchanged.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(
                leading: Button("CANCEL") {
                    presentationMode.wrappedValue.dismiss()
                },
                trailing: Button("SAVE") {
                    onSave(heroName, skinName)
                    presentationMode.wrappedValue.dismiss()
                }
            )
        }
        .preferredColorScheme(.dark)
    }
}
