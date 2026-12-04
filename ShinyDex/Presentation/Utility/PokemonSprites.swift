import ImageIO
import UIKit

enum PixelArt {
    fileprivate static let centeredImages = NSCache<NSString, UIImage>()
    fileprivate static let filledImages = NSCache<NSString, UIImage>()
    fileprivate static let pixelatedImages = NSCache<NSString, UIImage>()
    fileprivate static let crispImages = NSCache<NSString, UIImage>()

    static func makeCenteredImage(named name: String) -> UIImage? {
        if let cached = centeredImages.object(forKey: name as NSString) {
            return cached
        }
        guard let centered = UIImage(named: name)?.centeringVisiblePixels() else { return nil }
        centeredImages.setObject(centered, forKey: name as NSString)
        return centered
    }

    static func makeCrispImage(named name: String, side: CGFloat) -> UIImage? {
        let key = "\(name)|\(side)" as NSString
        if let cached = crispImages.object(forKey: key) {
            return cached
        }
        guard let scaled = UIImage(named: name)?.scalingCrisply(toFit: side) else { return nil }
        crispImages.setObject(scaled, forKey: key)
        return scaled
    }

    static func makePixelatedImage(named name: String, sideInPixels: Int) -> UIImage? {
        let key = "\(name)|\(sideInPixels)" as NSString
        if let cached = pixelatedImages.object(forKey: key) {
            return cached
        }
        guard let pixelated = UIImage(named: name)?.shrinkingVisiblePixels(toSide: sideInPixels) else { return nil }
        pixelatedImages.setObject(pixelated, forKey: key)
        return pixelated
    }

    static func makeFilledImage(named name: String, fillingFraction: CGFloat, maximumScale: CGFloat, canvasSize: CGSize? = nil) -> UIImage? {
        let key = "\(name)|\(fillingFraction)|\(canvasSize.map { "\($0.width)x\($0.height)" } ?? "")" as NSString
        if let cached = filledImages.object(forKey: key) {
            return cached
        }
        guard let filled = UIImage(named: name)?.fillingWithVisiblePixels(fraction: fillingFraction, maximumScale: maximumScale, canvasSize: canvasSize) else { return nil }
        filledImages.setObject(filled, forKey: key)
        return filled
    }
}

enum PokemonSprites {
    static let fillingFraction: CGFloat = 0.63
    static let maximumScale: CGFloat = 3

    static func makeImage(pokemonName: String, formId: String? = nil) -> UIImage? {
        if let formId = formId, let formImage = makeFilledImage(named: "\(pokemonName.lowercased())-\(formId)") {
            return formImage
        }
        return makeFilledImage(named: pokemonName.lowercased())
    }

    fileprivate static func makeFilledImage(named name: String) -> UIImage? {
        return PixelArt.makeFilledImage(named: name, fillingFraction: fillingFraction, maximumScale: maximumScale)
    }

    static func makeLargeImage(pokemonName: String, formId: String? = nil) -> UIImage? {
        let assetName = makeAssetName(pokemonName: pokemonName, formId: formId)
        guard let asset = NSDataAsset(name: assetName) ?? NSDataAsset(name: pokemonName),
              let source = CGImageSourceCreateWithData(asset.data as CFData, nil),
              let frame = CGImageSourceCreateImageAtIndex(source, max(CGImageSourceGetCount(source) - 1, 0), nil) else { return makeImage(pokemonName: pokemonName, formId: formId) }
        return UIImage(cgImage: frame)
    }

    static func makeAssetName(pokemonName: String, formId: String?) -> String {
        guard let formId = formId else { return pokemonName }
        return "\(pokemonName)-\(formId)"
    }

    static func makeTitle(pokemonName: String, formName: String?) -> String {
        guard let formName = formName else { return pokemonName }
        return "\(pokemonName) (\(formName))"
    }
}

