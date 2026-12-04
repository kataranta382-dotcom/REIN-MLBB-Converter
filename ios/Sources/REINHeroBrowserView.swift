import SwiftUI

/// Yuyu-style hero browser backed by the live hero records:
/// portrait, role, lane and complete skin count come from one data source.
struct REINHeroBrowserView: View {
    let onSelectHero: (String) -> Void

    @State private var heroes: [REINLiveSkinCatalog.Hero] = []
    @State private var searchText = ""
    @State private var selectedRole = "All"
    @State private var isLoading = false
    @State private var loadError: String?
    @State private var selectedHero: REINLiveSkinCatalog.Hero?

    private let accent = Color(red: 0.68, green: 0.36, blue: 1.00)
    private let panel = Color(red: 0.075, green: 0.045, blue: 0.125)
    private let roles = ["All", "Tank", "Fighter", "Assassin", "Mage", "Marksman", "Support", "Other"]

    private var filteredHeroes: [REINLiveSkinCatalog.Hero] {
        heroes.filter { hero in
            let roleTokens = hero.role.split(whereSeparator: { $0.isWhitespace || $0 == "/" })
            let roleMatch = selectedRole == "All" || roleTokens.contains { String($0).localizedCaseInsensitiveCompare(selectedRole) == .orderedSame }
            let queryMatch = searchText.isEmpty
                || hero.name.localizedCaseInsensitiveContains(searchText)
            return roleMatch && queryMatch
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("HEROES", systemImage: "person.3.fill")
                    .font(.system(size: 14, weight: .black))
                    .foregroundColor(accent)
                Spacer()
                Text("\(filteredHeroes.count) / \(heroes.count)")
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundColor(.white.opacity(0.72))
            }

            Text("Browse the live hero list and open each hero's skin gallery.")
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
            .clipShape(RoundedRectangle(cornerRadius: 11))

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

            if isLoading && heroes.isEmpty {
                HStack(spacing: 10) {
                    ProgressView().tint(accent)
                    Text("Loading live heroes…")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity)
                .padding(28)
            } else if let loadError, heroes.isEmpty {
                VStack(spacing: 9) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.system(size: 28))
                        .foregroundColor(accent)
                    Text("Could not load the live hero list")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                    Text(loadError)
                        .font(.system(size: 10))
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                    Button("RETRY") { loadHeroes() }
                        .font(.system(size: 10, weight: .black))
                        .foregroundColor(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(accent)
                        .clipShape(Capsule())
                }
                .frame(maxWidth: .infinity)
                .padding(20)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 13))
            } else if filteredHeroes.isEmpty {
                Text("No heroes match your search.")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
                    .frame(maxWidth: .infinity)
                    .padding(24)
            } else {
                LazyVStack(spacing: 9) {
                    ForEach(filteredHeroes) { hero in
                        Button { selectedHero = hero } label: {
                            HStack(spacing: 12) {
                                heroPortrait(hero)
                                    .frame(width: 62, height: 62)
                                    .clipShape(RoundedRectangle(cornerRadius: 12))

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(hero.name)
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                    Text([hero.role, hero.lane].filter { !$0.isEmpty }.joined(separator: " • ").uppercased())
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundColor(accent)
                                        .lineLimit(1)
                                    Text("\(hero.skins.count) SKINS")
                                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                        .foregroundColor(.gray)
                                }

                                Spacer(minLength: 0)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .black))
                                    .foregroundColor(.gray)
                            }
                            .padding(10)
                            .background(panel)
                            .clipShape(RoundedRectangle(cornerRadius: 13))
                            .overlay(
                                RoundedRectangle(cornerRadius: 13)
                                    .stroke(Color.white.opacity(0.07), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !heroes.isEmpty {
                HStack {
                    Text("LIVE HERO DATA")
                        .font(.system(size: 9, weight: .black, design: .monospaced))
                        .foregroundColor(.gray)
                    Spacer()
                    Button {
                        loadHeroes()
                    } label: {
                        Label("REFRESH", systemImage: "arrow.clockwise")
                            .font(.system(size: 9, weight: .black))
                            .foregroundColor(accent)
                    }
                    .buttonStyle(.plain)
                    .disabled(isLoading)
                }
            }
        }
        .onAppear {
            if heroes.isEmpty { loadHeroes() }
        }
        .sheet(item: $selectedHero) { hero in
            REINHeroDetailSheet(hero: hero) {
                selectedHero = nil
                onSelectHero(hero.name)
            }
        }
    }

    @ViewBuilder
    private func heroPortrait(_ hero: REINLiveSkinCatalog.Hero) -> some View {
        ZStack {
            LinearGradient(
                colors: [accent.opacity(0.35), Color.black.opacity(0.9)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            if let url = hero.portraitURL {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().aspectRatio(contentMode: .fill)
                    } else {
                        Image(systemName: "person.crop.square")
                            .font(.system(size: 25))
                            .foregroundColor(.white.opacity(0.7))
                    }
                }
            } else {
                Image(systemName: "person.crop.square")
                    .font(.system(size: 25))
                    .foregroundColor(.white.opacity(0.7))
            }
        }
        .clipped()
    }

    private func loadHeroes() {
        guard !isLoading else { return }
        isLoading = true
        loadError = nil
        Task {
            do {
                let loaded = try await REINLiveSkinCatalog.fetchHeroes()
                await MainActor.run {
                    heroes = loaded
                    isLoading = false
                }
            } catch {
                await MainActor.run {
                    loadError = error.localizedDescription
                    isLoading = false
                }
            }
        }
    }
}
