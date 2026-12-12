import UIKit

final class BingoSparkleBurstView: UIView {
    struct Wave {
        let delay: CFTimeInterval
        let count: Int
    }

    fileprivate struct Sparkle {
        let delay: CGFloat
        let origin: CGPoint
        let velocity: CGVector
        let lifetime: CGFloat
        let scale: CGFloat
        let spin: CGFloat
        let isAccent: Bool
    }

    fileprivate enum Physics {
        static let birthSpan: CGFloat = 0.12
        static let lifetime: CGFloat = 1.1
        static let lifetimeRange: CGFloat = 0.3
        static let velocity: CGFloat = 180
        static let velocityRange: CGFloat = 80
        static let gravity: CGFloat = 160
        static let scale: CGFloat = 0.6
        static let scaleRange: CGFloat = 0.3
        static let scaleSpeed: CGFloat = -0.4
        static let spin: CGFloat = 2
        static let spinRange: CGFloat = 4
        static let fadeSpeed: CGFloat = 0.8
        static let largestEmitterWidth: CGFloat = 120
    }

    fileprivate static let accentSparkle = makeSparkleImage(color: Color.accent)
    fileprivate static let lightSparkle = makeSparkleImage(color: Color.Orange200)

    fileprivate var sparkles = [Sparkle]()
    var time: CGFloat = -1 {
        didSet {
            isHidden = time < 0 || time > duration
            setNeedsDisplay()
        }
    }

    var duration: CGFloat {
        return (sparkles.map { $0.delay + $0.lifetime }.max() ?? 0)
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
        isHidden = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func prepare(waves: [Wave], around emitter: CGRect, seed: Int) {
        var generator = SeededGenerator(seed: UInt64(truncatingIfNeeded: seed))
        let radii = CGSize(width: min(emitter.width, Physics.largestEmitterWidth) / 2, height: emitter.height / 4)
        sparkles = waves.flatMap { wave in
            (0..<wave.count).map { index -> Sparkle in
                let angle = CGFloat.random(in: 0..<(.pi * 2), using: &generator)
                let direction = CGFloat.random(in: 0..<(.pi * 2), using: &generator)
                let speed = Physics.velocity + CGFloat.random(in: -Physics.velocityRange...Physics.velocityRange, using: &generator)
                return Sparkle(delay: CGFloat(wave.delay) + CGFloat.random(in: 0..<Physics.birthSpan, using: &generator),
                               origin: CGPoint(x: emitter.midX + cos(angle) * radii.width, y: emitter.midY + sin(angle) * radii.height),
                               velocity: CGVector(dx: cos(direction) * speed, dy: sin(direction) * speed),
                               lifetime: Physics.lifetime + CGFloat.random(in: -Physics.lifetimeRange...Physics.lifetimeRange, using: &generator),
                               scale: Physics.scale + CGFloat.random(in: -Physics.scaleRange...Physics.scaleRange, using: &generator),
                               spin: Physics.spin + CGFloat.random(in: -Physics.spinRange...Physics.spinRange, using: &generator),
                               isAccent: index % 3 != 2)
            }
        }
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        for sparkle in sparkles {
            let age = time - sparkle.delay
            guard age >= 0, age < sparkle.lifetime, let image = sparkle.isAccent ? BingoSparkleBurstView.accentSparkle : BingoSparkleBurstView.lightSparkle else { continue }
            let scale = sparkle.scale + Physics.scaleSpeed * age
            let alpha = 1 - Physics.fadeSpeed * age
            guard scale > 0, alpha > 0 else { continue }
            let position = CGPoint(x: sparkle.origin.x + sparkle.velocity.dx * age, y: sparkle.origin.y + sparkle.velocity.dy * age + Physics.gravity * age * age / 2)
            let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            context.saveGState()
            context.translateBy(x: position.x, y: position.y)
            context.rotate(by: sparkle.spin * age)
            image.draw(in: CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height), blendMode: .normal, alpha: alpha)
            context.restoreGState()
        }
    }

    fileprivate static func makeSparkleImage(color: UIColor) -> UIImage? {
        guard let symbol = UIImage.makeSymbol("sparkle", pointSize: 14, weight: .bold) else { return nil }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 3
        return UIGraphicsImageRenderer(size: symbol.size, format: format).image { _ in
            symbol.withTintColor(color, renderingMode: .alwaysOriginal).draw(at: .zero)
        }
    }
}

fileprivate struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64

    init(seed: UInt64) {
        state = seed &+ 0x9E37_79B9_7F4A_7C15
    }

    mutating func next() -> UInt64 {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
        value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
        return value ^ (value >> 31)
    }
}
