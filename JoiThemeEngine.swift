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

struct JoiAmbientMeshLayer: View {
    let palette: JoiPalette
    let reduceMotion: Bool
    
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
                .offset(x: -85, y: -150)
            
            Circle()
                .fill(palette.topLeft.opacity(0.35))
                .frame(width: 280, height: 280)
                .blur(radius: 85)
                .offset(x: 105, y: 165)
        }
        .drawingGroup()
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.8), value: palette)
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
