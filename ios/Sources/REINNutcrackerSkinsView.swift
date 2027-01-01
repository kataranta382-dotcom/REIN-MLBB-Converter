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
private struct REINSkinUpgradeCatalog: Decodable {
    let skinUpgrades: [REINSkinUpgradeGroup]
    enum CodingKeys: String, CodingKey { case skinUpgrades = "skin_upgrades" }
}
private struct REINSkinUpgradeGroup: Decodable {
    let hero: String
    let baseName: String
    let baseImage: String?
    let backupScript: String?
    let enabled: Bool?
    let targets: [REINSkinUpgradeTarget]
    enum CodingKeys: String, CodingKey {
        case hero
        case baseName = "base_name"
        case baseImage = "base_image"
        case backupScript = "backup_script"
        case enabled
        case targets
    }
}
private struct REINSkinUpgradeTarget: Decodable {
    let name: String
    let image: String?
    let script: String?
    let type: String?
    let enabled: Bool?
}
private struct REINSkinLibraryCatalog: Decodable {
    let heroes: [REINSkinLibraryHero]
}
private struct REINSkinLibraryHero: Decodable {
    let name: String
    let skins: [REINSkinLibrarySkin]
}
private struct REINSkinLibrarySkin: Decodable {
    let skinName: String?
    let image: String?
    let script: String?
    let enabled: Bool?
    enum CodingKeys: String, CodingKey {
        case skinName = "skin_name"
        case image
        case script
        case enabled
    }
}

private struct REINCustomSkinCatalogEntry: Decodable {
    let heroName: String?
    let name: String?
    let skinName: String?
    let image: String?
    let script: String?
    let enabled: Bool?
    let targets: [REINCustomSkinTarget]?
    enum CodingKeys: String, CodingKey {
        case heroName = "hero_name"
        case name
        case skinName = "skin_name"
        case image
        case script
        case enabled
        case targets
    }
}
private struct REINCustomSkinTarget: Decodable {
    let skinName: String?
    let name: String?
    let image: String?
    let script: String?
    let enabled: Bool?
    enum CodingKeys: String, CodingKey {
        case skinName = "skin_name"
        case name
        case image
        case script
        case enabled
    }
}

private struct REINSkinSuggestedItem: Decodable {
    let heroName: String?
    let hero: String?
    let heroID: String?
    let skinName: String?
    let name: String?
    let image: String?
    let script: String?
    let enabled: Bool?
    enum CodingKeys: String, CodingKey {
        case heroName = "hero_name"
        case hero
        case heroID = "hero_id"
        case skinName = "skin_name"
        case name
        case image
        case script
        case enabled
    }
}
private struct REINSkinUnreleasedCatalog: Decodable {
    let items: [REINSkinSuggestedItem]
}

private enum REINSkins3CatalogMerger {
    private static func normalize(_ value: String) -> String {
        String(value.lowercased().filter { $0.isLetter || $0.isNumber })
    }

    private static func canonicalHeroName(_ value: String) -> String {
        switch normalize(value) {
        case "khalea": return "Kalea"
        case "minsithar": return "Minsitthar"
        case "dyroth": return "Dyrroth"
        case "fredrin": return "Fredrinn"
        case "popolkupa": return "Popol and Kupa"
        case "xborg": return "X.Borg"
        default: return value
        }
    }

    private static func canonicalSkinName(heroID: Int, _ value: String) -> String {
        if heroID == 130 && normalize(value) == "impeatrixarashi" {
            return "Imperatrix Arashi"
        }
        return value
    }

    private static func heroID(for name: String) -> Int? {
        guard let raw = REINDefaultSkinIDDetector.defaultSkinID(forHeroName: canonicalHeroName(name)),
              let skinID = Int(raw) else { return nil }
        return skinID / 10
    }

