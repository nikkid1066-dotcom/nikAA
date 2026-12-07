import SwiftUI

struct MoodAmbientBackdrop: View {
    @ObservedObject var theme = MoodThemeManager.shared

    var body: some View {
        ZStack {
            theme.backgroundColor
                .ignoresSafeArea()

            // Liquid Glass ambient refraction blobs
            GeometryReader { geo in
                ZStack {
                    Circle()
                        .fill(theme.accentColor.opacity(theme.glowIntensity * 0.55))
                        .frame(width: geo.size.width * 0.85, height: geo.size.width * 0.85)
                        .blur(radius: 90)
                        .offset(x: -geo.size.width * 0.25, y: -geo.size.height * 0.18)

                    Circle()
                        .fill(theme.accentColor.opacity(theme.glowIntensity * 0.35))
                        .frame(width: geo.size.width * 0.75, height: geo.size.width * 0.75)
                        .blur(radius: 100)
                        .offset(x: geo.size.width * 0.3, y: geo.size.height * 0.42)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }
}

struct LiquidGlassSurface: ViewModifier {
    @ObservedObject var theme = MoodThemeManager.shared
    var cornerRadius: CGFloat = 22

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(theme.glassFill)
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        theme.glassStroke,
                                        theme.glassStroke.opacity(0.35)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1
                            )
                    }
                    .shadow(color: Color.black.opacity(0.22), radius: 16, x: 0, y: 8)
            }
    }
}

extension View {
    func liquidGlass(cornerRadius: CGFloat = 22) -> some View {
        modifier(LiquidGlassSurface(cornerRadius: cornerRadius))
    }
}

struct ArtworkView: View {
    let url: URL?
    var cornerRadius: CGFloat = 14
    @ObservedObject private var theme = MoodThemeManager.shared

    var body: some View {
        AsyncImage(url: url) { phase in
            switch phase {
            case .success(let image):
                image
                    .resizable()
                    .scaledToFill()
            default:
                ZStack {
                    LinearGradient(
                        colors: [theme.accentColor.opacity(0.6), theme.backgroundColor.opacity(0.9)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Image(systemName: "music.note")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.85))
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}
