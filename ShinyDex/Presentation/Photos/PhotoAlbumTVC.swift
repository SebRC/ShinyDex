import UIKit

final class PhotoAlbumTVC: UITableViewController {
    fileprivate static let cellIdentifier = "photoAlbumCell"
    fileprivate static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }()

    fileprivate let container: AppContainer
    fileprivate var album = PhotoAlbum(photos: [], isPlayerFemale: false)
    fileprivate var renderedPhotos = [PhotoID: UIImage]()

    init(container: AppContainer) {
        self.container = container
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Photo Album"
        navigationItem.largeTitleDisplayMode = .always
        let takeButton = UIBarButtonItem(image: UIImage(systemName: "camera"), style: .plain, target: self, action: #selector(takePressed))
        takeButton.accessibilityLabel = "Take a photo"
        navigationItem.rightBarButtonItem = takeButton
        tableView.backgroundColor = Color.background
        tableView.separatorColor = Color.separator
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: PhotoAlbumTVC.cellIdentifier)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        album = container.getPhotos.handle(GetPhotosQuery())
        renderedPhotos = [:]
        tableView.backgroundView = album.photos.isEmpty
            ? EmptyStateView(symbolName: "camera", title: "No photos yet", message: "Pick a spot from HeartGold, SoulSilver or Platinum and take a photo with your party.")
            : nil
        tableView.reloadData()
    }

    fileprivate func makeImage(of photo: PhotoSummary) -> UIImage? {
        if let image = renderedPhotos[photo.id] {
            return image
        }
        let image = PhotoArt.render(spot: photo.spot, subjects: PhotoArt.makeSubjects(of: photo), sheets: PhotoArt.makeSheets(of: photo, isPlayerFemale: album.isPlayerFemale), scale: 2)
        renderedPhotos[photo.id] = image
        return image
    }

    @objc fileprivate func takePressed() {
        navigationController?.pushViewController(PhotoSpotPickerTVC(container: container, isPlayerFemale: album.isPlayerFemale), animated: true)
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return album.photos.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let photo = album.photos[indexPath.row]
        let cell = tableView.dequeueReusableCell(withIdentifier: PhotoAlbumTVC.cellIdentifier, for: indexPath)
        var content = UIListContentConfiguration.subtitleCell()
        content.image = makeImage(of: photo)
        content.imageProperties.maximumSize = CGSize(width: 96, height: 72)
        content.imageProperties.cornerRadius = CornerRadius.tiny
        content.text = photo.spot.name
        content.textProperties.font = UIFont.make(.body, weight: .semibold)
        content.textProperties.color = Color.textPrimary
        content.secondaryText = PhotoAlbumTVC.dateFormatter.string(from: photo.takenDate)
        content.secondaryTextProperties.font = UIFont.make(.subheadline, weight: .regular)
        content.secondaryTextProperties.color = Color.textTertiary
        cell.contentConfiguration = content
        cell.backgroundColor = Color.surface
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let photo = album.photos[indexPath.row]
        navigationController?.pushViewController(PhotoDetailVC(container: container, photo: photo, isPlayerFemale: album.isPlayerFemale), animated: true)
    }
}
