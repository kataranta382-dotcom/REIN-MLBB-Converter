import SwiftUI

private struct REINSacredStatue: Identifiable {
    let id: String
    let hero: String
    let title: String
    let type: String
    let artworkURL: String
    let note: String
}

struct REINSacredStatuesView: View {
    @State private var searchText = ""
    @State private var selectedFilter = "All"
    @State private var selectedStatue: REINSacredStatue?

    private let violet = Color(red: 0.56, green: 0.34, blue: 0.96)
    private let panel = Color(red: 0.045, green: 0.04, blue: 0.075)
    private let filters = ["All", "Twilight Coin", "Featured", "Advanced", "Starlight"]

    private let statues: [REINSacredStatue] = [
        .init(id: "jawhead", hero: "Jawhead", title: "Steel Fortress", type: "Twilight Coin",
              artworkURL: "https://i0.wp.com/esportsnesia.com/wp-content/uploads/2023/01/Jawhead-Steel-Fortress-1.jpg",
              note: "Hero-specific Sacred Statue preview."),
        .init(id: "angela", hero: "Angela", title: "Lovely Puppet", type: "Twilight Coin",
              artworkURL: "https://i0.wp.com/esportsnesia.com/wp-content/uploads/2023/01/Angela-Lovely-Puppet-1.jpg",
              note: "Hero-specific Sacred Statue preview."),
        .init(id: "lesley", hero: "Lesley", title: "Master Gunner", type: "Twilight Coin",
              artworkURL: "https://i0.wp.com/esportsnesia.com/wp-content/uploads/2023/01/Lesley-%E2%80%93-Master-Gunner-1.jpg",
              note: "Hero-specific Sacred Statue preview."),
        .init(id: "tigreal", hero: "Tigreal", title: "Fearless Spirit", type: "Twilight Coin",
              artworkURL: "https://i0.wp.com/esportsnesia.com/wp-content/uploads/2023/01/Tigreal-%E2%80%93-Fearless-Spirit-1.jpg",
              note: "Hero-specific Sacred Statue preview."),
        .init(id: "pharsa", hero: "Pharsa", title: "Flying Wing", type: "Twilight Coin",
              artworkURL: "https://i0.wp.com/esportsnesia.com/wp-content/uploads/2023/01/Pharsa-%E2%80%93-Flying-Wing-1.jpg",
              note: "Hero-specific Sacred Statue preview."),
        .init(id: "eudora", hero: "Eudora", title: "Thunderbolt Sorcerer", type: "Twilight Coin",
              artworkURL: "https://i0.wp.com/esportsnesia.com/wp-content/uploads/2023/01/Eudora-%E2%80%93-Thunderbolt-Sorcerer-1.jpg",
              note: "Hero-specific Sacred Statue preview."),
        .init(id: "miya", hero: "Miya", title: "Moonlight Arrow", type: "Twilight Coin",
              artworkURL: "https://i0.wp.com/esportsnesia.com/wp-content/uploads/2023/01/Miya-%E2%80%93-Moonlight-Arrow-1.jpg",
              note: "Hero-specific Sacred Statue preview."),
        .init(id: "zilong", hero: "Zilong", title: "Glorious General", type: "Twilight Coin",
              artworkURL: "https://i0.wp.com/esportsnesia.com/wp-content/uploads/2023/01/Zilong-%E2%80%93-Glorious-General-1.jpg",
              note: "Hero-specific Sacred Statue preview."),
        .init(id: "gusion", hero: "Gusion", title: "Blade Killer", type: "Twilight Coin",
              artworkURL: "https://i0.wp.com/esportsnesia.com/wp-content/uploads/2023/01/Gusion-%E2%80%93-Blade-Killer-1.jpg",
              note: "Hero-specific Sacred Statue preview."),
        .init(id: "aldous", hero: "Aldous", title: "Dungeon Guardian", type: "Featured",
              artworkURL: "https://image.ggwp.id/post/20250305/SecredStatue3.jpg",
              note: "Featured in-game statue preview."),
        .init(id: "roger", hero: "Roger", title: "The Warlord", type: "Featured",
              artworkURL: "https://image.ggwp.id/post/20250305/SecredStatue5.jpg",
              note: "Featured in-game statue preview."),
        .init(id: "gamakichi", hero: "Gamakichi", title: "Advanced / Common Statue", type: "Advanced",
              artworkURL: "https://pbs.twimg.com/media/GdruHBnbsAEegCU.jpg",
              note: "The MLBB × Naruto Common Sacred Statue can be used with any hero. The official MLBB announcement describes it as the first Advanced Sacred Statue."),
        .init(id: "lukas-franco", hero: "Lukas & Franco", title: "Starlight Statues", type: "Starlight",
              artworkURL: "https://pbs.twimg.com/media/HXf0-65a8AEEawq?format=jpg&name=large",
              note: "Combined official-community preview showing the two Starlight statue designs.")
    ]

