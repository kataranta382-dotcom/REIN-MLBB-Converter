import SwiftUI
import Foundation
import UIKit

private struct REINSkins3Catalog: Decodable { let heroes: [REINSkins3Hero] }
private struct REINSkins3Hero: Decodable, Identifiable {
    let heroId: Int
    let skins: [REINSkins3Skin]
    var id: Int { heroId }
}
private struct REINSkins3Skin: Decodable, Identifiable {
    let skinId: Int
    let category: Int
    let name: String
    let type: String
    let portrait: String
    let landscape: String
    let backupArchive: String
    let upgrades: [REINSkins3Upgrade]
    var id: String { "\(category):\(skinId)" }
}
private struct REINSkins3Upgrade: Decodable {
    let archive: String
    let targetCategory: Int
    let targetSkinId: Int
}
private struct REINSkins3Manifest: Decodable {
    let verified_urls: [String]
    let verified_count: Int?
    let failed_count: Int?
    let verified_at: String?
}
private struct REINSkins3Slot: Identifiable {
    let id: String
    let title: String
    let sourceSkin: REINSkins3Skin
    let targetSkin: REINSkins3Skin?
    let url: URL
    let backup: Bool
}
private enum REINSkins3Slots {
    static func archiveURL(_ raw: String) -> URL? {
        guard let c = URLComponents(string: raw),
              c.scheme?.lowercased() == "https",
              let host = c.host?.lowercased(),
              ["github.com", "raw.githubusercontent.com", "codeload.github.com"].contains(host),
              URL(fileURLWithPath: c.path).pathExtension.lowercased() == "zip" else { return nil }
        return c.url
    }

    /// NutCracker stores replacement archives on the ORIGINAL skin entry.
    /// Resolve the target by both category and Skin ID; never reverse this mapping.
    static func forOriginal(_ source: REINSkins3Skin, hero: REINSkins3Hero) -> [REINSkins3Slot] {
        var seen = Set<String>()
        var slots = source.upgrades.compactMap { upgrade -> REINSkins3Slot? in
            guard let target = hero.skins.first(where: {
                $0.skinId == upgrade.targetSkinId && $0.category == upgrade.targetCategory
            }),
            let url = archiveURL(upgrade.archive) else { return nil }

            let key = "\(target.id)|\(url.absoluteString.lowercased())"
            guard seen.insert(key).inserted else { return nil }
            return REINSkins3Slot(
                id: "replacement:\(source.id):\(target.id):\(url.absoluteString)",
                title: "\(source.name) → \(target.name)",
                sourceSkin: source,
                targetSkin: target,
                url: url,
                backup: false
            )
        }

        // Obsidia's Imperatrix Arashi replacement is also published in the
        // REIN suggested catalog rather than the archived NutCracker pair table.
        if hero.heroId == 130, source.skinId == 1301,
           let url = archiveURL("https://github.com/zetsuya05/nov29/raw/main/obsidia_def_aspirant.zip") {
            let target = REINSkins3Skin(
                skinId: 0,
                category: 0,
                name: "Imperatrix Arashi",
                type: "Aspirant",
                portrait: "https://github.com/lazarusph/Img/raw/refs/heads/main/FB_IMG_1796053725392.jpg",
                landscape: "https://github.com/lazarusph/Img/raw/refs/heads/main/FB_IMG_1796053725392.jpg",
                backupArchive: "",
                upgrades: []
            )
            let key = "\(target.id)|\(url.absoluteString.lowercased())"
            if seen.insert(key).inserted {
                slots.append(REINSkins3Slot(
                    id: "replacement:\(source.id):obsidia-imperatrix-arashi:\(url.absoluteString)",
                    title: "\(source.name) → Imperatrix Arashi",
                    sourceSkin: source,
                    targetSkin: target,
                    url: url,
                    backup: false
                ))
            }
        }

        // Selena's Aspirant replacement is published in REIN's suggested/unreleased
        // catalog rather than in the archived NutCracker 1.8.2 pair table.
        // Attach the real archive to Selena's verified default source skin only.
        if hero.heroId == 63, source.skinId == 631,
           let url = archiveURL("https://github.com/Mr-Nutcracker/ntx/releases/download/NewSkinMLBB/Selena.Aspirant.Replace.Default.-.K4IJ1.SFILE.MOBI.zip") {
            let target = REINSkins3Skin(
                skinId: 0,
                category: 0,
                name: "Selena Aspirant",
                type: "Aspirant",
                portrait: "https://github.com/Mr-Nutcracker/splashdog/raw/main/selena-obsidia-aspirants-skin-splash-art-v0-ktl48a8z24jh1.jpg",
                landscape: "https://github.com/Mr-Nutcracker/splashdog/raw/main/selena-obsidia-aspirants-skin-splash-art-v0-ktl48a8z24jh1.jpg",
                backupArchive: "",
                upgrades: []
            )
            let key = "\(target.id)|\(url.absoluteString.lowercased())"
            if seen.insert(key).inserted {
                slots.append(REINSkins3Slot(
                    id: "replacement:\(source.id):selena-aspirant:\(url.absoluteString)",
                    title: "\(source.name) → Selena Aspirant",
                    sourceSkin: source,
                    targetSkin: target,
                    url: url,
                    backup: false
                ))
            }
        }

        return slots.sorted {
            ($0.targetSkin?.name ?? "").localizedStandardCompare($1.targetSkin?.name ?? "") == .orderedAscending
        }
    }

