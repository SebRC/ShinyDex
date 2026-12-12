import UIKit

final class PhotoCanvasView: UIView {
    var onArrange: (([PhotoSubject]) -> Void)?

    fileprivate let backgroundView = UIImageView()
    fileprivate var spot: PhotoSpotSummary?
    fileprivate var subjects = [PhotoSubject]()
    fileprivate var sheets = [PhotoSubject.Kind: OverworldSheet]()
    fileprivate var spriteViews = [PhotoSubject.Kind: FollowerView]()
    fileprivate var draggedKind: PhotoSubject.Kind?
    fileprivate var dragStartCenter = CGPoint.zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        layer.cornerRadius = CornerRadius.small
        backgroundColor = Color.surface
        backgroundView.layer.magnificationFilter = .nearest
        backgroundView.contentMode = .scaleToFill
        addSubview(backgroundView)
        addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(panned)))
        isAccessibilityElement = true
        accessibilityTraits = .image
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(spot: PhotoSpotSummary, subjects: [PhotoSubject], sheets: [PhotoSubject.Kind: OverworldSheet]) {
        self.spot = spot
        self.subjects = subjects
        self.sheets = sheets
        backgroundView.image = UIImage(named: spot.imageName)
        accessibilityLabel = "Photo at \(spot.name)"
        spriteViews.values.forEach { $0.removeFromSuperview() }
        spriteViews = [:]
        for subject in subjects {
            guard let sheet = sheets[subject.kind] else { continue }
            let spriteView = FollowerView(sheet: sheet, pixelScale: 1)
            spriteViews[subject.kind] = spriteView
            addSubview(spriteView)
        }
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        backgroundView.frame = bounds
        guard let spot = spot else { return }
        for subject in PhotoArt.sortByDepth(subjects) where subject.kind != draggedKind {
            guard let spriteView = spriteViews[subject.kind], let spotTile = PhotoArt.findSpotTile(subject.tile, on: spot) else { continue }
            spriteView.frame = PhotoArt.makeSpriteFrame(of: spriteView.sheet, on: spotTile, in: bounds.size)
            bringSubviewToFront(spriteView)
        }
    }

    fileprivate func findSubject(at point: CGPoint) -> PhotoSubject? {
        return PhotoArt.sortByDepth(subjects).reversed().first { subject in
            spriteViews[subject.kind]?.frame.insetBy(dx: bounds.width * 0.02, dy: 0).contains(point) ?? false
        }
    }

    fileprivate func findNearestTile(to point: CGPoint) -> PhotoTile? {
        guard let spot = spot else { return nil }
        return spot.tiles.min { first, second in
            let a = PhotoArt.makeFootPoint(of: first, in: bounds.size), b = PhotoArt.makeFootPoint(of: second, in: bounds.size)
            return hypot(a.x - point.x, a.y - point.y) < hypot(b.x - point.x, b.y - point.y)
        }?.tile
    }

    @objc fileprivate func panned(_ gesture: UIPanGestureRecognizer) {
        switch gesture.state {
        case .began:
            guard let subject = findSubject(at: gesture.location(in: self)), let spriteView = spriteViews[subject.kind] else { return }
            draggedKind = subject.kind
            dragStartCenter = spriteView.center
            bringSubviewToFront(spriteView)
            Haptics.tap()
        case .changed:
            guard let kind = draggedKind, let spriteView = spriteViews[kind] else { return }
            let translation = gesture.translation(in: self)
            spriteView.center = CGPoint(x: dragStartCenter.x + translation.x, y: dragStartCenter.y + translation.y)
        case .ended, .cancelled, .failed:
            guard let kind = draggedKind, let spriteView = spriteViews[kind],
                  let index = subjects.firstIndex(where: { $0.kind == kind }) else { return }
            let foot = PhotoArt.makeFootPoint(ofSpriteFrame: spriteView.frame, sheet: spriteView.sheet)
            if let tile = findNearestTile(to: foot), tile != subjects[index].tile {
                if let occupant = subjects.firstIndex(where: { $0.tile == tile }) {
                    subjects[occupant].tile = subjects[index].tile
                }
                subjects[index].tile = tile
                Haptics.tap()
            }
            draggedKind = nil
            UIView.animate(withDuration: 0.15) { self.layoutSubviews() }
            onArrange?(subjects)
        default:
            break
        }
    }
}
