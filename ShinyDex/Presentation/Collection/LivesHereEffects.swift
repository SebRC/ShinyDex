import UIKit

struct LivesHereScene {
    var ground = LivesHereGround.plains
    var weather = LivesHereWeather.auto
    var timeOfDay = LivesHereTimeOfDay.auto
}

final class LivesHereEffects {
    fileprivate enum Timing {
        static let splashLifetime: CFTimeInterval = 0.36
        static let emoteLifetime: CFTimeInterval = 1.6
        static let emoteFadeShare: Double = 0.3
    }

    fileprivate static let emoteRiseInPixels: CGFloat = 8
    fileprivate static let emoteDepth: CGFloat = 100_000

    fileprivate enum Kind {
        case splash
        case emote(origin: CGPoint)
    }

    fileprivate struct Mark {
        let layer: CALayer
        let kind: Kind
        let bornAt: CFTimeInterval
        let lifetime: CFTimeInterval
    }

    fileprivate let world: CALayer
    fileprivate let pixelScale: CGFloat
    fileprivate var marks = [Mark]()

    init(world: CALayer, pixelScale: CGFloat) {
        self.world = world
        self.pixelScale = pixelScale
    }

    func addSplash(at point: CGPoint, now: CFTimeInterval) {
        guard let first = LivesHereLifeArt.splashFrames.first else { return }
        add(makeLayer(first, centeredAt: point, depth: point.y), kind: .splash, now: now, lifetime: Timing.splashLifetime)
    }

    func addEmote(_ emote: LivesHereEmote, at point: CGPoint, now: CFTimeInterval) {
        add(makeLayer(emote.image, centeredAt: point, depth: Self.emoteDepth), kind: .emote(origin: point), now: now, lifetime: Timing.emoteLifetime)
    }

    func advance(to now: CFTimeInterval) {
        marks.removeAll { mark in
            let progress = (now - mark.bornAt) / mark.lifetime
            guard progress < 1 else {
                mark.layer.removeFromSuperlayer()
                return true
            }
            switch mark.kind {
            case .splash:
                let frames = LivesHereLifeArt.splashFrames
                let frame = frames[min(Int(progress * Double(frames.count)), frames.count - 1)]
                mark.layer.contents = frame.cgImage
                mark.layer.bounds.size = CGSize(width: frame.size.width * pixelScale, height: frame.size.height * pixelScale)
            case .emote(let origin):
                let rise = (Self.emoteRiseInPixels * pixelScale * CGFloat(min(progress * 2, 1))).rounded()
                mark.layer.position = CGPoint(x: origin.x, y: origin.y - rise)
                mark.layer.opacity = Float(min((1 - progress) / Timing.emoteFadeShare, 1))
            }
            return false
        }
    }

    fileprivate func add(_ layer: CALayer, kind: Kind, now: CFTimeInterval, lifetime: CFTimeInterval) {
        world.addSublayer(layer)
        marks.append(Mark(layer: layer, kind: kind, bornAt: now, lifetime: lifetime))
    }

    fileprivate func makeLayer(_ image: UIImage, centeredAt point: CGPoint, depth: CGFloat) -> CALayer {
        let layer = CALayer()
        layer.contents = image.cgImage
        layer.magnificationFilter = .nearest
        layer.contentsGravity = .resize
        layer.bounds = CGRect(x: 0, y: 0, width: image.size.width * pixelScale, height: image.size.height * pixelScale)
        layer.position = CGPoint(x: point.x.rounded(), y: point.y.rounded())
        layer.zPosition = depth
        layer.actions = ["position": NSNull(), "opacity": NSNull(), "contents": NSNull(), "bounds": NSNull()]
        return layer
    }
}
