import UIKit

final class PlaybackWeatherView: UIView {
    fileprivate static let particleCounts: [OverworldSprites.Weather: Int] = [.snow: 70, .leaves: 30, .rain: 90, .fireflies: 26]
    fileprivate static let rainTint: CGFloat = 0.18
    fileprivate static let leafColors: [UIColor] = [Color.Orange500, Color.Orange200, Color.danger]

    var pixelScale: CGFloat = 1
    var elapsed: CFTimeInterval = 0
    var weather = OverworldSprites.Weather.clear
    var outgoingWeather = OverworldSprites.Weather.clear
    var weatherProgress: CGFloat = 1
    var groundTop: CGFloat = 0
    var groundBottom: CGFloat = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        guard weatherProgress < 1, outgoingWeather != weather else {
            drawParticles(of: weather, alpha: 1, in: context)
            return
        }
        drawParticles(of: outgoingWeather, alpha: 1 - weatherProgress, in: context)
        drawParticles(of: weather, alpha: weatherProgress, in: context)
    }

    fileprivate func drawParticles(of weather: OverworldSprites.Weather, alpha: CGFloat, in context: CGContext) {
        guard weather != .clear, alpha > 0 else { return }
        context.saveGState()
        context.setAlpha(alpha)
        defer { context.restoreGState() }
        let time = CGFloat(elapsed)
        let pixel = max(pixelScale.rounded(), 1)
        let count = PlaybackWeatherView.particleCounts[weather] ?? 0
        if weather == .rain {
            Color.background.withAlphaComponent(PlaybackWeatherView.rainTint).setFill()
            context.fill(bounds)
        }
        for index in 0..<count {
            let seedX = CGFloat((index &* 2654435761) & 0xFFFF) / 65535
            let seedY = CGFloat((index &* 2246822519) & 0xFFFF) / 65535
            let seedSpeed = CGFloat((index &* 3266489917) & 0xFF) / 255
            switch weather {
            case .snow:
                let y = wrap(seedY * bounds.height + time * pixel * (14 + 10 * seedSpeed), bounds.height)
                let x = wrap(seedX * bounds.width + sin(time * 1.3 + seedY * 9) * pixel * 4 + time * pixel * 3, bounds.width)
                let size = seedSpeed > 0.6 ? pixel * 2 : pixel
                Color.textPrimary.withAlphaComponent(0.85).setFill()
                context.fill(CGRect(x: snap(x, pixel), y: snap(y, pixel), width: size, height: size))
            case .leaves:
                let y = wrap(seedY * bounds.height + time * pixel * (9 + 6 * seedSpeed), bounds.height)
                let x = wrap(seedX * bounds.width + sin(time * 1.8 + seedY * 7) * pixel * 10 - time * pixel * 6, bounds.width)
                let flip = sin(time * 4 + seedX * 11) > 0
                PlaybackWeatherView.leafColors[index % PlaybackWeatherView.leafColors.count].setFill()
                context.fill(CGRect(x: snap(x, pixel), y: snap(y, pixel), width: pixel * (flip ? 3 : 2), height: pixel * (flip ? 2 : 3)))
            case .rain:
                let y = wrap(seedY * bounds.height + time * pixel * (90 + 40 * seedSpeed), bounds.height)
                let x = wrap(seedX * bounds.width - time * pixel * 18, bounds.width)
                Color.textTertiary.withAlphaComponent(0.6).setFill()
                for step in 0..<4 {
                    context.fill(CGRect(x: snap(x - CGFloat(step) * pixel / 2, pixel), y: snap(y - CGFloat(step) * pixel * 2, pixel), width: pixel, height: pixel * 2))
                }
            case .fireflies:
                let band = max(groundBottom - groundTop, pixel)
                let x = wrap(seedX * bounds.width + sin(time * 0.7 + seedY * 13) * pixel * 12, bounds.width)
                let y = groundTop - band * 0.6 + seedY * band * 1.4 + cos(time * 0.9 + seedX * 17) * pixel * 6
                let glow = max(sin(time * (1.5 + seedSpeed) + seedX * 23), 0)
                guard glow > 0.1 else { continue }
                Color.Orange200.withAlphaComponent(glow * 0.3).setFill()
                context.fill(CGRect(x: snap(x, pixel) - pixel, y: snap(y, pixel) - pixel, width: pixel * 4, height: pixel * 4))
                Color.Orange200.withAlphaComponent(glow).setFill()
                context.fill(CGRect(x: snap(x, pixel), y: snap(y, pixel), width: pixel * 2, height: pixel * 2))
            case .clear:
                break
            }
        }
    }

    fileprivate func wrap(_ value: CGFloat, _ length: CGFloat) -> CGFloat {
        guard length > 0 else { return 0 }
        let remainder = value.truncatingRemainder(dividingBy: length)
        return remainder < 0 ? remainder + length : remainder
    }

    fileprivate func snap(_ value: CGFloat, _ pixel: CGFloat) -> CGFloat {
        return (value / pixel).rounded() * pixel
    }
}
