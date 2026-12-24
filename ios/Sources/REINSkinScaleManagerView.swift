import SwiftUI

private struct REINSkinScaleEntry: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var percent: Int
}

struct REINSkinScaleManagerView: View {
    @AppStorage("reinSSkinScaleEntries.v1") private var storedEntries = "[]"
    @State private var heroes: [REINJuanchoHeroCatalog.Hero] = []
    @State private var selectedHeroSlug = ""
    @State private var heroSearchText = ""
    @State private var selectedSkinChoiceID = ""
    @State private var manualBaseSkinID = ""
    @State private var scriptOffset = 1000
    @State private var scalePercent = 100.0
    @State private var isLoadingHeroes = false
    @State private var status = "Pumili ng hero para makita ang mga skin at verified base Skin ID."

    private let accent = Color(red: 0.66, green: 0.33, blue: 0.97)
    private let panel = Color(red: 0.075, green: 0.060, blue: 0.095)

    private var entries: [REINSkinScaleEntry] {
        guard let data = storedEntries.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([REINSkinScaleEntry].self, from: data) else {
            return []
        }
        return decoded
    }

    private var selectedHero: REINJuanchoHeroCatalog.Hero? {
        heroes.first { $0.slug == selectedHeroSlug }
    }

    private var filteredHeroes: [REINJuanchoHeroCatalog.Hero] {
        let query = heroSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return heroes }
        return heroes.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    private var skinChoices: [REINOfficialSkinIDCatalog.Skin] {
        guard let selectedHero else { return [] }
        return REINOfficialSkinIDCatalog.skins(for: selectedHero)
    }

    private var selectedSkin: REINOfficialSkinIDCatalog.Skin? {
        skinChoices.first { $0.id == selectedSkinChoiceID }
    }

    private var selectedBaseSkinID: String? {
        if let baseID = selectedSkin?.baseID {
            return baseID
        }
        guard let selectedHero else { return nil }
        return REINOfficialSkinIDCatalog.validatedBaseID(
            manualBaseSkinID,
            forHeroName: selectedHero.name
        )
    }

    private var selectedScriptSkinID: String? {
        REINScriptSkinID.resolve(sourceID: selectedBaseSkinID, offset: scriptOffset)
    }