    private static func skinID(from imageURL: String?) -> Int? {
        guard let imageURL,
              let regex = try? NSRegularExpression(pattern: #"Hero(\d+)-portrait"#, options: [.caseInsensitive]) else {
            return nil
        }
        let range = NSRange(imageURL.startIndex..<imageURL.endIndex, in: imageURL)
        guard let match = regex.firstMatch(in: imageURL, range: range),
              let idRange = Range(match.range(at: 1), in: imageURL) else { return nil }
        return Int(imageURL[idRange])
    }

    static func merging(_ base: REINSkins3Catalog, supplemental: REINSkins3Catalog) -> REINSkins3Catalog {
        var byID = Dictionary(uniqueKeysWithValues: base.heroes.map { ($0.heroId, $0) })
        for extra in supplemental.heroes {
            if let current = byID[extra.heroId] {
                var skins = current.skins
                let existing = Set(skins.map { $0.id })
                skins.append(contentsOf: extra.skins.filter { !existing.contains($0.id) })
                byID[extra.heroId] = REINSkins3Hero(heroId: extra.heroId, skins: skins)
            } else {
                byID[extra.heroId] = extra
            }
        }
        return REINSkins3Catalog(heroes: byID.values.sorted { $0.heroId < $1.heroId })
    }

    private static func appendMapping(
        sourceIndex: Int,
        targetName rawTargetName: String,
        image: String?,
        type: String,
        archive: String,
        skins: inout [REINSkins3Skin],
        nextSyntheticCategory: inout Int
    ) {
        let targetName = rawTargetName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !targetName.isEmpty else { return }
        let normalizedTarget = normalize(targetName)
        let target: REINSkins3Skin

        if let existingIndex = skins.firstIndex(where: { normalize($0.name) == normalizedTarget }) {
            target = skins[existingIndex]
        } else {
            let category = 20_000 + nextSyntheticCategory
            nextSyntheticCategory += 1
            let art = image ?? ""
            target = REINSkins3Skin(
                skinId: 0,
                category: category,
                name: targetName,
                type: type,
                portrait: art,
                landscape: art,
                backupArchive: "",
                upgrades: []
            )
            skins.append(target)
        }

        let source = skins[sourceIndex]
        guard !source.upgrades.contains(where: {
            $0.targetSkinId == target.skinId &&
            $0.targetCategory == target.category &&
            $0.archive.caseInsensitiveCompare(archive) == .orderedSame
        }) else { return }
        var upgrades = source.upgrades
        upgrades.append(REINSkins3Upgrade(
            archive: archive,
            targetCategory: target.category,
            targetSkinId: target.skinId
        ))
        skins[sourceIndex] = REINSkins3Skin(
            skinId: source.skinId,
            category: source.category,
            name: source.name,
            type: source.type,
            portrait: source.portrait,
            landscape: source.landscape,
            backupArchive: source.backupArchive,
            upgrades: upgrades
        )
    }

