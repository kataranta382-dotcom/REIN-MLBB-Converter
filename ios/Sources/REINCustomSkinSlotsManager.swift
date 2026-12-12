import SwiftUI

struct REINUserCustomSkinSlot: Codable, Identifiable {
    var id: String = UUID().uuidString
    var hero: String = ""
    var skin: String = ""
    var category: String = "Custom Skins"
    var imageURL: String? = nil
    var downloadURL: String? = nil
}

/// Local Edit Slots manager inspired by the source app's editable slot workflow.
/// User-created slot metadata remains on-device in AppStorage.
struct REINCustomSkinSlotsManager: View {
    @AppStorage("rein.customSkins.editableSlots.v1") private var storedSlots = "[]"
    @Environment(\.presentationMode) private var presentationMode

    private var slots: [REINUserCustomSkinSlot] {
        guard let data = storedSlots.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([REINUserCustomSkinSlot].self, from: data) else { return [] }
        return decoded
    }

    var body: some View {
        NavigationView {
            List {
                Section {
                    NavigationLink(destination: editor(for: nil)) {
                        Label("ADD NEW SKIN SLOT", systemImage: "plus.circle.fill")
                            .font(.system(size: 12, weight: .black))
                            .foregroundColor(Color(red: 0.96, green: 0.76, blue: 0.29))
                    }
                }

                Section(header: Text("MY EDITABLE SLOTS • \(slots.count)")) {
                    if slots.isEmpty {
                        Text("Wala pang custom slot. Pindutin ang Add New Skin Slot para gumawa ng entry.")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(slots) { slot in
                            NavigationLink(destination: editor(for: slot)) {
                                HStack(spacing: 10) {
                                    slotArtwork(slot.imageURL)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(slot.hero.isEmpty ? "Unknown Hero" : slot.hero)
                                            .font(.system(size: 12, weight: .bold))
                                        Text(slot.skin.isEmpty ? "Unnamed Skin" : slot.skin)
                                            .font(.system(size: 11))
                                            .foregroundColor(.secondary)
                                        Text(slot.downloadURL?.isEmpty == false ? "ZIP LINK SAVED" : "NO ZIP LINK")
                                            .font(.system(size: 8, weight: .black))
                                            .foregroundColor(slot.downloadURL?.isEmpty == false ? .green : .orange)
                                    }
                                }
                                .padding(.vertical, 3)
                            }
                        }
                        .onDelete(perform: deleteSlots)
                    }
                }
            }
            .listStyle(InsetGroupedListStyle())
            .navigationTitle("EDIT SLOTS")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarItems(
                leading: Button("DONE") { presentationMode.wrappedValue.dismiss() },
                trailing: EditButton()
            )
        }
        .preferredColorScheme(.dark)
    }

    private func editor(for slot: REINUserCustomSkinSlot?) -> some View {
        REINCustomSkinSlotEditor(slot: slot) { updated in
            var values = slots
            if let index = values.firstIndex(where: { $0.id == updated.id }) {
                values[index] = updated
            } else {
                values.append(updated)
            }
            save(values)
        }
    }

    private func deleteSlots(at offsets: IndexSet) {
        var values = slots
        values.remove(atOffsets: offsets)
        save(values)
    }

    private func save(_ values: [REINUserCustomSkinSlot]) {
        guard let data = try? JSONEncoder().encode(values),
              let text = String(data: data, encoding: .utf8) else { return }
        storedSlots = text
    }

    @ViewBuilder
    private func slotArtwork(_ rawURL: String?) -> some View {
        if let rawURL, let url = URL(string: rawURL), url.scheme == "https" {
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                } else {
                    slotPlaceholder
                }
            }
            .frame(width: 45, height: 52)
            .clipShape(RoundedRectangle(cornerRadius: 7))
        } else {
            slotPlaceholder
                .frame(width: 45, height: 52)
        }
    }

    private var slotPlaceholder: some View {
        ZStack {
            Color.black.opacity(0.45)
            Image(systemName: "person.crop.square")
                .foregroundColor(.gray)
        }
        .clipShape(RoundedRectangle(cornerRadius: 7))
    }
}

private struct REINCustomSkinSlotEditor: View {
    @Environment(\.presentationMode) private var presentationMode
    @State private var slot: REINUserCustomSkinSlot
    private let isNew: Bool
    let onSave: (REINUserCustomSkinSlot) -> Void

    init(slot: REINUserCustomSkinSlot?, onSave: @escaping (REINUserCustomSkinSlot) -> Void) {
        _slot = State(initialValue: slot ?? REINUserCustomSkinSlot())
        isNew = (slot == nil)
        self.onSave = onSave
    }

    private var canSave: Bool {
        !slot.hero.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !slot.skin.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && validImage(slot.imageURL)
            && validZIP(slot.downloadURL)
    }

    var body: some View {
        Form {
            Section(header: Text("SLOT DETAILS")) {
                TextField("Hero name", text: $slot.hero)
                    .textInputAutocapitalization(.words)
                TextField("Skin name", text: $slot.skin)
                    .textInputAutocapitalization(.words)
                Picker("Category", selection: $slot.category) {
                    ForEach(["Custom Skins", "Meme Skins", "Vulcan Skins", "Backup Slots"], id: \.self) {
                        Text($0).tag($0)
                    }
                }
            }

            Section(header: Text("ARTWORK & DOWNLOAD")) {
                TextField("Preview image URL (optional)", text: optionalText(\.imageURL))
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("Direct ZIP URL (optional)", text: optionalText(\.downloadURL))
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }

            Section {
                Button("SAVE SLOT") {
                    slot.hero = slot.hero.trimmingCharacters(in: .whitespacesAndNewlines)
                    slot.skin = slot.skin.trimmingCharacters(in: .whitespacesAndNewlines)
                    onSave(slot)
                    presentationMode.wrappedValue.dismiss()
                }
                .font(.system(size: 12, weight: .black))
                .foregroundColor(Color(red: 0.92, green: 0.10, blue: 0.16))
                .disabled(!canSave)
            } footer: {
                Text("The catalog entry ID is separate from the game's numeric Skin ID Slot. Enter a valid HTTPS ZIP URL to make the entry downloadable.")
            }
        }
        .navigationTitle(isNew ? "NEW SLOT" : "EDIT SLOT")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarItems(leading: Button("CANCEL") { presentationMode.wrappedValue.dismiss() })
        .preferredColorScheme(.dark)
    }

    private func optionalText(_ keyPath: WritableKeyPath<REINUserCustomSkinSlot, String?>) -> Binding<String> {
        Binding(
            get: { slot[keyPath: keyPath] ?? "" },
            set: { slot[keyPath: keyPath] = $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
        )
    }

    private func validImage(_ raw: String?) -> Bool {
        guard let raw, !raw.isEmpty else { return true }
        guard let url = URL(string: raw) else { return false }
        return url.scheme?.lowercased() == "https" && url.host != nil
    }

    private func validZIP(_ raw: String?) -> Bool {
        guard let raw, !raw.isEmpty else { return true }
        guard let components = URLComponents(string: raw),
              components.scheme?.lowercased() == "https",
              components.host != nil else { return false }
        return URL(fileURLWithPath: components.path).pathExtension.lowercased() == "zip"
    }
}
