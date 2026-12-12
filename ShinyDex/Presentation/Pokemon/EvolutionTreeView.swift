import UIKit

final class EvolutionTreeView: UIStackView {
    static let lineWidth: CGFloat = 2
    static let lineColor = Color.separator

    fileprivate var entranceViews = [(view: UIView, restingAlpha: CGFloat)]()

    init(tree: EvolutionTree, onSelect: @escaping (Int) -> Void) {
        super.init(frame: .zero)
        axis = .horizontal
        alignment = .top
        spacing = Spacing.extraLarge
        for stage in tree.firstStages {
            addArrangedSubview(EvolutionBranchView(stage: stage, currentNumber: tree.number, onSelect: onSelect))
        }
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func findScrollingRows() -> [UIScrollView] {
        return EvolutionTreeView.findSubviews(of: EvolutionBranchScrollView.self, in: self)
    }

    func revealCurrentStage() {
        for row in findScrollingRows() {
            guard let current = EvolutionTreeView.findSubviews(of: EvolutionStageView.self, in: row).first(where: { $0.isCurrent }) else { continue }
            row.scrollRectToVisible(current.convert(current.bounds, to: row), animated: false)
        }
    }

    func prepareEntrance() {
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        let stages: [UIView] = EvolutionTreeView.findSubviews(of: EvolutionStageView.self, in: self)
        let chips: [UIView] = EvolutionTreeView.findSubviews(of: EvolutionStepChip.self, in: self)
        let views = (stages + chips).sorted { $0.convert($0.bounds, to: self).minY < $1.convert($1.bounds, to: self).minY }
        entranceViews = views.map { (view: $0, restingAlpha: $0.alpha) }
        for view in views {
            view.alpha = 0
            view.transform = CGAffineTransform(translationX: 0, y: Spacing.medium).scaledBy(x: 0.9, y: 0.9)
        }
    }

    func playEntrance() {
        for (index, entrance) in entranceViews.enumerated() {
            UIView.animate(withDuration: 0.45, delay: 0.04 * Double(index), usingSpringWithDamping: 0.75, initialSpringVelocity: 0, options: [.allowUserInteraction]) {
                entrance.view.alpha = entrance.restingAlpha
                entrance.view.transform = .identity
            }
        }
        entranceViews = []
    }

    fileprivate static func findSubviews<View: UIView>(of type: View.Type, in view: UIView) -> [View] {
        return view.subviews.flatMap { subview -> [View] in
            guard let match = subview as? View else { return findSubviews(of: type, in: subview) }
            return [match] + findSubviews(of: type, in: subview)
        }
    }

    fileprivate static func makeLineLayer() -> CAShapeLayer {
        let line = CAShapeLayer()
        line.strokeColor = lineColor.cgColor
        line.fillColor = nil
        line.lineWidth = lineWidth
        line.lineCap = .round
        line.lineJoin = .round
        return line
    }
}

fileprivate final class EvolutionBranchScrollView: UIScrollView {
    init(row: UIView) {
        super.init(frame: .zero)
        showsHorizontalScrollIndicator = false
        alwaysBounceHorizontal = true
        clipsToBounds = false
        addAutoLayoutSubviews(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: contentLayoutGuide.topAnchor),
            row.bottomAnchor.constraint(equalTo: contentLayoutGuide.bottomAnchor),
            row.leadingAnchor.constraint(equalTo: contentLayoutGuide.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: contentLayoutGuide.trailingAnchor),
            row.heightAnchor.constraint(equalTo: frameLayoutGuide.heightAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

fileprivate final class EvolutionBranchView: UIStackView {
    static let maximumBranchesOnScreen = 3

    fileprivate let stageView: EvolutionStageView
    fileprivate var laterStages: UIView?
    fileprivate let stem = EvolutionTreeView.makeLineLayer()

    init(stage: EvolutionTreeStage, currentNumber: Int, onSelect: @escaping (Int) -> Void) {
        stageView = EvolutionStageView(stage: stage, isCurrent: stage.number == currentNumber, onSelect: onSelect)
        super.init(frame: .zero)
        axis = .vertical
        alignment = .center
        spacing = Spacing.large
        layer.insertSublayer(stem, at: 0)
        addArrangedSubview(stageView)
        guard !stage.evolutions.isEmpty else { return }
        let columns = stage.evolutions.map { EvolutionColumnView(stage: $0, currentNumber: currentNumber, onSelect: onSelect) }
        let row = EvolutionRowView(columns: columns)
        let laterStages: UIView = columns.count > EvolutionBranchView.maximumBranchesOnScreen ? EvolutionBranchScrollView(row: row) : row
        addArrangedSubview(laterStages)
        self.laterStages = laterStages
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let laterStages = laterStages else {
            stem.path = nil
            return
        }
        let path = UIBezierPath()
        path.move(to: CGPoint(x: stageView.frame.midX, y: stageView.frame.maxY + Spacing.extraSmall))
        path.addLine(to: CGPoint(x: stageView.frame.midX, y: laterStages.frame.minY))
        stem.path = path.cgPath
    }
}

fileprivate final class EvolutionColumnView: UIStackView {
    let slot: EvolutionStepSlot

    init(stage: EvolutionTreeStage, currentNumber: Int, onSelect: @escaping (Int) -> Void) {
        slot = EvolutionStepSlot(step: stage.step, isInScope: stage.isInScope)
        super.init(frame: .zero)
        axis = .vertical
        alignment = .center
        addArrangedSubview(slot)
        addArrangedSubview(EvolutionBranchView(stage: stage, currentNumber: currentNumber, onSelect: onSelect))
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

fileprivate final class EvolutionRowView: UIStackView {
    fileprivate let columns: [EvolutionColumnView]
    fileprivate let lines = EvolutionTreeView.makeLineLayer()

    init(columns: [EvolutionColumnView]) {
        self.columns = columns
        super.init(frame: .zero)
        alignment = .top
        spacing = Spacing.medium
        layer.insertSublayer(lines, at: 0)
        for column in columns {
            addArrangedSubview(column)
        }
        NSLayoutConstraint.activate(columns.dropFirst().map { $0.slot.heightAnchor.constraint(equalTo: columns[0].slot.heightAnchor) })
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard columns.count > 1, let first = columns.first, let last = columns.last else {
            lines.path = nil
            return
        }
        let path = UIBezierPath()
        path.move(to: CGPoint(x: first.frame.midX, y: 0))
        path.addLine(to: CGPoint(x: last.frame.midX, y: 0))
        lines.path = path.cgPath
    }
}

fileprivate final class EvolutionStepSlot: UIView {
    let chip: EvolutionStepChip
    fileprivate let lines = EvolutionTreeView.makeLineLayer()

    init(step: EvolutionStep?, isInScope: Bool) {
        chip = EvolutionStepChip(step: step, isInScope: isInScope)
        super.init(frame: .zero)
        layer.insertSublayer(lines, at: 0)
        addAutoLayoutSubviews(chip)
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: EvolutionStageView.width),
            chip.topAnchor.constraint(equalTo: topAnchor, constant: Spacing.medium),
            chip.centerXAnchor.constraint(equalTo: centerXAnchor),
            chip.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor),
            chip.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -Spacing.medium)
        ])
        let fitsChip = chip.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -Spacing.medium)
        fitsChip.priority = .defaultLow
        fitsChip.isActive = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let path = UIBezierPath()
        path.move(to: CGPoint(x: chip.frame.midX, y: 0))
        path.addLine(to: CGPoint(x: chip.frame.midX, y: chip.frame.minY))
        path.move(to: CGPoint(x: chip.frame.midX, y: chip.frame.maxY))
        path.addLine(to: CGPoint(x: chip.frame.midX, y: bounds.maxY))
        lines.path = path.cgPath
    }
}