    static func mergingUpgradeGroups(_ groups: [REINSkinUpgradeGroup], into base: REINSkins3Catalog) -> REINSkins3Catalog {
        var byID = Dictionary(uniqueKeysWithValues: base.heroes.map { ($0.heroId, $0) })
        var nextSyntheticCategory = 0

        for group in groups where group.enabled != false {
            guard let id = heroID(for: group.hero) else { continue }
            var hero = byID[id] ?? REINSkins3Hero(heroId: id, skins: [])
            var skins = hero.skins
            let normalizedBase = normalize(group.baseName)
            var sourceIndex = skins.firstIndex(where: {
                $0.skinId > 0 && normalize($0.name) == normalizedBase
            })

            if sourceIndex == nil, let sourceID = skinID(from: group.baseImage) {
                sourceIndex = skins.firstIndex(where: { $0.skinId == sourceID })
                if sourceIndex == nil {
                    let image = group.baseImage ?? ""
                    let backup = group.backupScript.flatMap {
                        REINSkins3Slots.archiveURL($0) == nil ? nil : $0
                    } ?? ""
                    skins.append(REINSkins3Skin(
                        skinId: sourceID,
                        category: 0,
                        name: group.baseName,
                        type: "Original",
                        portrait: image,
                        landscape: image,
                        backupArchive: backup,
                        upgrades: []
                    ))
                    sourceIndex = skins.count - 1
                }
            }
            guard let sourceIndex else { continue }

            if skins[sourceIndex].backupArchive.isEmpty,
               let backup = group.backupScript,
               REINSkins3Slots.archiveURL(backup) != nil {
                let source = skins[sourceIndex]
                skins[sourceIndex] = REINSkins3Skin(
                    skinId: source.skinId,
                    category: source.category,
                    name: source.name,
                    type: source.type,
                    portrait: source.portrait,
                    landscape: source.landscape,
                    backupArchive: backup,
                    upgrades: source.upgrades
                )
            }

            for target in group.targets where target.enabled != false && target.type?.lowercased() == "upgrade" {
                guard let archive = target.script,
                      REINSkins3Slots.archiveURL(archive) != nil else { continue }
                appendMapping(
                    sourceIndex: sourceIndex,
                    targetName: target.name,
                    image: target.image,
                    type: "Replacement",
                    archive: archive,
                    skins: &skins,
                    nextSyntheticCategory: &nextSyntheticCategory
                )
            }
            hero = REINSkins3Hero(heroId: id, skins: skins)
            byID[id] = hero
        }

        return REINSkins3Catalog(heroes: byID.values.sorted { $0.heroId < $1.heroId })
    }

