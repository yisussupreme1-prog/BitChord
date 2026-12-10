import SwiftUI
import ImageIO
import CoreImage
import CoreImage.CIFilterBuiltins

struct JoiPalette: Equatable {
    var topLeft: Color = Color(red: 0.16, green: 0.14, blue: 0.22)
    var bottomRight: Color = Color(red: 0.07, green: 0.07, blue: 0.10)
    var glow: Color = Color(red: 0.55, green: 0.35, blue: 0.75)

    static let `default` = JoiPalette()
}

actor JoiArtworkOptimizer {
    static let shared = JoiArtworkOptimizer()
    private let cache = NSCache<NSURL, UIImage>()
    private var paletteCache: [URL: JoiPalette] = [:]

    init() {
        // Límite conservador de RAM para proteger dispositivos con memoria ajustada
        cache.totalCostLimit = 32 * 1024 * 1024
        cache.countLimit = 80
    }

    func loadImage(url: URL?, maxDimension: CGFloat = 520) async -> UIImage? {
        guard let url else { return nil }
        let key = url as NSURL
        if let hit = cache.object(forKey: key) {
            return hit
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let img = downsample(data: data, maxDimension: maxDimension) else { return nil }
            let cost = Int(img.size.width * img.size.height * 4)
            cache.setObject(img, forKey: key, cost: cost)
            return img
        } catch {
            return nil
        }
    }

    func palette(for url: URL?) async -> JoiPalette {
        guard let url else { return .default }
        if let hit = paletteCache[url] { return hit }

        guard let tiny = await loadImage(url: url, maxDimension: 40),
              let ci = CIImage(image: tiny) else { return .default }

        let filter = CIFilter.areaAverage()
        filter.inputImage = ci
        // KVC: el tipo estático del filtro no expone inputExtent como propiedad en este SDK
        filter.setValue(CIVector(cgRect: ci.extent), forKey: kCIInputExtentKey)

        let ctx = CIContext(options: [.workingColorSpace: NSNull()])
        var rgba = [UInt8](repeating: 0, count: 4)
        if let out = filter.outputImage {
            ctx.render(out,
                       toBitmap: &rgba,
                       rowBytes: 4,
                       bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                       format: .RGBA8,
                       colorSpace: nil)
        }

        let r = Double(rgba[0]) / 255.0
        let g = Double(rgba[1]) / 255.0
        let b = Double(rgba[2]) / 255.0

        let result = JoiPalette(
            topLeft: Color(red: min(r * 0.85, 1), green: min(g * 0.85, 1), blue: min(b * 0.85, 1)),
            bottomRight: Color(red: r * 0.22, green: g * 0.22, blue: b * 0.22),
            glow: Color(red: min(r * 1.25 + 0.08, 1), green: min(g * 1.25 + 0.08, 1), blue: min(b * 1.25 + 0.08, 1))
        )
        paletteCache[url] = result
        return result
    }

    private nonisolated func downsample(data: Data, maxDimension: CGFloat) -> UIImage? {
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let src = CGImageSourceCreateWithData(data as CFData, options) else { return nil }
        let thumbOpts = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxDimension * 2
        ] as CFDictionary
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, thumbOpts) else { return nil }
        return UIImage(cgImage: cg)
    }
}

/// Liquid Glass de Joi: en iOS 26 usa el efecto de vidrio del sistema sobre la misma forma;
/// en iOS 17–25 cae a `.ultraThinMaterial` con el mismo shape y un borde blanco sutil, que es
/// como el resto de la app dibuja sus superficies (ver `Chrome.swift`: `.glassEffect` tras
/// `if #available(iOS 26.0, *)`, `.thinMaterial` en el else).
struct JoiGlass: ViewModifier {
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                if #available(iOS 26.0, *) {
                    shape.fill(Color.clear)
                        .glassEffect(.regular, in: shape)
                } else {
                    shape.fill(.ultraThinMaterial)
                }
            }
            .overlay {
                if #unavailable(iOS 26.0) {
                    shape.stroke(.white.opacity(0.14), lineWidth: 0.5)
                }
            }
    }
}

extension View {
    /// Fondo Liquid Glass con el radio dado. Para botones circulares, pasa la mitad del lado
    /// (p. ej. 24 para un botón de 48 pt); para cápsulas, un radio mayor que la mitad de la altura.
    func joiGlass(cornerRadius: CGFloat = 20) -> some View {
        modifier(JoiGlass(cornerRadius: cornerRadius))
    }
}

extension Color {
    /// El color de franja ARGB que YouTube Music sirve para una categoría de Explorar
    /// (`MoodGenre.stripeColor`, `leftStripeColor`). Un alfa de 0 se trata como opaco.
    static func joiStripe(_ argb: UInt32) -> Color {
        let a = Double((argb >> 24) & 0xFF) / 255.0
        let r = Double((argb >> 16) & 0xFF) / 255.0
        let g = Double((argb >> 8) & 0xFF) / 255.0
        let b = Double(argb & 0xFF) / 255.0
        return Color(red: r, green: g, blue: b, opacity: a == 0 ? 1 : a)
    }
}

struct JoiAmbientMeshLayer: View {
    let palette: JoiPalette
    let reduceMotion: Bool
    /// Deriva de los brillos: 0 en reposo, 1 en el extremo de la animación.
    @State private var drift: CGFloat = 0

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [palette.topLeft.opacity(0.65), palette.bottomRight],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            Circle()
                .fill(palette.glow.opacity(0.32))
                .frame(width: 340, height: 340)
                .blur(radius: 80)
                .offset(x: -85 + drift * 24, y: -150 + drift * 16)

            Circle()
                .fill(palette.topLeft.opacity(0.35))
                .frame(width: 280, height: 280)
                .blur(radius: 85)
                .offset(x: 105 - drift * 20, y: 165 - drift * 14)
        }
        .drawingGroup()
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.8), value: palette)
        .onAppear {
            guard !reduceMotion else { return }
            // Los brillos derivan despacio, de ida y vuelta, mientras la vista vive.
            withAnimation(.easeInOut(duration: 9).repeatForever(autoreverses: true)) {
                drift = 1
            }
        }
    }
}

struct JoiArtworkView: View {
    let url: URL?
    let cornerRadius: CGFloat
    let size: CGFloat
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.white.opacity(0.08))
                    .overlay {
                        Image(systemName: "music.note")
                            .font(.title2)
                            .foregroundStyle(.white.opacity(0.5))
                    }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .task(id: url) {
            image = await JoiArtworkOptimizer.shared.loadImage(url: url, maxDimension: max(size, 240))
        }
    }
}
