import SwiftUI

struct HeroSection: View {
    @EnvironmentObject var language: LanguageManager
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // Match the web's /homebackground.jpg via the backend static mount.
            AsyncRemoteImage(url: "/homebackground.jpg")
                .frame(maxWidth: .infinity)
                .frame(height: 380)
                .clipped()
            LinearGradient(
                colors: [.white.opacity(0.55), .white.opacity(0.15), .clear],
                startPoint: .leading, endPoint: .trailing
            )
            // Buttons stay pinned at the bottom (ZStack alignment).
            HStack(spacing: 10) {
                NavigationLink(value: AppRoute.explore) {
                    Label(language.t("hero.exploreBtn"), systemImage: "magnifyingglass")
                        .font(.subheadline.bold())
                        .lineLimit(1)
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .background(.black, in: Capsule())
                        .foregroundStyle(.white)
                }
                NavigationLink(value: AppRoute.aiPicks) {
                    Label(language.t("hero.aiBtn"), systemImage: "sparkles")
                        .font(.subheadline.bold())
                        .lineLimit(1)
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .background(.white.opacity(0.7), in: Capsule())
                        .foregroundStyle(.black)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(20)
        }
        // Text sits at the TOP over the bright sky (bottom of the photo is dark
        // trees, where the black text was unreadable), with heavier weights.
        .overlay(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles").foregroundStyle(.orange)
                    Text(language.t("hero.badge"))
                        .font(.caption.bold())
                        .foregroundStyle(.black.opacity(0.8))
                }
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(.white.opacity(0.65), in: Capsule())

                Text(language.t("hero.titleLine1"))
                    .font(.system(size: 31, weight: .black))
                    .foregroundStyle(.black.opacity(0.9))
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                // Thin white outline so the blue gradient doesn't blend into
                // the blue sky (SwiftUI has no text stroke — layer white
                // copies at 8 offsets behind the fill).
                ZStack {
                    ForEach(0..<8, id: \.self) { i in
                        let angle = Double(i) * .pi / 4
                        Text(language.t("hero.titleLine2"))
                            .font(.system(size: 31, weight: .black))
                            .foregroundStyle(.white)
                            .offset(x: CGFloat(cos(angle)) * 1.6, y: CGFloat(sin(angle)) * 1.6)
                    }
                    Text(language.t("hero.titleLine2"))
                        .font(.system(size: 31, weight: .black))
                        .foregroundStyle(LinearGradient(colors: [.cyan, .blue], startPoint: .leading, endPoint: .trailing))
                }
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                Text(language.t("hero.subtitle"))
                    .font(.subheadline.bold())
                    .foregroundStyle(.black.opacity(0.8))
                    .lineLimit(3)
                    .padding(.trailing, 8)
            }
            .padding(20)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 380)
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }
}