    private var appliedHeroCount: Int {
        Set(entries.map { $0.name.components(separatedBy: " • ").first ?? $0.name }).count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Label("HERO SIZE", systemImage: "arrow.up.and.down.and.arrow.left.and.right")
                    .font(.system(size: 15, weight: .black))
                    .foregroundColor(accent)
                Text("Piliin ang hero at skin. Automatic na kukunin ang base Skin ID; piliin ang +1000 o +2000 bago idagdag ang custom scale.")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.68))
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("SELECT HERO")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(accent)
                if isLoadingHeroes {
                    HStack(spacing: 8) {
                        ProgressView().tint(accent)
                        Text("Loading hero catalogue…")
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.7))
                    }
                } else {
                    HStack(spacing: 9) {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.white.opacity(0.48))
                        TextField("Search hero name…", text: $heroSearchText)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.white)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .disabled(heroes.isEmpty)
                        if !heroSearchText.isEmpty {
                            Button {
                                heroSearchText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.white.opacity(0.5))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 11)
                    .background(Color.black.opacity(0.32))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.08), lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                    HStack {
                        Text(selectedHero.map { "SELECTED • \($0.name.uppercased())" } ?? "CHOOSE A HERO")
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(selectedHero == nil ? .white.opacity(0.55) : accent)
                        Spacer()
                        Text("\(filteredHeroes.count) MATCHES")
                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.42))
                    }

                    if filteredHeroes.isEmpty && !heroes.isEmpty {
                        Text("Walang hero na tumugma sa search.")
                            .font(.system(size: 10))
                            .foregroundColor(.white.opacity(0.55))
                            .padding(.vertical, 8)
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(spacing: 8) {
                                ForEach(filteredHeroes) { hero in
                                    Button {
                                        selectedHeroSlug = hero.slug
                                        resetSkinSelectionForCurrentHero()
                                    } label: {
                                        VStack(alignment: .leading, spacing: 5) {
                                            Text(String(hero.name.prefix(1)).uppercased())
                                                .font(.system(size: 17, weight: .black, design: .rounded))
                                                .foregroundColor(selectedHeroSlug == hero.slug ? .white : accent)
                                            Text(hero.name)
                                                .font(.system(size: 10, weight: .bold))
                                                .foregroundColor(.white)
                                                .lineLimit(1)
                                                .minimumScaleFactor(0.8)
                                        }
                                        .frame(width: 104, alignment: .leading)
                                        .padding(10)
                                        .background(selectedHeroSlug == hero.slug ? accent.opacity(0.24) : panel)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10)
                                                .stroke(selectedHeroSlug == hero.slug ? accent.opacity(0.8) : Color.white.opacity(0.07), lineWidth: 1)
                                        )
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                if let hero = selectedHero {
                    HStack {
                        Text("\(hero.name.uppercased()) • \(skinChoices.count) SKINS")
                            .font(.system(size: 10, weight: .black))
                            .foregroundColor(.white.opacity(0.8))
                        Spacer()
                        Text("\(skinChoices.filter { $0.baseID != nil }.count) VERIFIED IDs")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.green)
                    }

                    Text("SKIN NAME • OFFICIAL BASE ID • OFFSET RESULTS")
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(accent)

                    ScrollView(.vertical) {
                        LazyVStack(spacing: 7) {
                            ForEach(skinChoices) { choice in
                                Button {
                                    selectedSkinChoiceID = choice.id
                                    manualBaseSkinID = ""
                                } label: {
                                    HStack(spacing: 9) {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(choice.name)
                                                .font(.system(size: 11, weight: .bold))
                                                .foregroundColor(.white)
                                                .multilineTextAlignment(.leading)
                                            Text(choice.rarity.uppercased())
                                                .font(.system(size: 8, weight: .black))
                                                .foregroundColor(.white.opacity(0.52))
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)

                                        VStack(alignment: .trailing, spacing: 3) {
                                            if let baseID = choice.baseID {
                                                Text("BASE  \(baseID)")
                                                    .font(.system(size: 10, weight: .black, design: .monospaced))
                                                    .foregroundColor(.white)
                                                Text("+1000  \(choice.plus1000 ?? "—")")
                                                    .font(.system(size: 8, weight: .semibold, design: .monospaced))
                                                    .foregroundColor(.white.opacity(0.68))
                                                Text("+2000  \(choice.plus2000 ?? "—")")
                                                    .font(.system(size: 8, weight: .semibold, design: .monospaced))
                                                    .foregroundColor(.white.opacity(0.68))
                                            } else {
                                                Text("ID NOT VERIFIED")
                                                    .font(.system(size: 8, weight: .black))
                                                    .foregroundColor(.orange)
                                            }
                                        }

                                        Image(systemName: selectedSkinChoiceID == choice.id ? "checkmark.circle.fill" : "circle")
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundColor(selectedSkinChoiceID == choice.id ? accent : .white.opacity(0.25))
                                    }
                                    .padding(10)
                                    .background(selectedSkinChoiceID == choice.id ? accent.opacity(0.17) : panel)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 9)
                                            .stroke(selectedSkinChoiceID == choice.id ? accent.opacity(0.65) : Color.white.opacity(0.06), lineWidth: 1)
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 9))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .frame(maxHeight: 245)

                    if selectedSkin?.baseID == nil {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("MANUAL BASE ID (FALLBACK)")
                                .font(.system(size: 9, weight: .black))
                                .foregroundColor(accent)
                            TextField("Ilagay ang verified base ID para sa hero na ito", text: $manualBaseSkinID)
                                .keyboardType(.numberPad)
                                .font(.system(size: 14, weight: .semibold, design: .monospaced))
                                .foregroundColor(.white)
                                .padding(11)
                                .background(Color.black.opacity(0.30))
                                .clipShape(RoundedRectangle(cornerRadius: 9))
                                .onChange(of: manualBaseSkinID) { value in
                                    let filtered = String(value.filter { "0123456789".contains($0) }.prefix(9))
                                    if filtered != value { manualBaseSkinID = filtered }
                                }
                            Text("Kailangang magsimula ang ID sa verified hero prefix. Hindi gagamit ng catalog row number.")
                                .font(.system(size: 9))
                                .foregroundColor(.white.opacity(0.52))
                        }
                    }
                } else if !isLoadingHeroes {
                    Text("Pumili muna ng hero para lumabas ang skin list at mga ID.")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.58))
                }

                Text("SCRIPT OFFSET")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(accent)
                Picker("Script Offset", selection: $scriptOffset) {
                    Text("+1000").tag(1000)
                    Text("+2000").tag(2000)
                }
                .pickerStyle(.segmented)
                .tint(accent)

                VStack(alignment: .leading, spacing: 5) {
                    Text(selectedHero.map { "\($0.name) • \(selectedSkin?.name ?? "Select a skin")" } ?? "Pumili muna ng hero")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.white.opacity(0.82))
                    Text("BASE SKIN ID: \(selectedBaseSkinID ?? "—")")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(selectedBaseSkinID == nil ? .orange : .white)
                    Text("SSKINSCALE iSkinID: \(selectedScriptSkinID ?? "UNVERIFIED")")
                        .font(.system(size: 17, weight: .black, design: .monospaced))
                        .foregroundColor(selectedScriptSkinID == nil ? .orange : .green)
                        .textSelection(.enabled)
                    Text("Offset: +\(scriptOffset) • parehong base ID ang pinagmumulan; walang dagdag na offset sa default ID bago piliin.")
                        .font(.system(size: 9))
                        .foregroundColor(.white.opacity(0.55))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(11)
                .background(Color.black.opacity(0.28))
                .clipShape(RoundedRectangle(cornerRadius: 9))

                HStack {
                    Text("CUSTOM SCALE")
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.white.opacity(0.7))
                    Spacer()
                    Text("\(Int(scalePercent))%")
                        .font(.system(size: 20, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                        .monospacedDigit()
                }
                Slider(value: $scalePercent, in: 10...500, step: 1)
                    .tint(accent)

                Button(action: addOrUpdateEntry) {
                    Label("ADD / UPDATE HERO SIZE", systemImage: "plus.circle.fill")
                        .font(.system(size: 11, weight: .black))
                        .frame(maxWidth: .infinity)
                        .padding(13)
                        .background(accent)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .disabled(selectedHero == nil || selectedBaseSkinID == nil || selectedScriptSkinID == nil)
            }
            .padding(13)
            .background(Color.black.opacity(0.28))
            .clipShape(RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Text("APPLIED HERO SCALES")
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(accent)
                    Spacer()
                    Text("\(appliedHeroCount) HEROES • \(entries.count) ENTRIES")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.white.opacity(0.58))
                }
                if entries.isEmpty {
                    Text("Wala pang naka-configure. Magdagdag ng hero sa itaas.")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.55))
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(panel)
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                } else {
                    ForEach(entries) { entry in
                        HStack(spacing: 9) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(entry.name)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(.white)
                                Text("Script iSkinID: \(entry.id)")
                                    .font(.system(size: 9, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.55))
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Text("\(entry.percent)%")
                                .font(.system(size: 13, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                                .monospacedDigit()
                            Button {
                                saveEntries(entries.filter { $0.id != entry.id })
                                status = "Inalis ang \(entry.name) sa susunod na conversion."
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.red)
                                    .padding(7)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(10)
                        .background(panel)
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                    }
                }
            }

            Text(status)
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.68))
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("Ang listahang ito ay ilalapat sa built-in Document.unity3d sa mismong Convert. Isang XML batch update lang; walang hiwalay na Document export.")
                .font(.system(size: 9))
                .foregroundColor(.white.opacity(0.48))
        }
        .padding(14)
        .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.090, green: 0.040, blue: 0.155)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 15))
        .overlay(RoundedRectangle(cornerRadius: 15).stroke(accent.opacity(0.28), lineWidth: 1))
        .onAppear(perform: loadHeroesIfNeeded)
    }

    private func resetSkinSelectionForCurrentHero() {
        manualBaseSkinID = ""
        guard let first = skinChoices.first(where: { $0.baseID != nil }) ?? skinChoices.first else {
            selectedSkinChoiceID = ""
            return
        }
        selectedSkinChoiceID = first.id
    }

    private func loadHeroesIfNeeded() {
        guard heroes.isEmpty, !isLoadingHeroes else { return }
        isLoadingHeroes = true
        Task {
            do {
                let loaded = try await REINJuanchoHeroCatalog.fetchHeroes()
                await MainActor.run {
                    heroes = loaded.sorted {
                        $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
                    }
                    isLoadingHeroes = false
                    status = "Loaded \(heroes.count) heroes. Piliin ang hero para makita ang base Skin IDs."
                    if !selectedHeroSlug.isEmpty {
                        resetSkinSelectionForCurrentHero()
                    }
                }
            } catch {
                await MainActor.run {
                    isLoadingHeroes = false
                    status = "Hindi ma-load ang hero catalogue: \(error.localizedDescription)"
                }
            }
        }
    }

    private func addOrUpdateEntry() {
        guard let hero = selectedHero,
              let skin = selectedSkin,
              let baseID = selectedBaseSkinID,
              let scriptID = selectedScriptSkinID else {
            status = "Pumili ng skin na may verified Base ID, o maglagay ng valid manual Base ID."
            return
        }

        let name = "\(hero.name) • \(skin.name) • Base ID \(baseID) (+\(scriptOffset))"
        let entry = REINSkinScaleEntry(id: scriptID, name: name, percent: Int(scalePercent))
        var updated = entries
        if let index = updated.firstIndex(where: { $0.id == scriptID }) {
            updated[index] = entry
            status = "Na-update ang existing iSkinID \(scriptID). Walang duplicate."
        } else {
            updated.append(entry)
            status = "Naidagdag: \(name), iSkinID \(scriptID), scale \(entry.percent)%."
        }
        saveEntries(updated)
    }

    private func saveEntries(_ values: [REINSkinScaleEntry]) {
        guard let data = try? JSONEncoder().encode(values),
              let json = String(data: data, encoding: .utf8) else {
            status = "Hindi ma-save ang Hero Size list."
            return
        }
        storedEntries = json
    }
}