    private var filteredStatues: [REINSacredStatue] {
        statues.filter { statue in
            let filterMatch = selectedFilter == "All" || statue.type == selectedFilter
            let queryMatch = searchText.isEmpty
                || statue.hero.localizedCaseInsensitiveContains(searchText)
                || statue.title.localizedCaseInsensitiveContains(searchText)
            return filterMatch && queryMatch
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            heroHeader

            HStack(spacing: 8) {
                summaryPill(value: "13", label: "PREVIEW ENTRIES", symbol: "photo.stack")
                summaryPill(value: "9", label: "TWILIGHT COIN", symbol: "sparkles")
            }

            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(violet)
                TextField("Search hero or statue name", text: $searchText)
                    .font(.system(size: 12))
                    .foregroundColor(.white)
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundColor(.gray)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(12)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.09), lineWidth: 1))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(filters, id: \.self) { filter in
                        Button {
                            selectedFilter = filter
                        } label: {
                            Text(filter.uppercased())
                                .font(.system(size: 8, weight: .black))
                                .tracking(0.5)
                                .foregroundColor(selectedFilter == filter ? .white : .white.opacity(0.68))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 9)
                                .background(selectedFilter == filter ? violet.opacity(0.30) : panel)
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(violet.opacity(selectedFilter == filter ? 0.7 : 0.18), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack {
                Text(selectedFilter == "All" ? "STATUE GALLERY" : selectedFilter.uppercased())
                    .font(.system(size: 10, weight: .black))
                    .tracking(1.1)
                    .foregroundColor(.white)
                Spacer()
                Text("\(filteredStatues.count) ITEMS")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundColor(violet)
            }

            if filteredStatues.isEmpty {
                Text("No Sacred Statue matches your search.")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.58))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 26)
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 12) {
                    ForEach(filteredStatues) { statue in
                        statueCard(statue)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                Label("PREVIEW CATALOG", systemImage: "info.circle.fill")
                    .font(.system(size: 9, weight: .black))
                    .foregroundColor(violet)
                Text("Images are remote previews. This section does not install or download Sacred Statue game files. ZIP sources must be verified before adding download or conversion actions.")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundColor(.white.opacity(0.58))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(violet.opacity(0.2), lineWidth: 1))
        }
        .sheet(item: $selectedStatue) { statue in
            statueDetail(statue)
                .preferredColorScheme(.dark)
        }
    }

    private var heroHeader: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 15)
                    .fill(LinearGradient(colors: [violet.opacity(0.36), violet.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing))
                RoundedRectangle(cornerRadius: 15)
                    .stroke(violet.opacity(0.62), lineWidth: 1)
                Image(systemName: "crown.fill")
                    .font(.system(size: 23, weight: .black))
                    .foregroundColor(violet)
            }
            .frame(width: 52, height: 52)

            VStack(alignment: .leading, spacing: 4) {
                Text("SACRED STATUES")
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .tracking(0.7)
                    .foregroundColor(.white)
                Text("MOBILE LEGENDS • VISUAL COLLECTION")
                    .font(.system(size: 8, weight: .black, design: .monospaced))
                    .tracking(0.8)
                    .foregroundColor(violet)
                Text("Browse statue artwork and hero-specific designs.")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundColor(.white.opacity(0.6))
            }
            Spacer(minLength: 0)
        }
        .padding(13)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(violet.opacity(0.26), lineWidth: 1))
    }

    private func summaryPill(value: String, label: String, symbol: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(violet)
            VStack(alignment: .leading, spacing: 1) {
                Text(value)
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                Text(label)
                    .font(.system(size: 7, weight: .black))
                    .tracking(0.45)
                    .foregroundColor(.white.opacity(0.54))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 11))
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(violet.opacity(0.18), lineWidth: 1))
    }

    private func statueCard(_ statue: REINSacredStatue) -> some View {
        Button {
            selectedStatue = statue
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                ZStack(alignment: .bottomLeading) {
                    statueImage(statue, height: 150)
                    LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .center, endPoint: .bottom)
                    Text(statue.type.uppercased())
                        .font(.system(size: 7, weight: .black))
                        .tracking(0.45)
                        .foregroundColor(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 5)
                        .background(violet.opacity(0.85))
                        .clipShape(Capsule())
                        .padding(8)
                }
                .frame(height: 150)
                .clipShape(RoundedRectangle(cornerRadius: 11))

                VStack(alignment: .leading, spacing: 3) {
                    Text(statue.hero)
                        .font(.system(size: 12, weight: .black))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Text(statue.title)
                        .font(.system(size: 9, weight: .medium))
                        .foregroundColor(.white.opacity(0.64))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(9)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(violet.opacity(0.22), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func statueImage(_ statue: REINSacredStatue, height: CGFloat) -> some View {
        if let url = URL(string: statue.artworkURL) {
            AsyncImage(url: url, transaction: Transaction(animation: .easeInOut(duration: 0.2))) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: height)
                        .clipped()
                case .empty:
                    ZStack {
                        panel
                        ProgressView().tint(violet)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
                case .failure:
                    fallbackArtwork(height: height)
                @unknown default:
                    fallbackArtwork(height: height)
                }
            }
        } else {
            fallbackArtwork(height: height)
        }
    }

    private func fallbackArtwork(height: CGFloat) -> some View {
        ZStack {
            LinearGradient(colors: [violet.opacity(0.2), panel], startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: "photo")
                .font(.system(size: 25, weight: .medium))
                .foregroundColor(.white.opacity(0.58))
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
    }

    private func statueDetail(_ statue: REINSacredStatue) -> some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 12) {
                statueImage(statue, height: 310)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                Text(statue.hero.uppercased())
                    .font(.system(size: 21, weight: .black, design: .rounded))
                    .foregroundColor(.white)
                Text(statue.title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(violet)
                Text(statue.note)
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.7))
                Text("Image preview only • no game file is bundled.")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundColor(.white.opacity(0.48))
                Spacer(minLength: 0)
            }
            .padding(16)
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("Statue Preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { selectedStatue = nil }
                        .foregroundColor(violet)
                }
            }
        }
    }
}