    static func mergingSkinLibrary(_ libraryHeroes: [REINSkinLibraryHero], into base: REINSkins3Catalog) -> REINSkins3Catalog {
        var byID = Dictionary(uniqueKeysWithValues: base.heroes.map { ($0.heroId, $0) })
        var nextSyntheticCategory = 5_000

        for libraryHero in libraryHeroes {
            guard let id = heroID(for: libraryHero.name),
                  let defaultIDText = REINDefaultSkinIDDetector.defaultSkinID(forHeroName: canonicalHeroName(libraryHero.name)),
                  let defaultID = Int(defaultIDText) else { continue }

            var hero = byID[id] ?? REINSkins3Hero(heroId: id, skins: [])
            var skins = hero.skins
            var sourceIndex = skins.firstIndex(where: { $0.skinId == defaultID })

            let backupItem = libraryHero.skins.first {
                normalize($0.skinName ?? "") == "backup" &&
                $0.enabled != false &&
                ($0.script.map { REINSkins3Slots.archiveURL($0) != nil } ?? false)
            }

            if sourceIndex == nil {
                let image = backupItem?.image ?? ""
                let source = REINSkins3Skin(
                    skinId: defaultID,
                    category: 0,
                    name: "Default Skin",
                    type: "Default",
                    portrait: image,
                    landscape: image,
                    backupArchive: backupItem?.script ?? "",
                    upgrades: []
                )
                skins.append(source)
                sourceIndex = skins.count - 1
            }

            guard let sourceIndex else { continue }
            if skins[sourceIndex].backupArchive.isEmpty, let backup = backupItem?.script {
                let source = skins[sourceIndex]
                skins[sourceIndex] = REINSkins3Skin(
                    skinId: source.skinId,
                    category: source.category,
                    name: source.name,
                    type: source.type,
                    portrait: source.portrait.isEmpty ? (backupItem?.image ?? "") : source.portrait,
                    landscape: source.landscape.isEmpty ? (backupItem?.image ?? "") : source.landscape,
                    backupArchive: backup,
                    upgrades: source.upgrades
                )
            }

            for skin in libraryHero.skins where skin.enabled != false {
                let rawName = (skin.skinName ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let name = canonicalSkinName(heroID: id, rawName)
                guard !name.isEmpty, normalize(name) != "backup",
                      let archive = skin.script,
                      REINSkins3Slots.archiveURL(archive) != nil else { continue }
                appendMapping(
                    sourceIndex: sourceIndex,
                    targetName: name,
                    image: skin.image,
                    type: "Replacement",
                    archive: archive,
                    skins: &skins,
                    nextSyntheticCategory: &nextSyntheticCategory
                )
            }

            hero = REINSkins3Hero(heroId: id, skins: skins)
            byID[id] = hero
        }

        return REINSkins3Catalog(heroes: byID.values.sorted { $0.heroId < $1.heroId })
    }

    static func mergingCustomSkins(_ entries: [REINCustomSkinCatalogEntry], into base: REINSkins3Catalog) -> REINSkins3Catalog {
        var byID = Dictionary(uniqueKeysWithValues: base.heroes.map { ($0.heroId, $0) })
        var nextSyntheticCategory = 30_000

        for entry in entries where entry.enabled != false {
            let rawHeroName = entry.heroName ?? entry.name ?? ""
            guard !rawHeroName.isEmpty,
                  let id = heroID(for: rawHeroName),
                  let defaultIDText = REINDefaultSkinIDDetector.defaultSkinID(forHeroName: canonicalHeroName(rawHeroName)),
                  let defaultID = Int(defaultIDText) else { continue }

            var hero = byID[id] ?? REINSkins3Hero(heroId: id, skins: [])
            var skins = hero.skins
            var sourceIndex = skins.firstIndex(where: { $0.skinId == defaultID })
            if sourceIndex == nil {
                let image = entry.image ?? ""
                let backup = entry.script.flatMap { REINSkins3Slots.archiveURL($0) == nil ? nil : $0 } ?? ""
                skins.append(REINSkins3Skin(
                    skinId: defaultID,
                    category: 0,
                    name: "Default Skin",
                    type: "Default",
                    portrait: image,
                    landscape: image,
                    backupArchive: backup,
                    upgrades: []
                ))
                sourceIndex = skins.count - 1
            }
            guard let sourceIndex else { continue }

            if skins[sourceIndex].backupArchive.isEmpty,
               let backup = entry.script,
               REINSkins3Slots.archiveURL(backup) != nil {
                let source = skins[sourceIndex]
                skins[sourceIndex] = REINSkins3Skin(
                    skinId: source.skinId,
                    category: source.category,
                    name: source.name,
                    type: source.type,
                    portrait: source.portrait.isEmpty ? (entry.image ?? "") : source.portrait,
                    landscape: source.landscape.isEmpty ? (entry.image ?? "") : source.landscape,
                    backupArchive: backup,
                    upgrades: source.upgrades
                )
            }

            for target in entry.targets ?? [] where target.enabled != false {
                let rawName = (target.skinName ?? target.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                guard !rawName.isEmpty else { continue }
                let archive = target.script.flatMap { REINSkins3Slots.archiveURL($0) == nil ? nil : $0 } ?? ""
                appendMapping(
                    sourceIndex: sourceIndex,
                    targetName: rawName,
                    image: target.image,
                    type: "Custom",
                    archive: archive,
                    skins: &skins,
                    nextSyntheticCategory: &nextSyntheticCategory
                )
            }
            hero = REINSkins3Hero(heroId: id, skins: skins)
            byID[id] = hero
        }

        return REINSkins3Catalog(heroes: byID.values.sorted { $0.heroId < $1.heroId })
    }

    static func mergingSuggestions(_ items: [REINSkinSuggestedItem], into base: REINSkins3Catalog) -> REINSkins3Catalog {
        var byID = Dictionary(uniqueKeysWithValues: base.heroes.map { ($0.heroId, $0) })
        var nextSyntheticCategory = 10_000

        for item in items where item.enabled != false {
            let heroName = item.heroName ?? item.hero ?? item.heroID ?? ""
            let rawTargetName = item.skinName ?? item.name ?? ""
            guard !heroName.isEmpty, !rawTargetName.isEmpty,
                  let id = heroID(for: heroName),
                  let defaultIDText = REINDefaultSkinIDDetector.defaultSkinID(forHeroName: canonicalHeroName(heroName)),
                  let defaultID = Int(defaultIDText),
                  let archive = item.script,
                  !archive.localizedCaseInsensitiveContains("unfinished"),
                  REINSkins3Slots.archiveURL(archive) != nil,
                  var hero = byID[id] else { continue }

            var skins = hero.skins
            guard let sourceIndex = skins.firstIndex(where: { $0.skinId == defaultID }) else { continue }
            let targetName = canonicalSkinName(heroID: id, rawTargetName)
            appendMapping(
                sourceIndex: sourceIndex,
                targetName: targetName,
                image: item.image,
                type: id == 63 ? "Aspirant" : "Suggested",
                archive: archive,
                skins: &skins,
                nextSyntheticCategory: &nextSyntheticCategory
            )
            hero = REINSkins3Hero(heroId: id, skins: skins)
            byID[id] = hero
        }

        return REINSkins3Catalog(heroes: byID.values.sorted { $0.heroId < $1.heroId })
    }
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

private enum REINSkins3SupplementalCatalog {
    // Official newer hero IDs 131–134; no replacement ZIP mapping is fabricated.
    static let heroes: [REINSkins3Hero] = [
        REINSkins3Hero(heroId: 131, skins: [
            REINSkins3Skin(skinId: 1311, category: 1, name: "Shifting Cloud", type: "Default", portrait: "https://github.com/zetsuya05/january_2026/raw/main/Untitled4.png", landscape: "", backupArchive: "", upgrades: [])
        ]),
        REINSkins3Hero(heroId: 132, skins: [
            REINSkins3Skin(skinId: 1321, category: 1, name: "Soul Photographer", type: "Default", portrait: "https://img.youtube.com/vi/f886VQnx_Tc/hqdefault.jpg", landscape: "", backupArchive: "", upgrades: [])
        ]),
        REINSkins3Hero(heroId: 133, skins: [
            REINSkins3Skin(skinId: 1331, category: 1, name: "Fallen Scarlet", type: "Default", portrait: "https://img.youtube.com/vi/OLndxtM4m0U/hqdefault.jpg", landscape: "", backupArchive: "", upgrades: [])
        ]),
        REINSkins3Hero(heroId: 134, skins: [
            REINSkins3Skin(skinId: 1341, category: 1, name: "Shepherd of Smiles", type: "Default", portrait: "https://img.youtube.com/vi/pqOWWR9w03k/hqdefault.jpg", landscape: "", backupArchive: "", upgrades: [])
        ])
    ]
}

struct REINNutcrackerSkinsView: View {
    @State private var catalog: REINSkins3Catalog?
    @State private var verifiedURLs = Set<String>()
    @State private var heroNames = [Int: String]()
    @State private var search = ""
    @State private var selectedHero: REINSkins3Hero?
    @State private var showingLegendSkins = false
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

            Button {
                showingLegendSkins = true
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: "crown.fill").foregroundColor(.yellow)
                    Text("LEGEND SKINS").font(.system(size: 10, weight: .black)).foregroundColor(.white)
                    Spacer()
                    Text("VIEW DOWNLOADS").font(.system(size: 8, weight: .black, design: .monospaced)).foregroundColor(.yellow)
                    Image(systemName: "chevron.right").foregroundColor(.white.opacity(0.55))
                }
                .padding(12)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.yellow.opacity(0.25), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .sheet(isPresented: $showingLegendSkins) {
                NavigationView {
                    REINNutcrackerLegendSkinsView()
                        .toolbar {
                            ToolbarItem(placement: .navigationBarTrailing) {
                                Button("Done") { showingLegendSkins = false }
                            }
                        }
                }
                .navigationViewStyle(.stack)
            }

            HStack(spacing: 8) {
                stat(heroes.count, "HEROES")
                stat(heroes.reduce(0) { $0 + $1.skins.filter { $0.skinId > 0 }.count }, "SKINS")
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
                Text("\(hero.skins.filter { $0.skinId > 0 }.count) SKINS")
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

    private func loadCatalogResource<T: Decodable>(_ name: String) -> T? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json", subdirectory: "Catalog")
                ?? Bundle.main.url(forResource: name, withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private func loadSuggestedItems() -> [REINSkinSuggestedItem] {
        guard let url = Bundle.main.url(forResource: "missnapokita_hero_suggested", withExtension: "json", subdirectory: "Catalog")
                ?? Bundle.main.url(forResource: "missnapokita_hero_suggested", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([REINSkinSuggestedItem].self, from: data)) ?? []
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
            // Merge the four heroes missing from the archived NutCracker 1.8.2 roster.
            // The supplemental records contain only verified default-skin IDs; missing ZIPs stay empty.
            var mergedCatalog = REINSkins3CatalogMerger.merging(
                decoded,
                supplemental: loadCatalogResource("rein_nutcracker_supplemental_heroes")
                    ?? REINSkins3Catalog(heroes: [])
            )

            // Keep the newer 131–134 hero records even when the older supplemental JSON
            // already has an incomplete record for one of those IDs.
            mergedCatalog = REINSkins3CatalogMerger.merging(
                mergedCatalog,
                supplemental: REINSkins3Catalog(heroes: REINSkins3SupplementalCatalog.heroes)
            )

            // Apply explicit original-skin -> replacement ZIP relationships from the REIN upgrade catalog.
            if let upgradeCatalog: REINSkinUpgradeCatalog = loadCatalogResource("skin_upgrades") {
                mergedCatalog = REINSkins3CatalogMerger.mergingUpgradeGroups(
                    upgradeCatalog.skinUpgrades,
                    into: mergedCatalog
                )
            }

            // Add each hero's default-skin ZIPs from REIN's full skin library.
            if let skinLibrary: REINSkinLibraryCatalog = loadCatalogResource("skins") {
                mergedCatalog = REINSkins3CatalogMerger.mergingSkinLibrary(
                    skinLibrary.heroes,
                    into: mergedCatalog
                )
            }

            // Import the dedicated Custom catalog. Keep custom entries grouped under each hero's
            // default original skin; entries without a usable ZIP remain visible but cannot download.
            if let customEntries: [REINCustomSkinCatalogEntry] = loadCatalogResource("custom") {
                mergedCatalog = REINSkins3CatalogMerger.mergingCustomSkins(customEntries, into: mergedCatalog)
            }

            // Add the dedicated default-skin suggestions and currently published unreleased ZIPs.
            var suggestedItems = loadSuggestedItems()
            if let unreleased: REINSkinUnreleasedCatalog = loadCatalogResource("unreleased") {
                suggestedItems.append(contentsOf: unreleased.items)
            }
            mergedCatalog = REINSkins3CatalogMerger.mergingSuggestions(suggestedItems, into: mergedCatalog)

            guard mergedCatalog.heroes.count == 134 else {
                throw NSError(domain: "NutCracker", code: 5, userInfo: [
                    NSLocalizedDescriptionKey: "Expected 134 heroes after restoring the complete skin catalogs; found \(mergedCatalog.heroes.count)."
                ])
            }
            catalog = mergedCatalog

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

    private var skins: [REINSkins3Skin] { hero.skins.filter { $0.skinId > 0 }.sorted { $0.skinId < $1.skinId } }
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
                Text("\(hero.skins.filter { $0.skinId > 0 }.count) SKINS")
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

private struct REINNutcrackerLegendSkin: Identifiable {
    let id: String
    let hero: String
    let name: String
    let imageURL: URL?
    let archiveURL: URL
}

private struct REINNutcrackerLegendSkinsView: View {
    @State private var entries: [REINNutcrackerLegendSkin] = []
    @State private var isLoading = true
    @State private var downloading = Set<String>()
    @State private var alertText = ""
    @State private var showAlert = false
    @State private var statusText: String?

    private let panel = Color(red: 0.045, green: 0.04, blue: 0.075)
    private let accent = Color(red: 0.92, green: 0.72, blue: 0.24)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("LEGEND SKINS")
                        .font(.system(size: 21, weight: .black, design: .rounded))
                        .foregroundColor(.white)
                    Text("\(entries.count) Legend ZIP packages found in the bundled hero catalog.")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundColor(.white.opacity(0.6))
                }
                .padding(13)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 12))

                if isLoading {
                    ProgressView("Loading Legend skins…").tint(accent)
                        .frame(maxWidth: .infinity).padding(24)
                } else if entries.isEmpty {
                    Text("No Legend ZIP entries were found in the bundled catalog.")
                        .font(.system(size: 11)).foregroundColor(.orange)
                        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        .background(panel).clipShape(RoundedRectangle(cornerRadius: 10))
                } else {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(entries) { entry in
                            VStack(alignment: .leading, spacing: 7) {
                                AsyncImage(url: entry.imageURL) { phase in
                                    if let image = phase.image {
                                        image.resizable().scaledToFill()
                                    } else {
                                        ZStack {
                                            Color.white.opacity(0.05)
                                            Image(systemName: "crown.fill").foregroundColor(accent)
                                        }
                                    }
                                }
                                .frame(height: 126).frame(maxWidth: .infinity).clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                Text(entry.hero.uppercased())
                                    .font(.system(size: 8, weight: .black, design: .monospaced))
                                    .foregroundColor(accent)
                                Text(entry.name)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(.white)
                                    .lineLimit(2)
                                Button {
                                    download(entry)
                                } label: {
                                    Label(
                                        downloading.contains(entry.id) ? "DOWNLOADING…" : "DOWNLOAD ZIP",
                                        systemImage: downloading.contains(entry.id) ? "arrow.down.circle" : "arrow.down.to.line"
                                    )
                                    .font(.system(size: 8, weight: .black))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(accent.opacity(0.82))
                                    .clipShape(RoundedRectangle(cornerRadius: 7))
                                }
                                .buttonStyle(.plain)
                                .disabled(downloading.contains(entry.id))
                            }
                            .padding(8)
                            .background(panel)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }

                if let statusText {
                    Text(statusText)
                        .font(.system(size: 9))
                        .foregroundColor(statusText.localizedCaseInsensitiveContains("failed") ? .orange : .green)
                }
                Text("ZIPs are checked for a valid response and ZIP structure before saving to Documents/REINDownloads/NutCracker/Legend.")
                    .font(.system(size: 9)).foregroundColor(.white.opacity(0.48))
            }
            .padding(13)
        }
        .background(Color(red: 0.012, green: 0.015, blue: 0.022))
        .navigationTitle("Legend Skins")
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadEntries() }
        .alert("NutCracker • Legend", isPresented: $showAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(alertText)
        }
    }