fileprivate final class EvolutionPlatformView: UIView {
    override class var layerClass: AnyClass {
        return CAShapeLayer.self
    }

    init(color: UIColor) {
        super.init(frame: .zero)
        (layer as! CAShapeLayer).fillColor = color.cgColor
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        (layer as! CAShapeLayer).path = UIBezierPath(ovalIn: bounds).cgPath
    }
}

fileprivate final class EvolutionStepChip: UIView {
    static let itemSize: CGFloat = 20

    init(step: EvolutionStep?, isInScope: Bool) {
        super.init(frame: .zero)
        backgroundColor = Color.surfaceRaised
        layer.cornerCurve = .continuous
        let stack = UIStackView()
        stack.alignment = .center
        stack.spacing = Spacing.extraSmall
        if let itemImage = step?.itemId.flatMap({ UIImage(named: "item-\($0)") }) {
            let itemView = UIImageView(image: itemImage)
            itemView.contentMode = .scaleAspectFit
            itemView.layer.magnificationFilter = .nearest
            stack.addArrangedSubview(itemView)
            NSLayoutConstraint.activate([
                itemView.widthAnchor.constraint(equalToConstant: EvolutionStepChip.itemSize),
                itemView.heightAnchor.constraint(equalToConstant: EvolutionStepChip.itemSize)
            ])
        }
        let label = UILabel(style: .caption1, weight: .medium, color: Color.textSecondary, lines: 2)
        label.text = EvolutionStepText.makeLabel(for: step)
        label.textAlignment = .center
        stack.addArrangedSubview(label)
        addAutoLayoutSubviews(stack)
        stack.pinEdges(to: self, insets: UIEdgeInsets(top: Spacing.extraSmall, left: Spacing.small, bottom: Spacing.extraSmall, right: Spacing.small))
        alpha = isInScope ? 1 : EvolutionStageView.outsideScopeAlpha
        isAccessibilityElement = true
        accessibilityLabel = "Evolves: \(EvolutionStepText.makeAccessibilityLabel(for: step))"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = min(CornerRadius.capsule(height: bounds.height), CornerRadius.standard)
    }
}

