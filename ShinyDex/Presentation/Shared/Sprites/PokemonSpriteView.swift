import UIKit
import FLAnimatedImage
import ImageIO

class PokemonSpriteView: UIView {
	var pointsPerPixel: CGFloat = 3 {
		didSet { setNeedsLayout() }
	}

	var allowsTapToPlay = true {
		didSet { updateTapToPlay() }
	}

	fileprivate let imageView = FLAnimatedImageView()
	fileprivate let tapRecognizer = UITapGestureRecognizer()
	fileprivate var tapToPlaySprite: FLAnimatedImage?
	fileprivate var restingImage: UIImage?
	fileprivate var isReplayQueued = false

	override init(frame: CGRect) {
		super.init(frame: frame)
		isAccessibilityElement = false
		imageView.contentMode = .scaleToFill
		imageView.layer.magnificationFilter = .nearest
		imageView.loopCompletionBlock = { [weak self] _ in
			self?.finishLoop()
		}
		addSubview(imageView)
		tapRecognizer.addTarget(self, action: #selector(playAnimationOnce))
		addGestureRecognizer(tapRecognizer)
	}

	required init?(coder: NSCoder) {
		fatalError("init(coder:) has not been implemented")
	}

	func setPokemon(named name: String) {
		tapToPlaySprite = nil
		restingImage = nil
		isReplayQueued = false
		imageView.animatedImage = nil
		imageView.image = nil
		if let asset = NSDataAsset(name: name) {
			if let sprite = FLAnimatedImage(animatedGIFData: asset.data) {
				let loopsForever = sprite.loopCount == 0
				if loopsForever && !UIAccessibility.isReduceMotionEnabled {
					imageView.animatedImage = sprite
				}
				else {
					tapToPlaySprite = sprite
					restingImage = PokemonSpriteView.makeLastFrame(of: asset.data)
					showTapToPlayStill()
				}
			}
			else {
				imageView.image = UIImage(data: asset.data)
			}
		}
		else {
			imageView.image = UIImage(named: name.lowercased())
		}
		updateTapToPlay()
		setNeedsLayout()
	}

	override func layoutSubviews() {
		super.layoutSubviews()
		let pixelSize = imageView.animatedImage?.size ?? imageView.image?.size ?? .zero
		guard pixelSize.width > 0, pixelSize.height > 0 else { return }
		let fittingScale = min(bounds.width / pixelSize.width, bounds.height / pixelSize.height)
		let scale = min(pointsPerPixel, fittingScale)
		let size = CGSize(width: pixelSize.width * scale, height: pixelSize.height * scale)
		imageView.frame = CGRect(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2, width: size.width, height: size.height)
	}

	fileprivate func updateTapToPlay() {
		tapRecognizer.isEnabled = allowsTapToPlay && tapToPlaySprite != nil
	}

	fileprivate func finishLoop() {
		guard isReplayQueued else {
			showTapToPlayStill()
			return
		}
		isReplayQueued = false
		DispatchQueue.main.async { [weak self] in
			self?.replayAnimation()
		}
	}

	fileprivate func replayAnimation() {
		imageView.animatedImage = nil
		imageView.animatedImage = tapToPlaySprite
	}

	fileprivate func showTapToPlayStill() {
		guard let sprite = tapToPlaySprite else { return }
		imageView.animatedImage = nil
		imageView.image = restingImage ?? sprite.posterImage
	}

	static func findAnimationDuration(named name: String) -> TimeInterval {
		return NSDataAsset(name: name).map { findDuration(of: $0.data) } ?? 0
	}

	fileprivate static func findDuration(of gifData: Data) -> TimeInterval {
		guard let source = CGImageSourceCreateWithData(gifData as CFData, nil) else { return 0 }
		return (0..<CGImageSourceGetCount(source)).reduce(0) { total, index in
			let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
			let gif = properties?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
			let delay = gif?[kCGImagePropertyGIFUnclampedDelayTime] as? TimeInterval ?? gif?[kCGImagePropertyGIFDelayTime] as? TimeInterval ?? 0
			return total + delay
		}
	}

	fileprivate static func makeLastFrame(of gifData: Data) -> UIImage? {
		guard let source = CGImageSourceCreateWithData(gifData as CFData, nil) else { return nil }
		let frameCount = CGImageSourceGetCount(source)
		guard frameCount > 1, let frame = CGImageSourceCreateImageAtIndex(source, frameCount - 1, nil) else { return nil }
		return UIImage(cgImage: frame)
	}

	@objc func playAnimationOnce() {
		guard let sprite = tapToPlaySprite, imageView.animatedImage == nil else { return }
		imageView.animatedImage = sprite
	}

	func playAnimationOrQueueReplay() {
		guard tapToPlaySprite != nil else { return }
		if imageView.animatedImage == nil {
			playAnimationOnce()
		}
		else {
			isReplayQueued = true
		}
	}
}
