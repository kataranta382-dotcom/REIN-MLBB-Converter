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
    @State private var sourceSkinID = ""
    @State private var scriptOffset = 1000
    @State private var scalePercent = 100.0
    @State private var isLoadingHeroes = false
    @State private var status = "Pumili ng hero at ilagay ang numeric Skin ID mula sa reference website."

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

    private var selectedScriptSkinID: String? {
        REINScriptSkinID.resolve(sourceID: sourceSkinID, offset: scriptOffset)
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
                Text("Piliin ang hero, ilagay ang Skin ID nang manual, at itakda ang custom scale. Kasama ang lahat ng entries sa susunod na Convert.")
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

                Text("MANUAL SKIN ID")
                    .font(.system(size: 10, weight: .black))
                    .foregroundColor(accent)
                TextField("Ilagay ang numeric Skin ID (hal. 1261)", text: $sourceSkinID)
                    .keyboardType(.numberPad)
                    .font(.system(size: 16, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white)
                    .padding(13)
                    .background(Color.black.opacity(0.30))
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .onChange(of: sourceSkinID) { value in
                        let filtered = String(value.filter { "0123456789".contains($0) }.prefix(9))
                        if filtered != value { sourceSkinID = filtered }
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

                VStack(alignment: .leading, spacing: 4) {
                    Text(selectedHero.map { "\($0.name) • manual Skin ID" } ?? "Pumili muna ng hero")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.white.opacity(0.82))
                    Text("Source Skin ID: \(sourceSkinID.isEmpty ? "—" : sourceSkinID)  →  Script iSkinID: \(selectedScriptSkinID ?? "INVALID ID")")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(selectedScriptSkinID == nil ? .orange : .white)
                        .textSelection(.enabled)
                    Text("I-verify ang numeric ID sa website bago idagdag. Hindi gagamitin ang catalog key gaya ng akai_005 bilang game Skin ID.")
                        .font(.system(size: 9))
                        .foregroundColor(.white.opacity(0.55))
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
                .disabled(selectedHero == nil || selectedScriptSkinID == nil)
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
                    status = "Loaded \(heroes.count) heroes. Ilagay ang verified numeric Skin ID manually."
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
              let scriptID = selectedScriptSkinID else {
            status = "Pumili ng hero at maglagay ng valid numeric Skin ID."
            return
        }
        let name = "\(hero.name) • Skin ID \(sourceSkinID) (+\(scriptOffset))"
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