extension UIImage {
    func scalingCrisply(toFit side: CGFloat) -> UIImage {
        let minimumWholePixelFill: CGFloat = 0.8
        let minimumPixelArtFactor: CGFloat = 2
        let screenScale = UIScreen.main.scale
        let sourcePixels = max(size.width, size.height) * scale
        let exactFactor = side * screenScale / sourcePixels
        let wholeFactor = floor(exactFactor)
        let factor = wholeFactor / exactFactor >= minimumWholePixelFill ? wholeFactor : exactFactor
        let drawnSize = CGSize(width: size.width * scale * factor / screenScale, height: size.height * scale * factor / screenScale)
        let origin = CGPoint(x: ((side - drawnSize.width) / 2 * screenScale).rounded() / screenScale,
                             y: ((side - drawnSize.height) / 2 * screenScale).rounded() / screenScale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = screenScale
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { context in
            context.cgContext.interpolationQuality = factor >= minimumPixelArtFactor ? .none : .high
            draw(in: CGRect(origin: origin, size: drawnSize))
        }
    }

    func centeringVisiblePixels() -> UIImage {
        guard let visibleRect = findVisiblePixelRect() else { return self }
        let canvas = CGRect(origin: .zero, size: size)
        let offset = CGPoint(x: canvas.midX - visibleRect.midX, y: canvas.midY - visibleRect.midY)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = scale
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            context.cgContext.interpolationQuality = .none
            draw(at: CGPoint(x: offset.x.rounded(), y: offset.y.rounded()))
        }
    }

    func fillingWithVisiblePixels(fraction: CGFloat, maximumScale: CGFloat, canvasSize: CGSize? = nil) -> UIImage {
        guard let visibleRect = findVisiblePixelRect() else { return self }
        let canvas = canvasSize ?? size
        let target = CGSize(width: canvas.width * fraction, height: canvas.height * fraction)
        let scale = min(target.width / visibleRect.width, target.height / visibleRect.height, maximumScale)
        let scaledSize = CGSize(width: visibleRect.width * scale, height: visibleRect.height * scale)
        let destination = CGRect(x: (canvas.width - scaledSize.width) / 2, y: (canvas.height - scaledSize.height) / 2, width: scaledSize.width, height: scaledSize.height)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = UIScreen.main.scale
        return UIGraphicsImageRenderer(size: canvas, format: format).image { context in
            context.cgContext.interpolationQuality = .none
            guard let visiblePixels = cgImage?.cropping(to: visibleRect.applying(CGAffineTransform(scaleX: self.scale, y: self.scale))) else { return }
            UIImage(cgImage: visiblePixels).draw(in: destination)
        }
    }

    func shrinkingVisiblePixels(toSide side: Int) -> UIImage? {
        guard side > 0, let visibleRect = findVisiblePixelRect(),
              let visiblePixels = cgImage?.cropping(to: visibleRect.applying(CGAffineTransform(scaleX: scale, y: scale))),
              let context = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = context.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        context.interpolationQuality = .high
        context.draw(visiblePixels, in: CGRect(x: 0, y: 0, width: side, height: side))
        for offset in stride(from: 0, to: side * side * 4, by: 4) {
            let alpha = Int(data[offset + 3])
            guard alpha < 255 else { continue }
            if alpha < 110 {
                (0..<4).forEach { data[offset + $0] = 0 }
            } else {
                (0..<3).forEach { data[offset + $0] = UInt8(min(Int(data[offset + $0]) * 255 / alpha, 255)) }
                data[offset + 3] = 255
            }
        }
        return context.makeImage().map { UIImage(cgImage: $0) }
    }

    func findVisibleBottomFraction() -> CGFloat? {
        guard size.height > 0, let visibleRect = findVisiblePixelRect() else { return nil }
        return visibleRect.maxY / size.height
    }

    func findVisiblePixelRect() -> CGRect? {
        guard let cgImage = cgImage else { return nil }
        let width = cgImage.width
        let height = cgImage.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        var minX = width, minY = height, maxX = -1, maxY = -1
        for y in 0..<height {
            for x in 0..<width where pixels[(y * width + x) * 4 + 3] > 0 {
                minX = min(minX, x)
                maxX = max(maxX, x)
                minY = min(minY, y)
                maxY = max(maxY, y)
            }
        }
        guard maxX >= minX, maxY >= minY else { return nil }
        let pointsPerPixel = 1 / scale
        return CGRect(x: CGFloat(minX) * pointsPerPixel, y: CGFloat(minY) * pointsPerPixel,
                      width: CGFloat(maxX - minX + 1) * pointsPerPixel, height: CGFloat(maxY - minY + 1) * pointsPerPixel)
    }
}
