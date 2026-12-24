import SwiftUI
import Foundation

private struct NIXExtraPack: Decodable, Identifiable {
    let category: String
    let name: String
    let url: String
    let image: String
    var id: String { url }
}

struct REINNIXExtraPacksView: View {
    @State private var category = "Skin Upgrade"
    @State private var query = ""
    @State private var message = ""
    @State private var busy: Set<String> = []
    private let categories = ["Skin Upgrade", "Loading Intro", "Interface", "Effect File"]
    private let red = Color(red: 0.66, green: 0.33, blue: 0.97)
    private let panel = Color(red: 0.075, green: 0.060, blue: 0.095)
    private static let packs: [NIXExtraPack] = {
        let json = #"""
[{"category":"Skin Upgrade","name":"ALPHA BASIC-STARLIGHT","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/ALPHA%20BASIC-STARLIGHT.zip","image":""},{"category":"Skin Upgrade","name":"BAXIA BASIC-S30","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/BAXIA%20BASIC-S30.zip","image":""},{"category":"Skin Upgrade","name":"BEA BAISC-SPECIAL","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/BEA%20BAISC-SPECIAL.zip","image":""},{"category":"Skin Upgrade","name":"CHOU ELITE-CHAMPION","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/CHOU%20ELITE-CHAMPION.zip","image":""},{"category":"Skin Upgrade","name":"CHOU HIPHOP-CHAMPION","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/CHOU%20HIPHOP-CHAMPION.zip","image":""},{"category":"Skin Upgrade","name":"CHOU SPECIAL-CHAMPION","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/CHOU%20SPECIAL-CHAMPION.zip","image":""},{"category":"Skin Upgrade","name":"CHOU STARLIGHT-CHAMPION","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/CHOU%20STARLIGHT-CHAMPION.zip","image":""},{"category":"Skin Upgrade","name":"EDITH BACKUP","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/EDITH%20BACKUP.zip","image":""},{"category":"Skin Upgrade","name":"EDITH BASIC-CLOUDS","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/EDITH%20BASIC-CLOUDS.zip","image":""},{"category":"Skin Upgrade","name":"EDITH BASIC-STAR","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/EDITH%20BASIC-STAR.zip","image":""},{"category":"Skin Upgrade","name":"FREDRINN BACKUP","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/FREDRINN%20BACKUP.zip","image":""},{"category":"Skin Upgrade","name":"FREDRINN BASIC-NEOBEST","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/FREDRINN%20BASIC-NEOBEST.zip","image":""},{"category":"Skin Upgrade","name":"KADITA BACKUP","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/KADITA%20BACKUP.zip","image":""},{"category":"Skin Upgrade","name":"KADITA BASIC-MPL","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/KADITA%20BASIC-MPL.zip","image":""},{"category":"Skin Upgrade","name":"KADITA BASIC-SPECIAL","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/KADITA%20BASIC-SPECIAL.zip","image":""},{"category":"Skin Upgrade","name":"KAGURA BASIC-CLOUDS","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/KAGURA%20BASIC-CLOUDS.zip","image":""},{"category":"Skin Upgrade","name":"KAGURA SPECIAL-CLOUDS","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/KAGURA%20SPECIAL-CLOUDS.zip","image":""},{"category":"Skin Upgrade","name":"KAGURA STAR-CLOUDS","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/KAGURA%20STAR-CLOUDS.zip","image":""},{"category":"Skin Upgrade","name":"KAGURA SUMMER-CLOUDS","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/KAGURA%20SUMMER-CLOUDS.zip","image":""},{"category":"Skin Upgrade","name":"KARIE BASIC-EPIC","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/KARIE%20BASIC-EPIC.zip","image":""},{"category":"Skin Upgrade","name":"LYLIA BACKUP","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/LYLIA%20BACKUP.zip","image":""},{"category":"Skin Upgrade","name":"LYLIA BASIC-NEOBEST","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/LYLIA%20BASIC-NEOBEST.zip","image":""},{"category":"Skin Upgrade","name":"ODETTE BASIC-ZODIAC","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/ODETTE%20BASIC-ZODIAC.zip","image":""},{"category":"Skin Upgrade","name":"RUBY BASIC-COLLECTOR","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/RUBY%20BASIC-COLLECTOR.zip","image":""},{"category":"Skin Upgrade","name":"XAVIER BACKUP","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/XAVIER%20BACKUP.zip","image":""},{"category":"Skin Upgrade","name":"XAVIER BASIC-CLOUDS","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/XAVIER%20BASIC-CLOUDS.zip","image":""},{"category":"Skin Upgrade","name":"XAVIER BASIC-JJK","url":"https://raw.githubusercontent.com/lanz132/UPGRADESKIN/main/XAVIER%20BASIC-JJK.zip","image":""},{"category":"Loading Intro","name":"0","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/0.zip","image":""},{"category":"Loading Intro","name":"A1","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A1.zip","image":""},{"category":"Loading Intro","name":"A10","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A10.zip","image":""},{"category":"Loading Intro","name":"A11","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A11.zip","image":""},{"category":"Loading Intro","name":"A12","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A12.zip","image":""},{"category":"Loading Intro","name":"A13","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A13.zip","image":""},{"category":"Loading Intro","name":"A14","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A14.zip","image":""},{"category":"Loading Intro","name":"A15","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A15.zip","image":""},{"category":"Loading Intro","name":"A16","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A16.zip","image":""},{"category":"Loading Intro","name":"A17","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A17.zip","image":""},{"category":"Loading Intro","name":"A18","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A18.zip","image":""},{"category":"Loading Intro","name":"A19","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A19.zip","image":""},{"category":"Loading Intro","name":"A2","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A2.zip","image":""},{"category":"Loading Intro","name":"A20","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A20.zip","image":""},{"category":"Loading Intro","name":"A21","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A21.zip","image":""},{"category":"Loading Intro","name":"A22","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A22.zip","image":""},{"category":"Loading Intro","name":"A23","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A23.zip","image":""},{"category":"Loading Intro","name":"A24","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A24.zip","image":""},{"category":"Loading Intro","name":"A25","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A25.zip","image":""},{"category":"Loading Intro","name":"A26","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A26.zip","image":""},{"category":"Loading Intro","name":"A27","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A27.zip","image":""},{"category":"Loading Intro","name":"A28","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A28.zip","image":""},{"category":"Loading Intro","name":"A29","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A29.zip","image":""},{"category":"Loading Intro","name":"A3","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A3.zip","image":""},{"category":"Loading Intro","name":"A30","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A30.zip","image":""},{"category":"Loading Intro","name":"A31","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A31.zip","image":""},{"category":"Loading Intro","name":"A32","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A32.zip","image":""},{"category":"Loading Intro","name":"A33","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A33.zip","image":""},{"category":"Loading Intro","name":"A34","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A34.zip","image":""},{"category":"Loading Intro","name":"A4","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A4.zip","image":""},{"category":"Loading Intro","name":"A5","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A5.zip","image":""},{"category":"Loading Intro","name":"A6","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A6.zip","image":""},{"category":"Loading Intro","name":"A8","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A8.zip","image":""},{"category":"Loading Intro","name":"A9","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/A9.zip","image":""},{"category":"Loading Intro","name":"E1","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/E1.zip","image":""},{"category":"Loading Intro","name":"E2","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/E2.zip","image":""},{"category":"Loading Intro","name":"E3","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/E3.zip","image":""},{"category":"Loading Intro","name":"E4","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/E4.zip","image":""},{"category":"Loading Intro","name":"E5","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/E5.zip","image":""},{"category":"Loading Intro","name":"E6","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/E6.zip","image":""},{"category":"Loading Intro","name":"E7","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/E7.zip","image":""},{"category":"Loading Intro","name":"E8","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/E8.zip","image":""},{"category":"Loading Intro","name":"E9","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/E9.zip","image":""},{"category":"Loading Intro","name":"T1","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/T1.zip","image":""},{"category":"Loading Intro","name":"T2","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/T2.zip","image":""},{"category":"Loading Intro","name":"T3","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/T3.zip","image":""},{"category":"Loading Intro","name":"T4","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/T4.zip","image":""},{"category":"Loading Intro","name":"T5","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/T5.zip","image":""},{"category":"Loading Intro","name":"T6","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/T6.zip","image":""},{"category":"Loading Intro","name":"T7","url":"https://raw.githubusercontent.com/lanz132/LOADINGINTRO/main/T7.zip","image":""},{"category":"Interface","name":"0","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/0.zip","image":""},{"category":"Interface","name":"1","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/1.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/1.jpg"},{"category":"Interface","name":"10","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/10.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/10.jpg"},{"category":"Interface","name":"11","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/11.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/11.jpg"},{"category":"Interface","name":"12","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/12.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/12.jpg"},{"category":"Interface","name":"13","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/13.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/13.jpg"},{"category":"Interface","name":"14","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/14.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/14.jpg"},{"category":"Interface","name":"15","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/15.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/15.jpg"},{"category":"Interface","name":"16","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/16.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/16.jpg"},{"category":"Interface","name":"17","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/17.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/17.jpg"},{"category":"Interface","name":"18","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/18.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/18.jpg"},{"category":"Interface","name":"19","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/19.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/19.jpg"},{"category":"Interface","name":"2","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/2.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/2.jpg"},{"category":"Interface","name":"20","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/20.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/20.jpg"},{"category":"Interface","name":"21","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/21.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/21.jpg"},{"category":"Interface","name":"22","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/22.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/22.jpg"},{"category":"Interface","name":"23","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/23.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/23.jpg"},{"category":"Interface","name":"24","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/24.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/24.jpg"},{"category":"Interface","name":"25","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/25.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/25.jpg"},{"category":"Interface","name":"26","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/26.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/26.jpg"},{"category":"Interface","name":"27","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/27.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/27.jpg"},{"category":"Interface","name":"28","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/28.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/28.jpg"},{"category":"Interface","name":"29","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/29.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/29.jpg"},{"category":"Interface","name":"3","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/3.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/3.jpg"},{"category":"Interface","name":"30","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/30.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/30.jpg"},{"category":"Interface","name":"31","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/31.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/31.jpg"},{"category":"Interface","name":"32","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/32.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/32.jpg"},{"category":"Interface","name":"33","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/33.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/33.jpg"},{"category":"Interface","name":"34","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/34.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/34.jpg"},{"category":"Interface","name":"35","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/35.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/35.jpg"},{"category":"Interface","name":"36","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/36.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/36.jpg"},{"category":"Interface","name":"37","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/37.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/37.jpg"},{"category":"Interface","name":"38","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/38.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/38.jpg"},{"category":"Interface","name":"39","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/39.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/39.jpg"},{"category":"Interface","name":"4","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/4.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/4.jpg"},{"category":"Interface","name":"40","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/40.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/40.jpg"},{"category":"Interface","name":"41","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/41.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/41.jpg"},{"category":"Interface","name":"42","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/42.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/42.jpg"},{"category":"Interface","name":"43","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/43.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/43.jpg"},{"category":"Interface","name":"44","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/44.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/44.jpg"},{"category":"Interface","name":"45","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/45.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/45.jpg"},{"category":"Interface","name":"46","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/46.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/46.jpg"},{"category":"Interface","name":"47","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/47.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/47.jpg"},{"category":"Interface","name":"48","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/48.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/48.jpg"},{"category":"Interface","name":"49","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/49.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/49.jpg"},{"category":"Interface","name":"5","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/5.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/5.jpg"},{"category":"Interface","name":"50","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/50.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/50.jpg"},{"category":"Interface","name":"51","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/51.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/51.jpg"},{"category":"Interface","name":"52","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/52.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/52.jpg"},{"category":"Interface","name":"6","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/6.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/6.jpg"},{"category":"Interface","name":"7","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/7.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/7.jpg"},{"category":"Interface","name":"8","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/8.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/8.jpg"},{"category":"Interface","name":"9","url":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/9.zip","image":"https://raw.githubusercontent.com/lanz132/INTERFACE/main/9.jpg"},{"category":"Effect File","name":"ABYSS ELI","url":"https://raw.githubusercontent.com/lanz132/EFFECT-FILE/main/ABYSS%20ELI.zip","image":""},{"category":"Effect File","name":"ABYSS RECALL","url":"https://raw.githubusercontent.com/lanz132/EFFECT-FILE/main/ABYSS%20RECALL.zip","image":""},{"category":"Effect File","name":"ABYSS RESPAWN","url":"https://raw.githubusercontent.com/lanz132/EFFECT-FILE/main/ABYSS%20RESPAWN.zip","image":""},{"category":"Effect File","name":"BREN ELI","url":"https://raw.githubusercontent.com/lanz132/EFFECT-FILE/main/BREN%20ELI.zip","image":""},{"category":"Effect File","name":"EMOTE ABYS","url":"https://raw.githubusercontent.com/lanz132/EFFECT-FILE/main/EMOTE%20ABYS.zip","image":""},{"category":"Effect File","name":"ESMERALDA ELI","url":"https://raw.githubusercontent.com/lanz132/EFFECT-FILE/main/ESMERALDA%20ELI.zip","image":""},{"category":"Effect File","name":"RESPAWN STUN","url":"https://raw.githubusercontent.com/lanz132/EFFECT-FILE/main/RESPAWN%20STUN.zip","image":""},{"category":"Effect File","name":"TRANSFORMER ELI","url":"https://raw.githubusercontent.com/lanz132/EFFECT-FILE/main/TRANSFORMER%20ELI.zip","image":""},{"category":"Effect File","name":"TRANSFORMER RESPAWN","url":"https://raw.githubusercontent.com/lanz132/EFFECT-FILE/main/TRANSFORMER%20RESPAWN.zip","image":""}]
"""#
        return (try? JSONDecoder().decode([NIXExtraPack].self, from: Data(json.utf8))) ?? []
    }()
    private var filtered: [NIXExtraPack] {
        Self.packs.filter { $0.category == category && (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query)) }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(categories, id: \.self) { item in
                        Button {
                            category = item
                            query = ""
                        } label: {
                            Text(item.uppercased())
                                .font(.system(size: 10, weight: .black))
                                .foregroundColor(.white)
                                .padding(10)
                                .background(category == item ? red : panel)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            TextField("Search packs", text: $query)
                .foregroundColor(.white)
                .padding(10)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 9))
            Text("\(category.uppercased()) • \(filtered.count) PACKS")
                .font(.system(size: 11, weight: .black))
                .foregroundColor(red)
            if filtered.isEmpty {
                Text("No source-backed packs found in this category.")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.65))
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(panel)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(filtered) { pack in
                        HStack(alignment: .center, spacing: 10) {
                            if let imageURL = URL(string: pack.image),
                               imageURL.scheme?.lowercased() == "https" {
                                AsyncImage(url: imageURL) { phase in
                                    if let image = phase.image {
                                        image.resizable()
                                            .scaledToFill()
                                            .frame(width: 76, height: 76)
                                            .clipped()
                                            .clipShape(RoundedRectangle(cornerRadius: 9))
                                    }
                                }
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text(pack.name)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.white)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(pack.category)
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(red)
                                Text("ZIP • Saved to Documents/REINDownloads/NIXVault/\(pack.category)")
                                    .font(.system(size: 8))
                                    .foregroundColor(.white.opacity(0.58))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 3)
                            Button(busy.contains(pack.id) ? "DOWNLOADING" : "DOWNLOAD") {
                                download(pack)
                            }
                            .font(.system(size: 8, weight: .black))
                            .foregroundColor(.white)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 8)
                            .background(red)
                            .clipShape(Capsule())
                            .disabled(busy.contains(pack.id))
                        }
                        .padding(10)
                        .background(panel)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
            if !message.isEmpty {
                Text(message)
                    .font(.system(size: 11))
                    .foregroundColor(.white)
            }
        }
    }

    private func download(_ pack: NIXExtraPack) {
        guard let url = URL(string: pack.url), url.scheme == "https",
              url.host == "raw.githubusercontent.com" else { return }
        busy.insert(pack.id)
        message = "Downloading \(pack.name)…"
        URLSession.shared.downloadTask(with: url) { temp, response, error in
            do {
                guard error == nil, let temp, let http = response as? HTTPURLResponse,
                      (200...299).contains(http.statusCode),
                      http.url?.scheme == "https",
                      ["raw.githubusercontent.com", "github.com", "objects.githubusercontent.com"].contains(http.url?.host ?? "") else {
                    throw NSError(domain: "NIX", code: 1, userInfo: [NSLocalizedDescriptionKey: "Download failed"])
                }
                let handle = try FileHandle(forReadingFrom: temp)
                let signature = handle.readData(ofLength: 2)
                try handle.close()
                guard signature == Data([0x50, 0x4b]) else {
                    throw NSError(domain: "NIX", code: 2, userInfo: [NSLocalizedDescriptionKey: "Not a ZIP archive"])
                }
                let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("REINDownloads/NIXVault/\(pack.category)", isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                var dest = folder.appendingPathComponent(url.lastPathComponent)
                if FileManager.default.fileExists(atPath: dest.path) {
                    dest = folder.appendingPathComponent("\(UUID().uuidString.prefix(8))_\(url.lastPathComponent)")
                }
                try FileManager.default.moveItem(at: temp, to: dest)
                let saved = dest.lastPathComponent
                DispatchQueue.main.async {
                    busy.remove(pack.id)
                    message = "Saved: \(pack.category)/\(saved)"
                }
            } catch {
                DispatchQueue.main.async {
                    busy.remove(pack.id)
                    message = error.localizedDescription
                }
            }
        }.resume()
    }
}