fileprivate final class EvolutionStageView: UIControl {
    static let width: CGFloat = 104
    static let spriteSize: CGFloat = 96
    static let glowSize: CGFloat = 150
    static let platformSize = CGSize(width: 84, height: 20)
    static let outsideScopeAlpha: CGFloat = 0.4
    static let pressedAlpha: CGFloat = 0.6

    fileprivate let number: Int
    fileprivate let isCurrent: Bool
    fileprivate let restingAlpha: CGFloat
    fileprivate let onSelect: (Int) -> Void

    init(stage: EvolutionTreeStage, isCurrent: Bool, onSelect: @escaping (Int) -> Void) {
        number = stage.number
        self.isCurrent = isCurrent
        restingAlpha = stage.isInScope ? 1 : EvolutionStageView.outsideScopeAlpha
        self.onSelect = onSelect
        super.init(frame: .zero)

        let glow = GlowView(intensity: 0.35)
        glow.isHidden = !isCurrent
        let platform = EvolutionPlatformView(color: isCurrent ? Color.accentSubtle : Color.surface)
        let sprite = UIImageView(image: PokemonSprites.makeLargeImage(pokemonName: stage.name))
        sprite.contentMode = .scaleAspectFit
        sprite.layer.magnificationFilter = .nearest
        let caughtBadge = UIImageView(image: UIImage(systemName: PokemonCell.logCatchSymbol))
        caughtBadge.tintColor = Color.accent
        caughtBadge.preferredSymbolConfiguration = UIImage.SymbolConfiguration(font: UIFont.make(.footnote, weight: .semibold))
        caughtBadge.isHidden = !stage.isCaught
        let nameLabel = UILabel(style: .subheadline, weight: .semibold, color: isCurrent ? Color.accent : Color.textPrimary, lines: 2)
        nameLabel.text = stage.name
        nameLabel.textAlignment = .center

        for view in [glow, platform, sprite, caughtBadge, nameLabel] as [UIView] {
            view.isUserInteractionEnabled = false
        }
        addAutoLayoutSubviews(glow, platform, sprite, caughtBadge, nameLabel)
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: EvolutionStageView.width),
            sprite.topAnchor.constraint(equalTo: topAnchor),
            sprite.centerXAnchor.constraint(equalTo: centerXAnchor),
            sprite.widthAnchor.constraint(equalToConstant: EvolutionStageView.spriteSize),
            sprite.heightAnchor.constraint(equalToConstant: EvolutionStageView.spriteSize),
            glow.centerXAnchor.constraint(equalTo: sprite.centerXAnchor),
            glow.centerYAnchor.constraint(equalTo: sprite.centerYAnchor),
            glow.widthAnchor.constraint(equalToConstant: EvolutionStageView.glowSize),
            glow.heightAnchor.constraint(equalToConstant: EvolutionStageView.glowSize),
            platform.centerXAnchor.constraint(equalTo: sprite.centerXAnchor),
            platform.centerYAnchor.constraint(equalTo: sprite.bottomAnchor, constant: -Spacing.extraSmall),
            platform.widthAnchor.constraint(equalToConstant: EvolutionStageView.platformSize.width),
            platform.heightAnchor.constraint(equalToConstant: EvolutionStageView.platformSize.height),
            caughtBadge.topAnchor.constraint(equalTo: sprite.topAnchor),
            caughtBadge.trailingAnchor.constraint(equalTo: sprite.trailingAnchor),
            nameLabel.topAnchor.constraint(equalTo: sprite.bottomAnchor, constant: Spacing.small),
            nameLabel.leadingAnchor.constraint(equalTo: leadingAnchor),
            nameLabel.trailingAnchor.constraint(equalTo: trailingAnchor),
            nameLabel.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        alpha = restingAlpha
        addTarget(self, action: #selector(stagePressed), for: .touchUpInside)

        isAccessibilityElement = true
        accessibilityLabel = stage.name
        accessibilityValue = [isCurrent ? "Shown on this screen" : nil, stage.isCaught ? "Caught" : "Not caught",
                              stage.isInScope ? nil : "Outside your hunting scope"].compactMap { $0 }.joined(separator: ", ")
        accessibilityTraits = isCurrent ? [.staticText] : [.button]
        accessibilityHint = isCurrent ? nil : "Opens its tracker"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isHighlighted: Bool {
        didSet {
            alpha = isHighlighted && !isCurrent ? restingAlpha * EvolutionStageView.pressedAlpha : restingAlpha
        }
    }

    @objc fileprivate func stagePressed() {
        guard !isCurrent else { return }
        onSelect(number)
    }
}
