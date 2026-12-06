import UIKit

struct PreviewChoice {
    let title: String
    let preview: UIImage?
}

final class PreviewChoicePicker: UIView {
    static let previewSide: CGFloat = 64
    fileprivate static let columns = 4
    fileprivate static let selectedBorderWidth: CGFloat = 3

    var onSelect: ((Int) -> Void)?

    fileprivate(set) var selectedIndex: Int {
        didSet { updateSelection() }
    }
    fileprivate var choiceViews = [(button: UIButton, preview: UIImageView, label: UILabel)]()

    init(choices: [PreviewChoice], selectedIndex: Int) {
        self.selectedIndex = selectedIndex
        super.init(frame: .zero)
        let grid = UIStackView()
        grid.axis = .vertical
        grid.spacing = Spacing.medium
        for rowStart in stride(from: 0, to: choices.count, by: Self.columns) {
            let row = UIStackView()
            row.distribution = .fillEqually
            row.alignment = .top
            row.spacing = Spacing.small
            for index in rowStart..<rowStart + Self.columns {
                row.addArrangedSubview(choices.indices.contains(index) ? makeChoice(choices[index], at: index) : UIView())
            }
            grid.addArrangedSubview(row)
        }
        addAutoLayoutSubviews(grid)
        grid.pinEdges(to: self)
        updateSelection()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func updatePreviews(_ previews: [UIImage?]) {
        for (choiceView, preview) in zip(choiceViews, previews) {
            choiceView.preview.image = preview
        }
    }

    fileprivate func makeChoice(_ choice: PreviewChoice, at index: Int) -> UIView {
        let preview = UIImageView(image: choice.preview)
        preview.layer.magnificationFilter = .nearest
        preview.layer.cornerRadius = CornerRadius.small
        preview.layer.borderColor = Color.accent.cgColor
        preview.clipsToBounds = true
        let label = UILabel(style: .caption1, color: Color.textSecondary, lines: 2)
        label.text = choice.title
        label.textAlignment = .center
        let button = UIButton(type: .custom)
        button.accessibilityLabel = choice.title
        button.addAction(UIAction { [weak self] _ in self?.choose(index) }, for: .touchUpInside)
        let column = UIView()
        column.addAutoLayoutSubviews(preview, label, button)
        NSLayoutConstraint.activate([
            preview.topAnchor.constraint(equalTo: column.topAnchor),
            preview.centerXAnchor.constraint(equalTo: column.centerXAnchor),
            preview.widthAnchor.constraint(equalToConstant: Self.previewSide),
            preview.heightAnchor.constraint(equalToConstant: Self.previewSide),
            label.topAnchor.constraint(equalTo: preview.bottomAnchor, constant: Spacing.extraSmall),
            label.leadingAnchor.constraint(equalTo: column.leadingAnchor),
            label.trailingAnchor.constraint(equalTo: column.trailingAnchor),
            label.bottomAnchor.constraint(equalTo: column.bottomAnchor)
        ])
        button.pinEdges(to: column)
        choiceViews.append((button, preview, label))
        return column
    }

    fileprivate func choose(_ index: Int) {
        guard index != selectedIndex else { return }
        selectedIndex = index
        Haptics.tap()
        onSelect?(index)
    }

    fileprivate func updateSelection() {
        for (index, choiceView) in choiceViews.enumerated() {
            let isSelected = index == selectedIndex
            choiceView.preview.layer.borderWidth = isSelected ? Self.selectedBorderWidth : 0
            choiceView.label.textColor = isSelected ? Color.accent : Color.textSecondary
            choiceView.label.font = UIFont.make(.caption1, weight: isSelected ? .semibold : .regular)
            choiceView.button.accessibilityTraits = isSelected ? [.button, .selected] : .button
        }
    }
}
