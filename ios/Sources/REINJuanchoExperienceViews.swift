import SwiftUI

private enum REINJuanchoPalette {
    static let panel = Color(red: 0.10, green: 0.095, blue: 0.13)
    static let red = Color(red: 0.65, green: 0.43, blue: 1.0)
    static let mutedRed = Color(red: 0.38, green: 0.20, blue: 0.72)
    static let edge = Color.white.opacity(0.11)
}


struct REINJuanchoSectionHeader: View {
    let title: String
    let subtitle: String
    let symbol: String

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(LinearGradient(
                        colors: [REINJuanchoPalette.red.opacity(0.22), REINJuanchoPalette.red.opacity(0.06)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                RoundedRectangle(cornerRadius: 14)
                    .stroke(REINJuanchoPalette.red.opacity(0.38), lineWidth: 1)
                Image(systemName: symbol)
                    .font(.system(size: 19, weight: .bold))
                    .foregroundColor(REINJuanchoPalette.red)
            }
            .frame(width: 46, height: 46)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("REIN / WORKSPACE")
                        .font(.system(size: 8, weight: .black, design: .monospaced))
                        .tracking(1.2)
                        .foregroundColor(.white.opacity(0.56))
                    Spacer(minLength: 3)
                    Circle().fill(Color(red: 0.25, green: 0.82, blue: 0.58)).frame(width: 6, height: 6)
                    Text("READY")
                        .font(.system(size: 8, weight: .black, design: .monospaced))
                        .tracking(0.6)
                        .foregroundColor(Color(red: 0.38, green: 0.88, blue: 0.66))
                }
                Text(title.uppercased())
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .tracking(0.55)
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(subtitle)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundColor(.white.opacity(0.58))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(13)
        .background(.ultraThinMaterial)
        .background(REINJuanchoPalette.panel.opacity(0.82))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(LinearGradient(
                    colors: [Color.white.opacity(0.18), REINJuanchoPalette.red.opacity(0.22), Color.white.opacity(0.05)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.22), radius: 12, y: 5)
    }
}

struct REINJuanchoForYouView: View {
    private struct ActionItem: Identifiable {
        let title: String
        let subtitle: String
        let symbol: String
        let route: String
        var id: String { title }
    }

    let onOpenTool: (String) -> Void
    @AppStorage("reinSoundEffectsEnabled") private var soundEffectsEnabled = true

