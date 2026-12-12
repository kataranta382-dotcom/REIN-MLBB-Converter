import SwiftUI

private enum REINJuanchoPalette {
    static let navy = Color(red: 0.045, green: 0.105, blue: 0.22)
    static let gold = Color(red: 0.96, green: 0.76, blue: 0.29)
    static let mutedGold = Color(red: 0.78, green: 0.63, blue: 0.30)
}

struct REINJuanchoForYouView: View {
    let onImportSkin: (URL, String, String?) -> Void

    private var skinCount: Int {
        REINJuanchoMasterKitCatalog.entries.filter { $0.category == "Skins" }.count
    }

    private var upgradeCount: Int {
        REINJuanchoMasterKitCatalog.entries.filter { $0.category == "Skin Upgrades" }.count
    }

    private var customCount: Int {
        REINJuanchoMasterKitCatalog.entries.filter {
            $0.category == "Custom Skins" || $0.category == "Meme Skins"
        }.count
    }

    private var suggestedCount: Int {
        REINJuanchoMasterKitCatalog.entries.filter { $0.category == "Suggested Skins" }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 13) {
                ZStack {
                    RoundedRectangle(cornerRadius: 15)
                        .stroke(REINJuanchoPalette.gold, lineWidth: 1.5)
                        .frame(width: 58, height: 58)
                    Image(systemName: "sparkles")
                        .font(.system(size: 25, weight: .bold))
                        .foregroundColor(REINJuanchoPalette.gold)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("REIN TOOLKIT")
                        .font(.system(size: 22, weight: .black))
                        .foregroundColor(REINJuanchoPalette.gold)
                    Text("MLBB SKINS • EFFECTS • BATTLEFIELDS")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(REINJuanchoPalette.mutedGold)
                }
                Spacer(minLength: 0)
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 22))
                    .foregroundColor(REINJuanchoPalette.gold)
            }
            .padding(16)
            .background(REINJuanchoPalette.navy)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(REINJuanchoPalette.gold.opacity(0.8), lineWidth: 1))

            HStack(spacing: 0) {
                metric(value: "\(skinCount)", title: "SKIN PACKS")
                Rectangle().fill(REINJuanchoPalette.gold.opacity(0.35)).frame(width: 1, height: 34)
                metric(value: "\(upgradeCount)", title: "UPGRADES")
                Rectangle().fill(REINJuanchoPalette.gold.opacity(0.35)).frame(width: 1, height: 34)
                metric(value: "\(customCount)", title: "CUSTOM / MEME")
                Rectangle().fill(REINJuanchoPalette.gold.opacity(0.35)).frame(width: 1, height: 34)
                metric(value: "\(suggestedCount)", title: "SUGGESTED")
            }
            .padding(.vertical, 14)
            .background(REINJuanchoPalette.navy)
            .clipShape(RoundedRectangle(cornerRadius: 15))

            VStack(alignment: .leading, spacing: 5) {
                Text("Skin Library")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.white)
                Text("Browse the complete skin library, including official skins, upgrades, custom skins, meme skins, and suggested packages. Artwork previews prioritize the target skin; ZIP downloads are imported for source-slot verification before conversion.")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.68))
                    .fixedSize(horizontal: false, vertical: true)
            }

            REINSkinDownloadsView(
                onDownloaded: { _, _ in },
                onDownloadedWithSkinID: onImportSkin,
                initialCategory: "All",
                downloadOnly: false,
                categoryChoices: ["All", "Skins", "Skin Upgrades", "Backup Slots", "Custom Skins", "Meme Skins", "Suggested Skins", "Radiant Kits", "Vulcan Skins"],
                allowedCategories: ["Skins", "Skin Upgrades", "Backup Slots", "Custom Skins", "Meme Skins", "Suggested Skins", "Radiant Kits", "Vulcan Skins"]
            )
        }
        .padding(.bottom, 8)
    }

    private func metric(value: String, title: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 18, weight: .black, design: .rounded))
                .foregroundColor(REINJuanchoPalette.gold)
            Text(title)
                .font(.system(size: 8, weight: .black))
                .foregroundColor(.white.opacity(0.68))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }
}

struct REINJuanchoMoreMenuView: View {
    struct Tool: Identifiable {
        let title: String
        let subtitle: String
        let symbol: String
        var id: String { title }
    }

    let onSelect: (String) -> Void

    private let tools: [Tool] = [
        .init(title: "Converter", subtitle: "Convert Unity assets and ZIP packages", symbol: "arrow.left.arrow.right"),
        .init(title: "Custom Skins", subtitle: "Community ZIP vault and editable slots", symbol: "person.crop.square"),
        .init(title: "Skin Lab", subtitle: "Skin replacement and package tools", symbol: "wand.and.stars"),
        .init(title: "SSkinScale", subtitle: "Skin ID Slot, script offset and scale", symbol: "slider.horizontal.3"),
        .init(title: "Batch Patch", subtitle: "Create 3105 and 5013 patch files", symbol: "square.stack.3d.up"),
        .init(title: "Tools", subtitle: "Options and conversion diagnostics", symbol: "wrench.and.screwdriver")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("MORE")
                    .font(.system(size: 25, weight: .black))
                    .foregroundColor(REINJuanchoPalette.gold)
                Text("Converter and advanced tools")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.65))
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(tools) { tool in
                    Button {
                        onSelect(tool.title)
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            Image(systemName: tool.symbol)
                                .font(.system(size: 21, weight: .bold))
                                .foregroundColor(REINJuanchoPalette.gold)
                                .frame(width: 42, height: 42)
                                .background(REINJuanchoPalette.gold.opacity(0.12))
                                .clipShape(RoundedRectangle(cornerRadius: 11))
                            Text(tool.title)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)
                            Text(tool.subtitle)
                                .font(.system(size: 10))
                                .foregroundColor(.white.opacity(0.63))
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                            HStack {
                                Text("OPEN")
                                    .font(.system(size: 8, weight: .black))
                                    .foregroundColor(REINJuanchoPalette.gold)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 9, weight: .black))
                                    .foregroundColor(REINJuanchoPalette.gold)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 124, alignment: .leading)
                        .padding(12)
                        .background(REINJuanchoPalette.navy)
                        .clipShape(RoundedRectangle(cornerRadius: 15))
                        .overlay(RoundedRectangle(cornerRadius: 15).stroke(REINJuanchoPalette.gold.opacity(0.24), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct REINJuanchoBottomNavigation: View {
    private struct Tab: Identifiable {
        let title: String
        let symbol: String
        var id: String { title }
    }

    let selected: String
    let onSelect: (String) -> Void

    private let tabs: [Tab] = [
        .init(title: "For You", symbol: "sparkles"),
        .init(title: "Heroes", symbol: "person.3.fill"),
        .init(title: "Effects", symbol: "wand.and.stars"),
        .init(title: "Fields", symbol: "map.fill"),
        .init(title: "More", symbol: "square.grid.2x2.fill")
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs) { tab in
                Button {
                    onSelect(tab.title)
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 20, weight: .semibold))
                        Text(tab.title)
                            .font(.system(size: 9, weight: .semibold))
                    }
                    .foregroundColor(selected == tab.title ? REINJuanchoPalette.gold : .white.opacity(0.86))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(selected == tab.title ? REINJuanchoPalette.gold.opacity(0.12) : Color.clear)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background(Color(red: 0.025, green: 0.045, blue: 0.08).opacity(0.97))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: 12, y: 4)
        .padding(.horizontal, 18)
        .padding(.top, 8)
        .padding(.bottom, 5)
    }
}