    @MainActor
    private func loadEntries() async {
        do {
            let heroes = try await REINJuanchoHeroCatalog.fetchHeroes()
            var loaded: [REINNutcrackerLegendSkin] = []
            for hero in heroes {
                for skin in hero.skins {
                    let isLegend = skin.type.localizedCaseInsensitiveCompare("Legend") == .orderedSame
                        || skin.name.localizedCaseInsensitiveContains("Legend")
                    guard isLegend,
                          !(hero.slug == "harith" && skin.name.localizedCaseInsensitiveContains("EVOS")),
                          let archiveURL = skin.downloadURL else { continue }

                    let displayName: String
                    if hero.slug == "freya" && skin.name == "freya_002" {
                        displayName = "Galactic Vanquisher"
                    } else if hero.slug == "lesley" && skin.name == "lesley_006" {
                        displayName = "Angelic Agent"
                    } else {
                        displayName = skin.name
                    }
                    loaded.append(REINNutcrackerLegendSkin(
                        id: "\(hero.slug)|\(skin.id)",
                        hero: hero.name,
                        name: displayName,
                        imageURL: skin.imageURL,
                        archiveURL: archiveURL
                    ))
                }
            }
            entries = loaded.sorted {
                let order = $0.hero.localizedCaseInsensitiveCompare($1.hero)
                return order == .orderedSame
                    ? $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
                    : order == .orderedAscending
            }
            isLoading = false
        } catch {
            isLoading = false
            statusText = "Failed to load Legend catalog: \(error.localizedDescription)"
        }
    }

