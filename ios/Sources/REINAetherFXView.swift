import SwiftUI

/// Dedicated AetherFX workspace inside REIN. This view intentionally exposes
/// the current integration gates; it does not pretend the unported binary
/// GameTable/O1Il stages are ready to convert game assets.
struct REINAetherFXView: View {
    private let accent = Color(red: 0.68, green: 0.36, blue: 1.00)
    private let panel = Color(red: 0.075, green: 0.045, blue: 0.125)

    private let completed = [
        ("Skin metadata", "AetherFX JSON fields, hero identity, tags and flags"),
        ("ID separation", "AetherFX source/target IDs remain separate from REIN Skin ID Slot"),
        ("SSkinScale", "XML entry update path with duplicate-ID protection"),
        ("Pipeline planning", "Per-skin asset operation plan and fail-closed checks")
    ]

    private let blocked = [
        ("BattleConfig / Trigger", "O1Il binary rewrite and verified call-site argument mapping"),
        ("HeroCostume / HeroModelSplit", "GameTable payload rewrite and table writer"),
        ("Extra assets", "Second form, Radiant Kit, dynamic portrait and codename asset switching"),
        ("Runtime verification", "Matching game-data fixtures, conversion tests and in-game validation")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 9) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 18, weight: .black))
                        .foregroundColor(accent)
                    Text("AETHERFX SKIN SYSTEM")
                        .font(.system(size: 15, weight: .black))
                        .tracking(1.1)
                        .foregroundColor(.white)
                }
                Text("Dedicated integration workspace")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.gray)
                Text("Metadata and planning are integrated. Binary conversion remains locked until every required transformation is implemented and verified.")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.78))
                    .fixedSize(horizontal: false, vertical: true)
            }

            statusCard

            stageCard(
                title: "INTEGRATED",
                icon: "checkmark.circle.fill",
                tint: .green,
                rows: completed
            )

            stageCard(
                title: "REQUIRES IMPLEMENTATION",
                icon: "lock.fill",
                tint: .orange,
                rows: blocked
            )

            VStack(alignment: .leading, spacing: 8) {
                Text("ID RULES")
                    .font(.system(size: 10, weight: .black))
                    .tracking(1)
                    .foregroundColor(accent)
                ruleRow("REIN Skin ID Slot", "Used only for REIN SSkinScale selection.")
                ruleRow("AetherFX defSid / replaceSid", "Used for AetherFX source and replacement mapping.")
                ruleRow("Script offsets", "Keep the selected +1000 / +2000 mapping explicit; never infer it from AetherFX IDs.")
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.black.opacity(0.25))
            .clipShape(RoundedRectangle(cornerRadius: 13))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }

    private var statusCard: some View {
        HStack(spacing: 11) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 20))
                .foregroundColor(.orange)
            VStack(alignment: .leading, spacing: 4) {
                Text("BINARY ENGINE NOT READY")
                    .font(.system(size: 11, weight: .black))
                    .foregroundColor(.white)
                Text("Conversion is intentionally disabled here. No successful AetherFX conversion is reported until the binary stages and fixtures pass.")
                    .font(.system(size: 9))
                    .foregroundColor(.gray)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(13)
        .background(Color.orange.opacity(0.08))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.orange.opacity(0.25), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func stageCard(title: String, icon: String, tint: Color, rows: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            Label(title, systemImage: icon)
                .font(.system(size: 10, weight: .black))
                .tracking(0.8)
                .foregroundColor(tint)
            ForEach(rows, id: \.0) { row in
                VStack(alignment: .leading, spacing: 3) {
                    Text(row.0)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                    Text(row.1)
                        .font(.system(size: 9))
                        .foregroundColor(.gray)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.black.opacity(0.24))
        .clipShape(RoundedRectangle(cornerRadius: 13))
    }

    private func ruleRow(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 10, weight: .bold)).foregroundColor(.white)
            Text(detail).font(.system(size: 9)).foregroundColor(.gray)
        }
    }
}