    /// Backup archives stay separate from replacement choices.
    static func backup(for source: REINSkins3Skin) -> REINSkins3Slot? {
        guard let url = archiveURL(source.backupArchive) else { return nil }
        return REINSkins3Slot(
            id: "backup:\(source.id):\(url.absoluteString)",
            title: "\(source.name) Backup",
            sourceSkin: source,
            targetSkin: nil,
            url: url,
            backup: true
        )
    }
}

struct REINNutcrackerSkinsView: View {
    @State private var catalog: REINSkins3Catalog?
    @State private var verifiedURLs = Set<String>()
    @State private var heroNames = [Int: String]()
    @State private var search = ""
    @State private var selectedHero: REINSkins3Hero?
    @State private var errorMessage: String?

    private let red = Color(red: 0.78, green: 0.20, blue: 0.28)
    private let panel = Color(red: 0.045, green: 0.04, blue: 0.075)

    private var heroes: [REINSkins3Hero] { catalog?.heroes ?? [] }
    private var catalogArchiveURLs: Set<String> {
        var urls = Set<String>()
        for hero in heroes {
            for skin in hero.skins {
                for slot in REINSkins3Slots.forOriginal(skin, hero: hero) {
                    urls.insert(slot.url.absoluteString.lowercased())
                }
                if let backup = REINSkins3Slots.backup(for: skin) {
                    urls.insert(backup.url.absoluteString.lowercased())
                }
            }
        }
        return urls
    }
    private var filtered: [REINSkins3Hero] {
        let q = search.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return heroes }
        return heroes.filter { h in
            heroName(h).localizedCaseInsensitiveContains(q) ||
            h.skins.contains { $0.name.localizedCaseInsensitiveContains(q) || String($0.skinId).contains(q) }
        }
    }

    var body: some View {
        // The app shell already provides NavigationView and the vertical ScrollView.
        // Keep this root as a plain, content-sized stack to avoid collapsing the tab.
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("NUTCRACKER")
                    .font(.system(size: 24, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                Text("NutCracker 1.8.2 • choose hero → original skin → replacement skin, then download the exact pair ZIP.")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white.opacity(0.62))
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(
                colors: [red.opacity(0.25), panel, .black.opacity(0.8)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ))
            .clipShape(RoundedRectangle(cornerRadius: 14))

            HStack(spacing: 8) {
                stat(heroes.count, "HEROES")
                stat(heroes.reduce(0) { $0 + $1.skins.count }, "SKINS")
                stat(catalogArchiveURLs.count, "ZIP LINKS")
            }

            Text("\(verifiedURLs.intersection(catalogArchiveURLs).count) links passed the source audit. Other mapped ZIP links can still be downloaded; REIN checks the HTTP response and ZIP signature before saving.")
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(.white.opacity(0.55))

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundColor(.gray)
                TextField("Search hero, skin or Skin ID", text: $search)
                    .font(.system(size: 12))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .foregroundColor(.white)
            }
            .padding(11)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 10))

            if let errorMessage {
                notice("CATALOG ERROR", errorMessage, color: .orange)
            } else if catalog == nil {
                notice("LOADING", "Reading the bundled NutCracker skin catalog…", color: red)
            } else if verifiedURLs.isEmpty {
                notice(
                    "LIVE ZIP CHECK",
                    "The catalog is loaded. Download links remain enabled and REIN checks the HTTP response and ZIP signature when each ZIP is downloaded.",
                    color: .orange
                )
            }

            if catalog != nil && filtered.isEmpty {
                notice("NO MATCHING HEROES", "Try another hero name or Skin ID.", color: .orange)
            } else {
                LazyVStack(spacing: 9) {
                    ForEach(filtered) { hero in
                        Button {
                            selectedHero = hero
                        } label: {
                            heroRow(hero)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Text("Catalog source: NutCracker Tools 1.8.2. Downloads are saved locally and are not automatically imported or applied.")
                .font(.system(size: 9))
                .foregroundColor(.white.opacity(0.45))
        }
        .padding(13)
        .frame(maxWidth: .infinity, minHeight: 420, alignment: .topLeading)
        .sheet(item: $selectedHero) { hero in
            NavigationView {
                REINSkins3HeroView(hero: hero, name: heroName(hero), verified: verifiedURLs, red: red, panel: panel)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarTrailing) {
                            Button("Done") { selectedHero = nil }
                        }
                    }
            }
            .navigationViewStyle(.stack)
        }
        .onAppear(perform: load)
    }

    private func stat(_ value: Int, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value.formatted()).font(.system(size: 17, weight: .black)).foregroundColor(.white)
            Text(title).font(.system(size: 7, weight: .black)).foregroundColor(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 9))
    }

    private func notice(_ title: String, _ message: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.system(size: 10, weight: .black)).foregroundColor(color)
            Text(message).font(.system(size: 10)).foregroundColor(.white.opacity(0.68))
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func heroName(_ hero: REINSkins3Hero) -> String {
        heroNames[hero.heroId] ?? REINDefaultSkinIDDetector.heroName(forNutcrackerHeroID: hero.heroId) ?? "Unknown Hero"
    }

    private func heroRow(_ hero: REINSkins3Hero) -> some View {
        let art = hero.skins.first(where: { !$0.portrait.isEmpty })?.portrait
        let slots = hero.skins.reduce(0) { count, skin in
            count + REINSkins3Slots.forOriginal(skin, hero: hero).count
        }
        return HStack(spacing: 10) {
            artwork(art, height: 66, width: 58)
            VStack(alignment: .leading, spacing: 4) {
                Text(heroName(hero)).font(.system(size: 13, weight: .black)).foregroundColor(.white)
                Text("\(hero.skins.count) SKINS")
                    .font(.system(size: 8, weight: .bold, design: .monospaced)).foregroundColor(red)
                Text("\(slots) REPLACEMENT ZIP LINKS")
                    .font(.system(size: 8, weight: .black)).foregroundColor(slots > 0 ? .green : .white.opacity(0.45))
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 10, weight: .black)).foregroundColor(.gray)
        }
        .padding(9)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 11))
    }

    @ViewBuilder
    private func artwork(_ raw: String?, height: CGFloat, width: CGFloat) -> some View {
        if let raw, let url = URL(string: raw), url.scheme?.lowercased() == "https" {
            AsyncImage(url: url) { phase in
                if let image = phase.image { image.resizable().scaledToFill() }
                else { ZStack { Color.white.opacity(0.05); ProgressView().tint(red) } }
            }
            .frame(width: width, height: height)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 8))
        } else {
            Image(systemName: "person.crop.square")
                .font(.system(size: 25)).foregroundColor(red)
                .frame(width: width, height: height)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private func load() {
        do {
            guard let catalogURL = Bundle.main.url(
                forResource: "rein_nutcracker_catalog",
                withExtension: "json",
                subdirectory: "Catalog"
            ) ?? Bundle.main.url(forResource: "rein_nutcracker_catalog", withExtension: "json") else {
                throw NSError(domain: "NutCracker", code: 1, userInfo: [
                    NSLocalizedDescriptionKey: "The bundled NutCracker JSON catalog is missing from the app."
                ])
            }
            let json = try Data(contentsOf: catalogURL)
            let decoded = try JSONDecoder().decode(REINSkins3Catalog.self, from: json)
            guard !decoded.heroes.isEmpty else {
                throw NSError(domain: "NutCracker", code: 2, userInfo: [
                    NSLocalizedDescriptionKey: "The bundled NutCracker catalog contains no heroes."
                ])
            }
            // Dori is newer than the archived NutCracker 1.8.2 dataset.
            // Keep her visible, but do not invent skin records or replacement ZIP links.
            var mergedHeroes = decoded.heroes
            if let supplementURL = Bundle.main.url(forResource: "rein_nutcracker_supplemental_heroes", withExtension: "json", subdirectory: "Catalog")
                    ?? Bundle.main.url(forResource: "rein_nutcracker_supplemental_heroes", withExtension: "json"),
               let supplementData = try? Data(contentsOf: supplementURL),
               let supplement = try? JSONDecoder().decode(REINSkins3Catalog.self, from: supplementData) {
                let existingIDs = Set(mergedHeroes.map { $0.heroId })
                mergedHeroes.append(contentsOf: supplement.heroes.filter { !existingIDs.contains($0.heroId) })
            }
            catalog = REINSkins3Catalog(heroes: mergedHeroes.sorted { $0.heroId < $1.heroId })

            if let url = Bundle.main.url(forResource: "rein_skins_3_verified_archives", withExtension: "json", subdirectory: "Catalog")
                    ?? Bundle.main.url(forResource: "rein_skins_3_verified_archives", withExtension: "json"),
               let data = try? Data(contentsOf: url),
               let manifest = try? JSONDecoder().decode(REINSkins3Manifest.self, from: data) {
                verifiedURLs = Set(manifest.verified_urls.map { $0.lowercased() })
            }

            Task { @MainActor in
                if let existing = try? await REINJuanchoHeroCatalog.fetchHeroes() {
                    var names = [Int: String]()
                    for hero in existing {
                        if let id = hero.gameHeroID.flatMap(Int.init) { names[id] = hero.name }
                    }
                    heroNames = names
                }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private struct REINSkins3HeroView: View {
    let hero: REINSkins3Hero
    let name: String
    let verified: Set<String>
    let red: Color
    let panel: Color
    @State private var selectedType = "ALL"

    private var skins: [REINSkins3Skin] { hero.skins.sorted { $0.skinId < $1.skinId } }
    private var skinTypes: [String] {
        Array(Set(skins.map { $0.type.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty })).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }
    private var visibleSkins: [REINSkins3Skin] {
        guard selectedType != "ALL" else { return skins }
        return skins.filter { $0.type.localizedCaseInsensitiveCompare(selectedType) == .orderedSame }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 11) {
                Text(name.uppercased()).font(.system(size: 21, weight: .black)).foregroundColor(.white)
                Text("\(hero.skins.count) SKINS")
                    .font(.system(size: 9, weight: .bold, design: .monospaced)).foregroundColor(red)
                if !skinTypes.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            ForEach(["ALL"] + skinTypes, id: \.self) { type in
                                Button { selectedType = type } label: {
                                    Text(type.uppercased())
                                        .font(.system(size: 8, weight: .black))
                                        .foregroundColor(selectedType == type ? .white : .white.opacity(0.68))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 8)
                                        .background(selectedType == type ? red : panel)
                                        .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                Text("\(visibleSkins.count) SKINS IN THIS TYPE")
                    .font(.system(size: 8, weight: .black, design: .monospaced))
                    .foregroundColor(.white.opacity(0.55))
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
                    ForEach(visibleSkins) { skin in
                        NavigationLink(destination: REINSkins3SkinView(
                            hero: hero, heroName: name, skin: skin, verified: verified, red: red, panel: panel
                        )) {
                            let count = REINSkins3Slots.forOriginal(skin, hero: hero).count
                            VStack(alignment: .leading, spacing: 5) {
                                AsyncImage(url: URL(string: skin.portrait)) { phase in
                                    if let image = phase.image { image.resizable().scaledToFill() }
                                    else { Rectangle().fill(Color.white.opacity(0.05)) }
                                }
                                .frame(height: 132).frame(maxWidth: .infinity).clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                Text(skin.name).font(.system(size: 10, weight: .bold)).foregroundColor(.white).lineLimit(2)
                                Text("ID \(skin.skinId) • \(count) DOWNLOAD LINKS")
                                    .font(.system(size: 7, weight: .black, design: .monospaced))
                                    .foregroundColor(count > 0 ? .green : red)
                            }
                            .padding(8).background(panel).clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(13)
        }
        .background(Color(red: 0.012, green: 0.015, blue: 0.022))
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct REINSkins3SkinView: View {
    let hero: REINSkins3Hero
    let heroName: String
    let skin: REINSkins3Skin
    let verified: Set<String>
    let red: Color
    let panel: Color

    @State private var selectedReplacementID: String?
    @State private var downloading = Set<String>()
    @State private var message: String?
    @State private var alertText = ""
    @State private var showAlert = false

    /// The skin opened from the hero grid is always the ORIGINAL/source skin.
    private var replacements: [REINSkins3Slot] {
        REINSkins3Slots.forOriginal(skin, hero: hero)
    }
    private var selectedReplacement: REINSkins3Slot? {
        replacements.first { $0.id == selectedReplacementID }
    }
    private var backupSlot: REINSkins3Slot? {
        REINSkins3Slots.backup(for: skin)
    }
    private func isVerified(_ slot: REINSkins3Slot) -> Bool {
        verified.contains(slot.url.absoluteString.lowercased())
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 11) {
                AsyncImage(url: URL(string: skin.landscape)) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() }
                    else { Rectangle().fill(Color.white.opacity(0.05)) }
                }
                .frame(height: 178).frame(maxWidth: .infinity).clipped()
                .clipShape(RoundedRectangle(cornerRadius: 12))

                Text("ORIGINAL SKIN SELECTED")
                    .font(.system(size: 9, weight: .black)).foregroundColor(red)
                Text(skin.name).font(.system(size: 22, weight: .black)).foregroundColor(.white)
                Text("\(heroName.uppercased()) • ORIGINAL SKIN ID \(skin.skinId) • CATEGORY \(skin.category)")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.55))

                HStack {
                    slotCount(replacements.count, "REPLACEMENT OPTIONS")
                    slotCount(replacements.filter { isVerified($0) }.count, "VERIFIED PAIR ZIPs")
                }

                if replacements.isEmpty {
                    Text("No replacement ZIP mapping is listed for this original skin. It will not be substituted with the hero's default skin.")
                        .font(.system(size: 10)).foregroundColor(.orange)
                        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        .background(panel).clipShape(RoundedRectangle(cornerRadius: 10))
                } else {
                    Text("1. SELECT REPLACEMENT SKIN")
                        .font(.system(size: 10, weight: .black)).foregroundColor(red)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
                        ForEach(replacements) { replacement in
                            let target = replacement.targetSkin
                            let verifiedPair = isVerified(replacement)
                            VStack(alignment: .leading, spacing: 6) {
                                Button {
                                    selectedReplacementID = replacement.id
                                } label: {
                                    VStack(alignment: .leading, spacing: 6) {
                                        AsyncImage(url: URL(string: target?.portrait ?? "")) { phase in
                                            if let image = phase.image { image.resizable().scaledToFill() }
                                            else { Rectangle().fill(Color.white.opacity(0.05)) }
                                        }
                                        .frame(height: 125).frame(maxWidth: .infinity).clipped()
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                        Text(target?.name ?? "Unknown replacement")
                                            .font(.system(size: 10, weight: .bold)).foregroundColor(.white)
                                            .lineLimit(2)
                                        Text(target?.skinId == 0 ? "SPECIAL REPLACEMENT • ZIP LINK FOUND" : "ID \(target?.skinId ?? 0) • \(verifiedPair ? "AUDITED ZIP" : "ZIP LINK FOUND")")
                                            .font(.system(size: 7, weight: .black, design: .monospaced))
                                            .foregroundColor(verifiedPair ? .green : .orange)
                                        Text("\(skin.name) → \(target?.name ?? "Unknown")")
                                            .font(.system(size: 8, weight: .semibold)).foregroundColor(red)
                                            .lineLimit(2)
                                        if selectedReplacementID == replacement.id {
                                            Label("SELECTED", systemImage: "checkmark.circle.fill")
                                                .font(.system(size: 8, weight: .black)).foregroundColor(.green)
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .buttonStyle(.plain)

                                Button {
                                    download(replacement)
                                } label: {
                                    Label(
                                        downloading.contains(replacement.id) ? "DOWNLOADING…" : "DOWNLOAD ZIP",
                                        systemImage: downloading.contains(replacement.id) ? "arrow.down.circle" : "arrow.down.to.line"
                                    )
                                    .font(.system(size: 8, weight: .black))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(red.opacity(0.92))
                                    .clipShape(RoundedRectangle(cornerRadius: 7))
                                }
                                .buttonStyle(.plain)
                                .disabled(!downloading.isEmpty)
                            }
                            .padding(8)
                            .background(panel)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10)
                                .stroke(selectedReplacementID == replacement.id ? red : Color.white.opacity(0.08), lineWidth: 1))
                        }
                    }
                }

                if let selectedReplacement {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("2. CONFIRM REPLACEMENT")
                            .font(.system(size: 10, weight: .black)).foregroundColor(red)
                        Text("\(skin.name) → \(selectedReplacement.targetSkin?.name ?? "Unknown")")
                            .font(.system(size: 13, weight: .black)).foregroundColor(.white)
                        Text(selectedReplacement.targetSkin?.skinId == 0
                             ? "SOURCE SKIN ID \(skin.skinId)  →  SELENA ASPIRANT"
                             : "SOURCE SKIN ID \(skin.skinId)  →  TARGET SKIN ID \(selectedReplacement.targetSkin?.skinId ?? 0)")
                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                            .foregroundColor(.white.opacity(0.58))
                        Text(isVerified(selectedReplacement)
                             ? "SOURCE AUDIT PASSED • ZIP SIGNATURE VERIFIED"
                             : "ZIP LINK FOUND • HTTP RESPONSE AND ZIP SIGNATURE CHECKED ON DOWNLOAD")
                            .font(.system(size: 8, weight: .black, design: .monospaced))
                            .foregroundColor(isVerified(selectedReplacement) ? .green : .orange)

                        Button { download(selectedReplacement) } label: {
                            HStack {
                                if downloading.contains(selectedReplacement.id) {
                                    ProgressView().tint(.white)
                                } else {
                                    Image(systemName: "arrow.down.to.line")
                                }
                                Text(downloading.contains(selectedReplacement.id) ? "DOWNLOADING…" : "DOWNLOAD THIS REPLACEMENT")
                                    .font(.system(size: 9, weight: .black))
                            }
                            .foregroundColor(.white).frame(maxWidth: .infinity).padding(11)
                            .background(red).clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                        .disabled(!downloading.isEmpty)
                    }
                    .padding(11).background(panel).clipShape(RoundedRectangle(cornerRadius: 10))
                }

                if let backupSlot {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("ORIGINAL SKIN BACKUP")
                            .font(.system(size: 9, weight: .black)).foregroundColor(.white.opacity(0.68))
                        Text("This is a backup of the selected original skin, not a replacement option.")
                            .font(.system(size: 9)).foregroundColor(.white.opacity(0.5))
                        Button { download(backupSlot) } label: {
                            Label("DOWNLOAD ORIGINAL BACKUP", systemImage: "archivebox")
                                .font(.system(size: 8, weight: .black))
                                .foregroundColor(.white).frame(maxWidth: .infinity).padding(10)
                                .background(panel.opacity(0.9))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                        .disabled(!downloading.isEmpty)
                        if !isVerified(backupSlot) {
                            Text("LINK FOUND • HTTP RESPONSE AND ZIP SIGNATURE CHECKED ON DOWNLOAD")
                                .font(.system(size: 7, weight: .black)).foregroundColor(.orange)
                        }
                    }
                    .padding(11).background(panel).clipShape(RoundedRectangle(cornerRadius: 10))
                }

                if let message {
                    Text(message)
                        .font(.system(size: 10))
                        .foregroundColor(message.localizedCaseInsensitiveContains("failed") ? .orange : .green)
                }
                Text("Saved ZIPs go to Documents/REINDownloads/NutCracker. Downloads are not automatically imported or applied.")
                    .font(.system(size: 9)).foregroundColor(.white.opacity(0.48))
            }
            .padding(13)
        }
        .background(Color(red: 0.012, green: 0.015, blue: 0.022))
        .navigationTitle(skin.name)
        .navigationBarTitleDisplayMode(.inline)
        .alert("NutCracker", isPresented: $showAlert) {
            Button("OK", role: .cancel) { }
        } message: { Text(alertText) }
    }

    private func slotCount(_ value: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value.formatted()).font(.system(size: 17, weight: .black)).foregroundColor(.white)
            Text(label).font(.system(size: 7, weight: .black)).foregroundColor(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(9)
        .background(panel).clipShape(RoundedRectangle(cornerRadius: 9))
    }

    private func download(_ slot: REINSkins3Slot) {
        guard REINSkins3Slots.archiveURL(slot.url.absoluteString) != nil,
              downloading.isEmpty else { return }
        downloading.insert(slot.id)
        message = "Downloading \(slot.title)…"
        var request = URLRequest(url: slot.url)
        request.httpMethod = "GET"
        request.timeoutInterval = 120
        request.setValue("application/zip, application/octet-stream, */*", forHTTPHeaderField: "Accept")
        request.setValue("REIN-MLBB-Converter", forHTTPHeaderField: "User-Agent")

        URLSession.shared.downloadTask(with: request) { temp, response, error in
            func finish(_ text: String, saved: URL? = nil) {
                DispatchQueue.main.async {
                    downloading.remove(slot.id)
                    message = text
                    if let saved {
                        alertText = "Downloaded and ZIP structure checked. CRC is checked by the converter during extraction. Saved to Documents/REINDownloads/NutCracker/\(saved.lastPathComponent)"
                        showAlert = true
                    }
                }
            }
            if let error { finish("Download failed: \(error.localizedDescription)"); return }
            guard let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  let temp else {
                finish("Download failed: source returned an invalid HTTP response."); return
            }
            let final = http.url ?? slot.url
            let host = final.host?.lowercased() ?? ""
            guard final.scheme?.lowercased() == "https",
                  host == "github.com" || host == "raw.githubusercontent.com" || host == "codeload.github.com" || host.hasSuffix(".githubusercontent.com") else {
                finish("Download blocked: unexpected redirect host."); return
            }
            do {
                let size = (try FileManager.default.attributesOfItem(atPath: temp.path)[.size] as? NSNumber)?.uint64Value ?? 0
                guard size > 0 && size <= 1024 * 1024 * 1024 else {
                    throw NSError(domain: "NutCracker", code: 3, userInfo: [NSLocalizedDescriptionKey: "Archive is empty or exceeds 1 GB."])
                }
                let handle = try FileHandle(forReadingFrom: temp)
                let signature = Array(handle.readData(ofLength: 4))
                try handle.close()
                let isZIP = signature.starts(with: [0x50, 0x4B, 0x03, 0x04]) ||
                            signature.starts(with: [0x50, 0x4B, 0x05, 0x06]) ||
                            signature.starts(with: [0x50, 0x4B, 0x07, 0x08])
                guard isZIP else { throw NSError(domain: "NutCracker", code: 4, userInfo: [NSLocalizedDescriptionKey: "Downloaded data is not a ZIP archive."]) }
                let summary = try REINSkinZIPPreflight.inspect(at: temp)
                let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("REINDownloads", isDirectory: true)
                    .appendingPathComponent("NutCracker", isDirectory: true)
                try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)

                let targetName = slot.targetSkin?.name ?? "backup"
                let pairName = slot.backup
                    ? "\(heroName)_\(slot.sourceSkin.name)_backup"
                    : "\(heroName)_\(slot.sourceSkin.name)_to_\(targetName)"
                let safeName = pairName
                    .replacingOccurrences(of: "&", with: " and ")
                    .components(separatedBy: CharacterSet.alphanumerics.inverted)
                    .filter { !$0.isEmpty }
                    .joined(separator: "-")
                let suffix = String(UUID().uuidString.prefix(8))
                let destination = root.appendingPathComponent("\(safeName)_\(suffix).zip")
                try FileManager.default.moveItem(at: temp, to: destination)
                finish("Saved after ZIP structure check: \(summary.fileCount) files. CRC will be checked by the converter during extraction.", saved: destination)
            } catch {
                finish("Download failed: \(error.localizedDescription)")
            }
        }.resume()
    }
}
