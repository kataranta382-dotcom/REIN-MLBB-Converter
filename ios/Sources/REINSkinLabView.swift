import SwiftUI

/// REIN Skin Lab groups the existing catalog-backed Skin Slots converter with
/// inspection and validation entry points. It does not claim unsupported
/// cross-hero or custom-character conversions are compatible.
struct REINSkinLabView: View {
    let onConvert: (URL, String) -> Void

    @State private var activeTool = "Skin Swap"
    @State private var showToolInfo = false

    private let accent = Color(red: 0.92, green: 0.10, blue: 0.16)
    private let panel = Color(red: 0.075, green: 0.025, blue: 0.04)

    private let tools: [(String, String, String, String)] = [
        ("Skin Library", "square.stack.3d.up.fill", "Browse available replacement packages", "The current package catalog is used by Skin Swap. Packages without a verified source are not offered as downloadable replacements."),
        ("Asset Inspector", "doc.text.magnifyingglass", "Inspect package contents and dependencies", "Package inspection is a planned tool. The current flow validates ZIP format before passing the package to the existing converter."),
        ("Compatibility Check", "checkmark.shield.fill", "Check hero, rig and asset compatibility", "Compatibility must be established from actual model, skeleton, animation and dependency data. A matching hero or rarity label alone is not proof."),
        ("Build Replacement", "shippingbox.fill", "Download, convert and package a selected swap", "Uses the existing catalog-backed Download & Convert pipeline. Unsupported cross-hero or custom-character swaps are not treated as verified."),
        ("Replacement Manager", "clock.arrow.circlepath", "Review replacement outputs", "Converted files remain available through the existing converter output and file-sharing workflow."),
        ("Battle Emotes", "face.smiling.fill", "Browse and download battle emote packages", "Battle Emotes catalog from the bundled GitHub JSON data."),
        ("Battle Recalls", "arrow.uturn.backward.circle.fill", "Browse and download battle recall packages", "Battle Recalls catalog from the bundled GitHub JSON data."),
        ("Maps", "map.fill", "Browse and download map packages", "Map packs and available variants from the bundled GitHub JSON data.")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.system(size: 25, weight: .black))
                        .foregroundColor(accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("REIN SKIN LAB")
                            .font(.system(size: 22, weight: .black, design: .rounded))
                            .tracking(1.1)
                            .foregroundColor(.white)
                        Text("SWAP BEYOND RARITY")
                            .font(.system(size: 9, weight: .black))
                            .tracking(2)
                            .foregroundColor(accent)
                    }
                    Spacer()
                    Image(systemName: "sparkles")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(accent.opacity(0.8))
                }
                Text("Pumili ng original hero at skin slot, pagkatapos pumili ng replacement package.")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
            }
            .padding(15)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 16))

            toolButton("Skin Swap", icon: "arrow.left.arrow.right", subtitle: "Choose an original slot and replacement skin", selected: activeTool == "Skin Swap") {
                activeTool = "Skin Swap"
                showToolInfo = false
            }

            if activeTool == "Skin Swap" {
                REINSkinToSkinView { url, title in
                    onConvert(url, title)
                }
            } else if activeTool == "Battle Emotes" {
                REINSkinDownloadsView(onDownloaded: { url, title in
                    onConvert(url, title)
                }, initialCategory: "Emotes")
            } else if activeTool == "Battle Recalls" {
                REINSkinDownloadsView(onDownloaded: { url, title in
                    onConvert(url, title)
                }, initialCategory: "Recalls")
            } else if activeTool == "Maps" {
                REINSkinDownloadsView(onDownloaded: { url, title in
                    onConvert(url, title)
                }, initialCategory: "Maps")
            } else if activeTool == "Build Replacement" {
                REINSkinLabPackageReplacementView()
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text(activeTool.uppercased())
                        .font(.system(size: 12, weight: .black))
                        .foregroundColor(accent)
                    if let tool = tools.first(where: { $0.0 == activeTool }) {
                        Text(tool.3)
                            .font(.system(size: 11))
                            .foregroundColor(.gray)
                    }
                    Text("Select Build Replacement to run the local Art/UI package matching workflow. Asset Inspector and Compatibility Check remain report-only until per-object Unity dependency validation is available.")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.white.opacity(0.8))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(tools.indices, id: \.self) { index in
                    let tool = tools[index]
                    toolButton(tool.0, icon: tool.1, subtitle: tool.2, selected: activeTool == tool.0) {
                        activeTool = tool.0
                        showToolInfo = true
                    }
                }
            }

            Text("NOTE: Cross-rarity is a selection goal, not automatic proof of asset compatibility. Cross-hero and custom-character swaps require verified rig, animation, effect and dependency mapping.")
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(.gray)
                .padding(.horizontal, 3)
        }
    }

    private func toolButton(_ title: String, icon: String, subtitle: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: icon)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(accent)
                    Spacer()
                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(accent)
                    }
                }
                Text(title)
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(.white)
                Text(subtitle)
                    .font(.system(size: 9))
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
            .padding(12)
            .background(selected ? accent.opacity(0.16) : panel)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(selected ? accent.opacity(0.55) : Color.white.opacity(0.07), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
