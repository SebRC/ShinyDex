import UIKit

enum PlaybackPreview {
    fileprivate static let pathHeightInPixels: CGFloat = 22
    fileprivate static let pathBottomInsetInPixels: CGFloat = 6
    fileprivate static let playerFeetInsetInPixels: CGFloat = 4
    fileprivate static let frozenTime: CFTimeInterval = 2.4
    fileprivate static let tourSceneryCount = 3

    static func makeImage(sceneries: [OverworldSprites.SceneryArt], weather: OverworldSprites.Weather, player: OverworldSheet?, size: CGSize, pixelScale: CGFloat,
                          traits: UITraitCollection) -> UIImage {
        let bounds = CGRect(origin: .zero, size: size)
        let ground = PlaybackGroundView(frame: bounds)
        ground.sceneries = Array(sceneries.prefix(tourSceneryCount))
        ground.sceneryLength = size.width / CGFloat(max(ground.sceneries.count, 1))
        ground.pixelScale = pixelScale
        ground.pathBottom = size.height - pathBottomInsetInPixels * pixelScale
        ground.pathTop = ground.pathBottom - pathHeightInPixels * pixelScale
        ground.elapsed = frozenTime
        let weatherView = PlaybackWeatherView(frame: bounds)
        weatherView.pixelScale = pixelScale
        weatherView.weather = weather
        weatherView.elapsed = frozenTime
        weatherView.groundTop = ground.pathTop
        weatherView.groundBottom = ground.pathBottom
        return UIGraphicsImageRenderer(bounds: bounds, format: UIGraphicsImageRendererFormat(for: traits)).image { context in
            Color.background.setFill()
            context.fill(bounds)
            ground.draw(bounds)
            context.cgContext.interpolationQuality = .none
            let playerFeet = CGPoint(x: (size.width / 2).rounded(), y: (ground.pathBottom - playerFeetInsetInPixels * pixelScale).rounded())
            if let art = sceneries.first {
                drawGiftScenery(art, playerFeet: playerFeet, pixelScale: pixelScale)
            }
            if let player = player, let frame = player.makeFrameImage(ofFrame: player.stepFrames.first ?? player.forwardFrame) {
                let side = player.frameSizeInPixels.height * pixelScale
                frame.draw(in: CGRect(x: playerFeet.x - (side / 2).rounded(), y: playerFeet.y - side, width: side, height: side))
            }
            weatherView.draw(bounds)
        }
    }

    fileprivate static func drawGiftScenery(_ art: OverworldSprites.SceneryArt, playerFeet: CGPoint, pixelScale: CGFloat) {
        if let room = art.room {
            room.draw(in: CGRect(x: playerFeet.x - art.roomPlayerFeet.x * pixelScale, y: playerFeet.y - art.roomPlayerFeet.y * pixelScale,
                                 width: room.size.width * pixelScale, height: room.size.height * pixelScale))
        }
        if let prop = art.giftProp {
            let propFeet = CGPoint(x: playerFeet.x + (art.giftSpot?.x ?? 0) * pixelScale, y: playerFeet.y)
            prop.draw(in: CGRect(x: propFeet.x - art.giftPropFeet.x * pixelScale, y: propFeet.y - art.giftPropFeet.y * pixelScale,
                                 width: prop.size.width * pixelScale, height: prop.size.height * pixelScale))
        }
    }
}

final class PlaybackOptionTile: UIControl {
    static let imageAspectRatio: CGFloat = 0.6

    fileprivate let imageView = UIImageView()
    fileprivate let titleLabel = UILabel(style: .footnote, weight: .semibold, color: Color.textSecondary)
    fileprivate let selectedBorderWidth: CGFloat = 2

    override var isSelected: Bool {
        didSet { updateAppearance() }
    }

    override var isHighlighted: Bool {
        didSet { alpha = isHighlighted ? 0.6 : 1 }
    }

    init(title: String, image: UIImage?) {
        super.init(frame: .zero)
        imageView.image = image
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = CornerRadius.small
        imageView.layer.cornerCurve = .continuous
        imageView.layer.magnificationFilter = .nearest
        imageView.isUserInteractionEnabled = false
        titleLabel.text = title
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0
        addAutoLayoutSubviews(imageView, titleLabel)
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: topAnchor),
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: trailingAnchor),
            imageView.heightAnchor.constraint(equalTo: imageView.widthAnchor, multiplier: PlaybackOptionTile.imageAspectRatio),
            titleLabel.topAnchor.constraint(equalTo: imageView.bottomAnchor, constant: Spacing.small),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor),
            titleLabel.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        isAccessibilityElement = true
        accessibilityLabel = title
        updateAppearance()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    fileprivate func updateAppearance() {
        imageView.layer.borderWidth = isSelected ? selectedBorderWidth : 1
        imageView.layer.borderColor = (isSelected ? Color.accent : Color.separator).resolvedColor(with: traitCollection).cgColor
        titleLabel.textColor = isSelected ? Color.textPrimary : Color.textSecondary
        accessibilityTraits = isSelected ? [.button, .selected] : .button
    }
}
