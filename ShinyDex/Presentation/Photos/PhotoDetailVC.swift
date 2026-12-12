import UIKit

final class PhotoDetailVC: UIViewController {
    fileprivate static let shareScale: CGFloat = 4
    fileprivate static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .long
        formatter.timeStyle = .none
        return formatter
    }()

    fileprivate let container: AppContainer
    fileprivate var photo: PhotoSummary
    fileprivate let isPlayerFemale: Bool
    fileprivate let imageView = UIImageView()
    fileprivate let dateLabel = UILabel(style: .subheadline, color: Color.textTertiary)
    fileprivate let partyLabel = UILabel(style: .body, color: Color.textPrimary)

    init(container: AppContainer, photo: PhotoSummary, isPlayerFemale: Bool) {
        self.container = container
        self.photo = photo
        self.isPlayerFemale = isPlayerFemale
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = photo.spot.name
        navigationItem.largeTitleDisplayMode = .never
        view.backgroundColor = Color.background
        let shareButton = UIBarButtonItem(image: UIImage(systemName: "square.and.arrow.up"), style: .plain, target: self, action: #selector(sharePressed))
        shareButton.accessibilityLabel = "Share photo"
        navigationItem.rightBarButtonItem = shareButton

        imageView.layer.magnificationFilter = .nearest
        imageView.contentMode = .scaleAspectFit
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = CornerRadius.small
        imageView.isAccessibilityElement = true
        imageView.accessibilityTraits = .image
        partyLabel.numberOfLines = 0
        let rearrangeButton = UIButton.make(.secondary, title: "Rearrange", symbolName: "hand.draw")
        rearrangeButton.addTarget(self, action: #selector(rearrangePressed), for: .touchUpInside)
        let deleteButton = UIButton.make(.destructive, title: "Delete Photo", symbolName: "trash")
        deleteButton.addTarget(self, action: #selector(deletePressed), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [imageView, dateLabel, partyLabel, rearrangeButton, deleteButton])
        stack.axis = .vertical
        stack.spacing = Spacing.medium
        stack.setCustomSpacing(Spacing.small, after: imageView)
        stack.setCustomSpacing(Spacing.extraLarge, after: partyLabel)
        let scrollView = UIScrollView()
        scrollView.alwaysBounceVertical = true
        view.addAutoLayoutSubviews(scrollView)
        scrollView.addAutoLayoutSubviews(stack)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: Spacing.large),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -Spacing.large),
            stack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: Spacing.screenMargin),
            stack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -Spacing.screenMargin),
            imageView.heightAnchor.constraint(equalTo: imageView.widthAnchor, multiplier: PhotoArt.aspectRatio)
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if let reloaded = container.getPhotos.handle(GetPhotosQuery()).photos.first(where: { $0.id == photo.id }) {
            photo = reloaded
        }
        imageView.image = makeImage(scale: PhotoDetailVC.shareScale)
        let names = photo.members.map { $0.pokemon.nickname ?? $0.pokemon.speciesTitle }
        imageView.accessibilityLabel = (["Photo at \(photo.spot.name)"] + names).joined(separator: ", ")
        dateLabel.text = "Taken \(PhotoDetailVC.dateFormatter.string(from: photo.takenDate))"
        partyLabel.text = names.isEmpty ? "Nobody from your party is in this photo." : ListFormatter.localizedString(byJoining: names)
    }

    fileprivate func makeImage(scale: CGFloat) -> UIImage? {
        return PhotoArt.render(spot: photo.spot, subjects: PhotoArt.makeSubjects(of: photo), sheets: PhotoArt.makeSheets(of: photo, isPlayerFemale: isPlayerFemale), scale: scale)
    }

    @objc fileprivate func sharePressed() {
        guard let image = makeImage(scale: PhotoDetailVC.shareScale) else { return }
        let shareSheet = UIActivityViewController(activityItems: [image], applicationActivities: nil)
        shareSheet.popoverPresentationController?.barButtonItem = navigationItem.rightBarButtonItem
        present(shareSheet, animated: true)
    }

    @objc fileprivate func rearrangePressed() {
        navigationController?.pushViewController(PhotoComposerVC(container: container, photo: photo, isPlayerFemale: isPlayerFemale), animated: true)
    }

    @objc fileprivate func deletePressed() {
        presentDestructiveConfirmation(title: "Delete this photo?", message: "It will be removed from your album.", destructiveTitle: "Delete") { [weak self] in
            guard let self = self else { return }
            self.container.deletePhoto.handle(DeletePhotoCommand(photoId: self.photo.id))
            self.navigationController?.popViewController(animated: true)
        }
    }
}
