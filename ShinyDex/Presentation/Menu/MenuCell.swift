import UIKit

class MenuCell: UITableViewCell {
	static let regionImageSize = CGSize(width: 112, height: 47)
	static let iconSize = CGSize(width: 56, height: 56)

	static let reuseIdentifier = "menuCell"

	let generationImage = UIImageView()
	let generationLabel = UILabel(style: .title3, weight: .semibold)
	fileprivate let subtitleLabel = UILabel(style: .footnote, color: Color.textTertiary)

	override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
		super.init(style: style, reuseIdentifier: reuseIdentifier)
		backgroundColor = Color.surface
		let selectedBackground = UIView()
		selectedBackground.backgroundColor = Color.surfaceRaised
		selectedBackgroundView = selectedBackground
		accessoryType = .disclosureIndicator
		generationImage.contentMode = .scaleAspectFit
		generationImage.layer.magnificationFilter = .nearest
		generationImage.isAccessibilityElement = false
		generationImage.tintColor = Color.accent
		generationLabel.adjustsFontSizeToFitWidth = true
		generationLabel.minimumScaleFactor = 0.8
		subtitleLabel.adjustsFontSizeToFitWidth = true
		subtitleLabel.minimumScaleFactor = 0.8

		let labels = UIStackView(arrangedSubviews: [generationLabel, subtitleLabel])
		labels.axis = .vertical
		labels.spacing = 3
		let row = UIStackView(arrangedSubviews: [generationImage, labels])
		row.alignment = .center
		row.spacing = 10
		contentView.addAutoLayoutSubviews(row)
		NSLayoutConstraint.activate([
			row.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor, constant: -4),
			row.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
			row.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
			row.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12),
			generationImage.widthAnchor.constraint(equalToConstant: MenuCell.iconSize.width),
			generationImage.heightAnchor.constraint(equalToConstant: MenuCell.iconSize.height)
		])
	}

	required init?(coder: NSCoder) {
		fatalError("init(coder:) has not been implemented")
	}

	func configure(title: String, subtitle: String, image: UIImage?) {
		generationLabel.text = title
		subtitleLabel.text = subtitle
		generationImage.image = image
		accessibilityLabel = "\(title), \(subtitle)"
		accessibilityTraits = .button
	}
}