    private let actions: [ActionItem] = [
        .init(title: "Converter", subtitle: "Convert Android ZIP and Unity bundles", symbol: "arrow.left.arrow.right", route: "Converter"),
        .init(title: "Skin Browser", subtitle: "Browse, download and convert skin packs", symbol: "person.crop.rectangle.stack", route: "Skin Browser"),
        .init(title: "Batch Patch", subtitle: "Create ZIP or .3105 patch outputs", symbol: "square.stack.3d.up.fill", route: "Batch Patch"),
        .init(title: "Tools", subtitle: "Diagnostics and advanced options", symbol: "wrench.and.screwdriver.fill", route: "Tools"),
        .init(title: "Sacred Statues", subtitle: "View MLBB statue previews and artwork", symbol: "crown.fill", route: "Sacred Statues")
    ]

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
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13)
                        .fill(REINJuanchoPalette.red.opacity(0.14))
                        .frame(width: 48, height: 48)
                    RoundedRectangle(cornerRadius: 13)
                        .stroke(REINJuanchoPalette.red.opacity(0.85), lineWidth: 1.2)
                        .frame(width: 48, height: 48)
                    Image(systemName: "bolt.shield.fill")
                        .font(.system(size: 22, weight: .black))
                        .foregroundColor(REINJuanchoPalette.red)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text("REIN MLBB")
                        .font(.system(size: 20, weight: .black, design: .rounded))
                        .tracking(0.5)
                        .foregroundColor(.white)
                    Text("CONVERTER • SKIN TOOLKIT")
                        .font(.system(size: 8, weight: .heavy, design: .monospaced))
                        .tracking(1.1)
                        .foregroundColor(.white.opacity(0.55))
                }
                Spacer(minLength: 4)
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.system(size: 10, weight: .bold))
                    Text("SESSION ACTIVE")
                        .font(.system(size: 8, weight: .black))
                        .tracking(0.5)
                }
                .foregroundColor(REINJuanchoPalette.red)
                .padding(.horizontal, 9)
                .padding(.vertical, 8)
                .background(REINJuanchoPalette.red.opacity(0.12))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(REINJuanchoPalette.red.opacity(0.35), lineWidth: 1))
            }
            .padding(.top, 2)

            HStack(spacing: 10) {
                Image(systemName: soundEffectsEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .foregroundColor(REINJuanchoPalette.red)
                VStack(alignment: .leading, spacing: 2) {
                    Text("INTERFACE SOUNDS")
                        .font(.system(size: 9, weight: .black))
                        .tracking(0.8)
                        .foregroundColor(.white)
                    Text(soundEffectsEnabled ? "Tap and conversion sounds enabled" : "Sound effects muted")
                        .font(.system(size: 8, weight: .medium))
                        .foregroundColor(.white.opacity(0.55))
                }
                Spacer()
                Toggle("Interface sounds", isOn: $soundEffectsEnabled)
                    .labelsHidden()
                    .tint(REINJuanchoPalette.red)
                    .scaleEffect(0.82, anchor: .trailing)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial)
            .background(REINJuanchoPalette.panel.opacity(0.72))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.07), lineWidth: 1))

            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 20)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.15, green: 0.075, blue: 0.25),
                                Color(red: 0.10, green: 0.095, blue: 0.13),
                                Color(red: 0.025, green: 0.03, blue: 0.04)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Circle()
                    .stroke(REINJuanchoPalette.red.opacity(0.22), lineWidth: 20)
                    .frame(width: 190, height: 190)
                    .offset(x: 235, y: -48)
                Circle()
                    .fill(REINJuanchoPalette.red.opacity(0.09))
                    .frame(width: 128, height: 128)
                    .blur(radius: 15)
                    .offset(x: 265, y: 24)
                VStack(alignment: .leading, spacing: 9) {
                    Text("REIN • VIOLET WORKSPACE")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .tracking(2.2)
                        .foregroundColor(REINJuanchoPalette.red)
                    Text("YOUR MLBB\nWORKSTATION")
                        .font(.system(size: 27, weight: .black, design: .rounded))
                        .tracking(0.3)
                        .foregroundColor(.white)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Convert skins. Manage slots. Build patches.")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white.opacity(0.68))
                    Button {
                        REINSoundEffects.shared.play(.tap)
                        onOpenTool("Converter")
                    } label: {
                        HStack(spacing: 8) {
                            Text("OPEN CONVERTER")
                                .font(.system(size: 10, weight: .black))
                                .tracking(0.8)
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 9, weight: .black))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(LinearGradient(colors: [REINJuanchoPalette.mutedRed, REINJuanchoPalette.red], startPoint: .leading, endPoint: .trailing))
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 3)
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 208)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(LinearGradient(colors: [REINJuanchoPalette.red.opacity(0.55), Color.white.opacity(0.12), Color.white.opacity(0.04)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1))
            .shadow(color: REINJuanchoPalette.red.opacity(0.10), radius: 18, y: 7)

            HStack(spacing: 0) {
                metric(value: "\(skinCount)", title: "SKIN PACKS")
                metricDivider
                metric(value: "\(upgradeCount)", title: "UPGRADES")
                metricDivider
                metric(value: "\(customCount)", title: "CUSTOM")
                metricDivider
                metric(value: "\(suggestedCount)", title: "SUGGESTED")
            }
            .padding(.vertical, 13)
            .background(.ultraThinMaterial).background(REINJuanchoPalette.panel.opacity(0.72))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.07), lineWidth: 1))

            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    Text("QUICK ACCESS")
                        .font(.system(size: 12, weight: .black, design: .monospaced))
                        .tracking(1.3)
                        .foregroundColor(.white)
                    Spacer()
                    Text("QUICK LAUNCH")
                        .font(.system(size: 8, weight: .black, design: .monospaced))
                        .foregroundColor(.white.opacity(0.42))
                }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(actions) { item in
                        Button {
                            REINSoundEffects.shared.play(.tap)
                            onOpenTool(item.route)
                        } label: {
                            VStack(alignment: .leading, spacing: 9) {
                                HStack {
                                    Image(systemName: item.symbol)
                                        .font(.system(size: 17, weight: .bold))
                                        .foregroundColor(REINJuanchoPalette.red)
                                        .frame(width: 40, height: 40)
                                        .background(REINJuanchoPalette.red.opacity(0.18))
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                    Spacer()
                                    Image(systemName: "arrow.up.right")
                                        .font(.system(size: 9, weight: .black))
                                        .foregroundColor(.white.opacity(0.35))
                                }
                                Text(item.title)
                                    .font(.system(size: 13, weight: .black))
                                    .foregroundColor(.white)
                                Text(item.subtitle)
                                    .font(.system(size: 9, weight: .medium))
                                    .foregroundColor(.white.opacity(0.56))
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                            .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
                            .padding(12)
                            .background(.ultraThinMaterial).background(REINJuanchoPalette.panel.opacity(0.72))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(REINJuanchoPalette.red.opacity(0.24), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack(spacing: 8) {
                Image(systemName: "info.circle.fill")
                    .foregroundColor(REINJuanchoPalette.red)
                Text("Skin Browser keeps original ZIP packages separate until you choose Convert.")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundColor(.white.opacity(0.58))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.ultraThinMaterial).background(REINJuanchoPalette.panel.opacity(0.58))
            .clipShape(RoundedRectangle(cornerRadius: 11))
        }
        .padding(.bottom, 10)
    }

    private var metricDivider: some View {
        Rectangle()
            .fill(REINJuanchoPalette.red.opacity(0.24))
            .frame(width: 1, height: 30)
    }

    private func metric(value: String, title: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 17, weight: .black, design: .rounded))
                .foregroundColor(REINJuanchoPalette.red)
            Text(title)
                .font(.system(size: 7, weight: .black))
                .tracking(0.5)
                .foregroundColor(.white.opacity(0.58))
                .lineLimit(1)
                .minimumScaleFactor(0.65)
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
        .init(title: "Skin Browser", subtitle: "Browse and convert skin ZIP packages", symbol: "person.crop.rectangle.stack"),
        .init(title: "AetherFX", subtitle: "Import and inspect AetherFX skin catalog metadata", symbol: "sparkles"),
        .init(title: "Batch Patch", subtitle: "Create .3105 patch files", symbol: "square.stack.3d.up"),
        .init(title: "Tools", subtitle: "Options and conversion diagnostics", symbol: "wrench.and.screwdriver"),
        .init(title: "NIX Vault", subtitle: "Browse the bundled NIX asset library", symbol: "shippingbox.fill"),
        .init(title: "NIX Assets", subtitle: "Browse recalls, emotes, graffiti, vehicles and preparation resources", symbol: "sparkles"),
        .init(title: "File Injection", subtitle: "Backup, inspect and restore assets", symbol: "folder.badge.plus"),
        .init(title: "Skin Replacement", subtitle: "Replace a skin slot and keep a restore copy", symbol: "arrow.triangle.2.circlepath"),
        .init(title: "Sacred Statues", subtitle: "Gallery of MLBB Sacred Statue artwork", symbol: "crown.fill")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("MORE")
                    .font(.system(size: 25, weight: .black))
                    .foregroundColor(REINJuanchoPalette.red)
                Text("Converter and advanced tools")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.65))
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(tools) { tool in
                    Button {
                        REINSoundEffects.shared.play(.tap)
                        onSelect(tool.title)
                    } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            Image(systemName: tool.symbol)
                                .font(.system(size: 21, weight: .bold))
                                .foregroundColor(REINJuanchoPalette.red)
                                .frame(width: 42, height: 42)
                                .background(REINJuanchoPalette.red.opacity(0.12))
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
                                    .foregroundColor(REINJuanchoPalette.red)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 9, weight: .black))
                                    .foregroundColor(REINJuanchoPalette.red)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 124, alignment: .leading)
                        .padding(12)
                        .background(.ultraThinMaterial).background(REINJuanchoPalette.panel.opacity(0.72))
                        .clipShape(RoundedRectangle(cornerRadius: 15))
                        .overlay(RoundedRectangle(cornerRadius: 15).stroke(REINJuanchoPalette.red.opacity(0.24), lineWidth: 1))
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
        let route: String
        let symbol: String
        var id: String { route }
    }

    let selected: String
    let onSelect: (String) -> Void

    private let tabs: [Tab] = [
        .init(title: "For You", route: "For You", symbol: "sparkles"),
        .init(title: "Heroes", route: "Heroes", symbol: "person.3.fill"),
        .init(title: "Upgrades", route: "Upgrades", symbol: "arrow.up.right"),
        .init(title: "Effects", route: "Effects", symbol: "wand.and.stars"),
        .init(title: "Fields", route: "Fields", symbol: "map.fill"),
        .init(title: "NutCracker", route: "NutCracker", symbol: "square.grid.3x3.fill"),
        .init(title: "More", route: "More", symbol: "square.grid.2x2.fill")
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs) { tab in
                Button {
                    REINSoundEffects.shared.play(.tap)
                    onSelect(tab.route)
                } label: {
                    VStack(spacing: 5) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 17, weight: .semibold))
                        Text(tab.title)
                            .font(.system(size: 8, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .foregroundColor(selected == tab.title ? REINJuanchoPalette.red : .white.opacity(0.86))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(selected == tab.title ? REINJuanchoPalette.red.opacity(0.20) : Color.clear)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(selected == tab.title ? REINJuanchoPalette.red.opacity(0.55) : Color.clear, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background(.ultraThinMaterial)
        .background(Color(red: 0.035, green: 0.04, blue: 0.055).opacity(0.82))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(LinearGradient(colors: [Color.white.opacity(0.24), REINJuanchoPalette.red.opacity(0.22), Color.white.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1))
        .shadow(color: .black.opacity(0.48), radius: 18, y: 7)
        .shadow(color: REINJuanchoPalette.red.opacity(0.07), radius: 12, y: 0)
        .padding(.horizontal, 10)
        .padding(.top, 8)
        .padding(.bottom, 5)
    }
}
