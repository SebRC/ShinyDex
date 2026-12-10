import UIKit

final class PhotoSpotPickerTVC: UITableViewController {
    fileprivate static let cellIdentifier = "photoSpotCell"

    fileprivate let container: AppContainer
    fileprivate let isPlayerFemale: Bool
    fileprivate var regions = [(name: String, spots: [PhotoSpotSummary])]()

    init(container: AppContainer, isPlayerFemale: Bool) {
        self.container = container
        self.isPlayerFemale = isPlayerFemale
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Choose a Spot"
        navigationItem.largeTitleDisplayMode = .never
        tableView.backgroundColor = Color.background
        tableView.separatorColor = Color.separator
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: PhotoSpotPickerTVC.cellIdentifier)
        let spots = container.getPhotoSpots.handle(GetPhotoSpotsQuery())
        regions = ["Johto", "Kanto", "Sinnoh"].map { region in (region, spots.filter { $0.region == region }) }.filter { !$0.spots.isEmpty }
    }

    override func numberOfSections(in tableView: UITableView) -> Int {
        return regions.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return regions[section].spots.count
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        return SectionHeaderView.make(for: tableView, title: regions[section].name)
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let spot = regions[indexPath.section].spots[indexPath.row]
        let cell = tableView.dequeueReusableCell(withIdentifier: PhotoSpotPickerTVC.cellIdentifier, for: indexPath)
        var content = UIListContentConfiguration.cell()
        content.image = UIImage(named: spot.imageName)
        content.imageProperties.maximumSize = CGSize(width: 64, height: 48)
        content.imageProperties.cornerRadius = CornerRadius.tiny
        content.text = spot.name
        content.textProperties.font = UIFont.make(.body, weight: .regular)
        content.textProperties.color = Color.textPrimary
        cell.contentConfiguration = content
        cell.backgroundColor = Color.surface
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let spot = regions[indexPath.section].spots[indexPath.row]
        navigationController?.pushViewController(PhotoComposerVC(container: container, spot: spot, isPlayerFemale: isPlayerFemale), animated: true)
    }
}
