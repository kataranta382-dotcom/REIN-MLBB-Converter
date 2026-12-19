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
    @State private var skins: [REINJuanchoHeroCatalog.Skin] = []
    @State private var selectedSkinID = ""
    @State private var scriptOffset = 1000
    @State private var scalePercent = 100.0
    @State private var isLoadingHeroes = false
    @State private var isLoadingSkins = false
    @State private var status = "Pumili ng hero at skin. Automatic na kukunin ang verified Skin ID."

    private let accent = Color(red: 0.94, green: 0.12, blue: 0.18)
    private let panel = Color(red: 0.075, green: 0.085, blue: 0.105)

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

    private var selectedSkin: REINJuanchoHeroCatalog.Skin? {
        skins.first { $0.sourceSkinID == selectedSkinID }
    }

    private var selectedScriptSkinID: String? {
        REINScriptSkinID.resolve(sourceID: selectedSkin?.sourceSkinID, offset: scriptOffset)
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
                Text("I-configure ang scale ng bawat hero. Awtomatikong isasama ang lahat ng entries sa susunod na Convert.")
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
                        Text("Loading hero catalogue…").font(.system(size: 11)).foregroundColor(.white.opacity(0.7))
                    }
                } else {
                    Picker("Hero", selection: $selectedHeroSlug) {
                        Text("Pumili ng Hero").tag("")
                        ForEach(heroes) { hero in Text(hero.name).tag(hero.slug) }
                    }
                    .pickerStyle(.menu)
                    .tint(.white)
                    .disabled(heroes.isEmpty)
                }

                Text("SELECT SKIN")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(accent)
                if isLoadingSkins {
                    HStack(spacing: 8) {
                        ProgressView().tint(accent)
                        Text("Loading verified Skin IDs…").font(.system(size: 11)).foregroundColor(.white.opacity(0.7))
                    }
                } else {
                    Picker("Skin", selection: $selectedSkinID) {
                        Text("Pumili ng skin").tag("")
                        ForEach(skins.filter { $0.sourceSkinID != nil }) { skin in
                            Text(skin.name).tag(skin.sourceSkinID ?? "")
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(.white)
                    .disabled(skins.filter { $0.sourceSkinID != nil }.isEmpty)
                }

                Text("SCRIPT ID OFFSET")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(accent)
                Picker("Script Offset", selection: $scriptOffset) {
                    Text("+1000").tag(1000)
                    Text("+2000").tag(2000)
                }
                .pickerStyle(.segmented)
                .tint(accent)

                if let hero = selectedHero, let skin = selectedSkin,
                   let sourceID = skin.sourceSkinID, let scriptID = selectedScriptSkinID {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(hero.name) • \(skin.name)")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.white.opacity(0.82))
                        Text("Source Skin ID: \(sourceID)  →  Script iSkinID: \(scriptID)")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(.white)
                            .textSelection(.enabled)
                    }
                } else if !isLoadingSkins && !selectedHeroSlug.isEmpty {
                    Text("Walang verified numeric Skin ID ang napiling skin. Hindi ito idaragdag.")
                        .font(.system(size: 10))
                        .foregroundColor(.orange)
                }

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
                .disabled(selectedSkin == nil)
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
                                Text(entry.name).font(.system(size: 11, weight: .bold)).foregroundColor(.white)
                                Text("Script iSkinID: \(entry.id)").font(.system(size: 9, design: .monospaced)).foregroundColor(.white.opacity(0.55))
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Text("\(entry.percent)%").font(.system(size: 13, weight: .black, design: .rounded)).foregroundColor(.white).monospacedDigit()
                            Button {
                                saveEntries(entries.filter { $0.id != entry.id })
                                status = "Inalis ang \(entry.name) sa susunod na conversion."
                            } label: {
                                Image(systemName: "trash").font(.system(size: 12, weight: .bold)).foregroundColor(.red).padding(7)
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
        .background(LinearGradient(colors: [panel.opacity(0.98), Color(red: 0.12, green: 0.035, blue: 0.045)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 15))
        .overlay(RoundedRectangle(cornerRadius: 15).stroke(accent.opacity(0.28), lineWidth: 1))
        .onAppear(perform: loadHeroesIfNeeded)
        .onChange(of: selectedHeroSlug) { _ in loadSelectedHeroSkins() }
    }

    private func loadHeroesIfNeeded() {
        guard heroes.isEmpty, !isLoadingHeroes else { return }
        isLoadingHeroes = true
        Task {
            do {
                let loaded = try await REINJuanchoHeroCatalog.fetchHeroes()
                await MainActor.run {
                    heroes = loaded.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                    isLoadingHeroes = false
                    status = "Loaded \(heroes.count) heroes. Piliin ang hero para kunin ang verified game Skin IDs."
                }
            } catch {
                await MainActor.run {
                    isLoadingHeroes = false
                    status = "Hindi ma-load ang hero catalogue: \(error.localizedDescription)"
                }
            }
        }
    }

    private func loadSelectedHeroSkins() {
        guard let hero = selectedHero else {
            skins = []
            selectedSkinID = ""
            return
        }
        isLoadingSkins = true
        skins = []
        selectedSkinID = ""
        Task {
            do {
                let loaded = try await REINJuanchoHeroCatalog.fetchSkinDetails(for: hero)
                await MainActor.run {
                    skins = loaded
                    if let firstVerified = loaded.first(where: { $0.sourceSkinID != nil }) {
                        selectedSkinID = firstVerified.sourceSkinID ?? ""
                        status = "Loaded \(hero.name). Auto-selected verified Skin ID \(selectedSkinID)."
                    } else {
                        status = "Walang numeric game Skin ID na ibinigay para kay \(hero.name)."
                    }
                    isLoadingSkins = false
                }
            } catch {
                await MainActor.run {
                    isLoadingSkins = false
                    status = "Hindi makuha ang skins ni \(hero.name): \(error.localizedDescription)"
                }
            }
        }
    }

    private func addOrUpdateEntry() {
        guard let hero = selectedHero,
              let skin = selectedSkin,
              let scriptID = REINScriptSkinID.resolve(sourceID: skin.sourceSkinID, offset: scriptOffset) else {
            status = "Walang valid verified Skin ID o script offset. Walang idadagdag."
            return
        }
        let name = "\(hero.name) • \(skin.name) (+\(scriptOffset))"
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