    @MainActor
    private func download(_ entry: REINNutcrackerLegendSkin) {
        guard downloading.insert(entry.id).inserted else { return }
        statusText = "Downloading \(entry.hero) — \(entry.name)…"
        Task {
            do {
                var request = URLRequest(url: entry.archiveURL)
                request.httpMethod = "GET"
                request.timeoutInterval = 120
                request.setValue("application/zip, application/octet-stream, */*", forHTTPHeaderField: "Accept")
                request.setValue("REIN-MLBB-Converter", forHTTPHeaderField: "User-Agent")
                let (temporaryURL, response) = try await URLSession.shared.download(for: request)
                guard let http = response as? HTTPURLResponse,
                      (200...299).contains(http.statusCode) else {
                    throw NSError(domain: "NutCrackerLegend", code: 1, userInfo: [
                        NSLocalizedDescriptionKey: "The source returned an invalid HTTP response."
                    ])
                }
                let finalURL = http.url ?? entry.archiveURL
                let host = finalURL.host?.lowercased() ?? ""
                guard finalURL.scheme?.lowercased() == "https",
                      host == "github.com" || host == "raw.githubusercontent.com"
                        || host == "codeload.github.com" || host.hasSuffix(".githubusercontent.com") else {
                    throw NSError(domain: "NutCrackerLegend", code: 2, userInfo: [
                        NSLocalizedDescriptionKey: "The download redirected to an untrusted host."
                    ])
                }
                let handle = try FileHandle(forReadingFrom: temporaryURL)
                let signature = Array(try handle.read(upToCount: 4) ?? Data())
                try handle.close()
                let isZIP = signature.starts(with: [0x50, 0x4B, 0x03, 0x04])
                    || signature.starts(with: [0x50, 0x4B, 0x05, 0x06])
                    || signature.starts(with: [0x50, 0x4B, 0x07, 0x08])
                guard isZIP else {
                    throw NSError(domain: "NutCrackerLegend", code: 3, userInfo: [
                        NSLocalizedDescriptionKey: "The downloaded file is not a ZIP archive."
                    ])
                }
                let summary = try REINSkinZIPPreflight.inspect(at: temporaryURL)
                let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("REINDownloads", isDirectory: true)
                    .appendingPathComponent("NutCracker", isDirectory: true)
                    .appendingPathComponent("Legend", isDirectory: true)
                try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
                let safeHero = entry.hero.components(separatedBy: CharacterSet.alphanumerics.inverted)
                    .filter { !$0.isEmpty }.joined(separator: "-")
                let safeSkin = entry.name.components(separatedBy: CharacterSet.alphanumerics.inverted)
                    .filter { !$0.isEmpty }.joined(separator: "-")
                let suffix = String(UUID().uuidString.prefix(8))
                let destination = root.appendingPathComponent("\(safeHero)_\(safeSkin)_\(suffix).zip")
                try FileManager.default.moveItem(at: temporaryURL, to: destination)
                statusText = "Saved \(entry.hero) — \(entry.name) (\(summary.fileCount) files)."
                alertText = "ZIP checked and saved to Documents/REINDownloads/NutCracker/Legend/\(destination.lastPathComponent)"
                showAlert = true
            } catch {
                statusText = "Download failed for \(entry.hero) — \(entry.name): \(error.localizedDescription)"
            }
            downloading.remove(entry.id)
        }
    }
}
