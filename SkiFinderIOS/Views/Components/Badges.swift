import SwiftUI

struct PriceBadge: View {
    let priceRange: String
    @EnvironmentObject private var language: LanguageManager
    var body: some View {
        // Solid, opaque chip so the label stays readable over bright cover
        // photos (the badge is overlaid on the resort image top-left). White
        // text on a saturated fill keeps high contrast on photos AND on the
        // light card backgrounds where the badge also appears (detail quick-bar).
        Text(language.term(priceRange.capitalized))
            .font(.caption.bold())
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(fillColor, in: RoundedRectangle(cornerRadius: 8))
            .shadow(color: .black.opacity(0.25), radius: 2, x: 0, y: 1)
    }
    private var fillColor: Color {
        switch priceRange {
        case "budget": return Color(red: 0.13, green: 0.60, blue: 0.29)   // green
        case "moderate": return Color(red: 0.13, green: 0.45, blue: 0.82) // blue
        case "premium": return Color(red: 0.48, green: 0.28, blue: 0.76)  // purple
        case "luxury": return Color(red: 0.85, green: 0.47, blue: 0.10)   // orange
        default: return Color(red: 0.42, green: 0.45, blue: 0.50)         // slate gray
        }
    }
}

struct StarRating: View {
    let rating: Double
    var size: CGFloat = 14
    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "star.fill").font(.system(size: size)).foregroundStyle(.yellow)
            Text(String(format: "%.1f", rating)).font(.system(size: size, weight: .semibold))
        }
    }
}

struct Tag: View {
    let text: String
    var color: Color = .blue
    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.12), in: Capsule())
    }
}
