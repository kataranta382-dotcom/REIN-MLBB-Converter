import SwiftUI

/// UI-only hero browser inspired by Yuyu's searchable, role-filtered hero list.
/// Selecting a hero opens the matching entries in REIN's Skin Catalog.
struct REINHeroBrowserView: View {
    let onSelectHero: (String) -> Void

    @State private var searchText = ""
    @State private var selectedRole = "All"

    private let accent = Color(red: 0.68, green: 0.36, blue: 1.00)
    private let panel = Color(red: 0.075, green: 0.045, blue: 0.125)

    private let featuredHeroes: [BrowserHero] = [
        .init(name: "Aamon", role: "Assassin", symbol: "eye"),
        .init(name: "Alucard", role: "Fighter", symbol: "flame"),
        .init(name: "Angela", role: "Support", symbol: "heart"),
        .init(name: "Argus", role: "Fighter", symbol: "bolt"),
        .init(name: "Balmond", role: "Fighter", symbol: "shield"),
        .init(name: "Beatrix", role: "Marksman", symbol: "scope"),
        .init(name: "Chou", role: "Fighter", symbol: "figure.martial.arts"),
        .init(name: "Claude", role: "Marksman", symbol: "target"),
        .init(name: "Fanny", role: "Assassin", symbol: "wind"),
        .init(name: "Gusion", role: "Assassin", symbol: "flash"),
        .init(name: "Hayabusa", role: "Assassin", symbol: "moon"),
        .init(name: "Kagura", role: "Mage", symbol: "sparkles"),
        .init(name: "Lancelot", role: "Assassin", symbol: "swords"),
        .init(name: "Layla", role: "Marksman", symbol: "scope"),
        .init(name: "Ling", role: "Assassin", symbol: "bird"),
        .init(name: "Lukas", role: "Fighter", symbol: "pawprint"),
        .init(name: "Miya", role: "Marksman", symbol: "arrow.up.right"),
        .init(name: "Nana", role: "Mage", symbol: "wand.and.stars"),
        .init(name: "Nolan", role: "Assassin", symbol: "circle.dashed"),
        .init(name: "Pharsa", role: "Mage", symbol: "bird"),
        .init(name: "Ruby", role: "Fighter", symbol: "scissors"),
        .init(name: "Tigreal", role: "Tank", symbol: "shield.lefthalf.filled"),
        .init(name: "Valentina", role: "Mage", symbol: "sparkle"),
        .init(name: "Xavier", role: "Mage", symbol: "sun.max")
    ]

    private var heroes: [BrowserHero] {
        let featured = Dictionary(uniqueKeysWithValues: featuredHeroes.map { ($0.name.lowercased(), $0) })
        let catalogNames = Set(REINSkinCatalogData.entries.map { $0.hero })
        let combined = Set(featuredHeroes.map { $0.name }).union(catalogNames)
        return combined.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }.map { name in
            if let known = featured[name.lowercased()] { return known }
            return BrowserHero(name: name, role: "Other", symbol: "person.crop.square")
        }
    }

    private let roles = ["All", "Tank", "Fighter", "Assassin", "Mage", "Marksman", "Support", "Other"]

    private var filteredHeroes: [BrowserHero] {
        heroes.filter { hero in
            (selectedRole == "All" || hero.role == selectedRole)
                && (searchText.isEmpty || hero.name.localizedCaseInsensitiveContains(searchText))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("HERO BROWSER", systemImage: "person.3.fill")
                    .font(.system(size: 13, weight: .black))
                    .foregroundColor(accent)
                Spacer()
                Text("\(filteredHeroes.count) HEROES")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundColor(.white.opacity(0.7))
            }

            Text("Browse heroes with packages available in the connected skin catalogs.")
                .font(.system(size: 11))
                .foregroundColor(.gray)

            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass").foregroundColor(.gray)
                TextField("Search heroes", text: $searchText)
                    .font(.system(size: 13))
                    .foregroundColor(.white)
                    .autocorrectionDisabled()
            }
            .padding(12)
            .background(panel)
            .cornerRadius(11)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(roles, id: \.self) { role in
                        Button { selectedRole = role } label: {
                            Text(role.uppercased())
                                .font(.system(size: 9, weight: .black))
                                .foregroundColor(selectedRole == role ? .white : .gray)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(selectedRole == role ? accent : panel)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(filteredHeroes) { hero in
                    Button { onSelectHero(hero.name) } label: {
                        VStack(alignment: .leading, spacing: 9) {
                            ZStack(alignment: .bottomLeading) {
                                AsyncImage(url: URL(string: hero.portraitURL)) { phase in
                                    switch phase {
                                    case .success(let image):
                                        image
                                            .resizable()
                                            .aspectRatio(contentMode: .fill)
                                    case .empty, .failure:
                                        LinearGradient(
                                            colors: [accent.opacity(0.42), Color(red: 0.10, green: 0.055, blue: 0.17), Color.black.opacity(0.92)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                        .overlay {
                                            Image(systemName: hero.symbol)
                                                .font(.system(size: 30, weight: .medium))
                                                .foregroundColor(.white.opacity(0.82))
                                        }
                                    @unknown default:
                                        Color.black
                                    }
                                }
                                LinearGradient(
                                    colors: [.clear, .black.opacity(0.18), .black.opacity(0.78)],
                                    startPoint: .center,
                                    endPoint: .bottom
                                )
                                Text(hero.role.uppercased())
                                    .font(.system(size: 8, weight: .black, design: .rounded))
                                    .tracking(1.1)
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(accent.opacity(0.88))
                                    .clipShape(Capsule())
                                    .padding(8)
                            }
                            .frame(height: 142)
                            .frame(maxWidth: .infinity)
                            .clipped()
                            .clipShape(RoundedRectangle(cornerRadius: 10))

                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(hero.name.uppercased())
                                        .font(.system(size: 11, weight: .black))
                                        .foregroundColor(.white)
                                    Text(hero.role.uppercased())
                                        .font(.system(size: 8, weight: .bold))
                                        .foregroundColor(accent)
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 10, weight: .black))
                                    .foregroundColor(.gray)
                            }
                        }
                        .padding(9)
                        .background(panel)
                        .clipShape(RoundedRectangle(cornerRadius: 13))
                        .overlay(RoundedRectangle(cornerRadius: 13).stroke(Color.white.opacity(0.07), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }

            if filteredHeroes.isEmpty {
                Text("No heroes match your search.")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
                    .frame(maxWidth: .infinity)
                    .padding(24)
            }

            Text("Hero portraits load from a public hero-image index. Some newly indexed heroes use a fallback portrait.")
                .font(.system(size: 10))
                .foregroundColor(.gray)
        }
    }
}

private struct BrowserHero: Identifiable {
    let name: String
    let role: String
    let symbol: String
    var id: String { name }

    // Public MLBB hero-avatar dataset; images are loaded lazily by SwiftUI.
    var portraitURL: String {
        let slug = name.lowercased()
            .replacingOccurrences(of: " ", with: "-")
            .replacingOccurrences(of: "'", with: "")
        return "https://raw.githubusercontent.com/Ceplin03/database-mlbb.Mobile-Legends-Bang-Bang/master/images-hero/\\(slug).png"
    }
}
