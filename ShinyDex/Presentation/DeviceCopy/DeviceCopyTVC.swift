import UIKit

final class DeviceCopyTVC: UITableViewController {
    fileprivate let container: AppContainer
    fileprivate let popupHandler = PopupHandler()
    fileprivate var devices = [NearbyDevice]()
    fileprivate var downloadingDeviceId: String?

    init(container: AppContainer) {
        self.container = container
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Copy From Device"
        navigationItem.largeTitleDisplayMode = .never
        tableView.backgroundColor = Color.background
        tableView.separatorColor = Color.separator
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        container.startFindingNearbyDevices.handle(StartFindingNearbyDevicesCommand { [weak self] in
            self?.reloadDevices()
        })
        reloadDevices()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        container.stopFindingNearbyDevices.handle(StopFindingNearbyDevicesCommand())
    }

    fileprivate func reloadDevices() {
        devices = container.getNearbyDevices.handle(GetNearbyDevicesQuery())
        tableView.reloadData()
    }

    // MARK: Copying

    fileprivate func download(from device: NearbyDevice) {
        guard downloadingDeviceId == nil else { return }
        downloadingDeviceId = device.id
        tableView.reloadData()
        container.previewCopyFromDevice.handle(PreviewCopyFromDeviceCommand(device: device) { [weak self] result in
            guard let self = self else { return }
            self.downloadingDeviceId = nil
            self.tableView.reloadData()
            switch result {
            case .success(let preview):
                self.confirmCopy(of: preview)
            case .failure(BackupFileError.newerFormat):
                self.presentError(title: "Update ShinyDex first", message: "\(device.name) has a newer version of ShinyDex. Update this app to copy its data.")
            case .failure:
                self.presentError(title: "Couldn't copy data", message: "Make sure ShinyDex is open on \(device.name) and both are on the same Wi-Fi. Nothing was changed.")
            }
        })
    }

    fileprivate func confirmCopy(of preview: DeviceCopyPreview) {
        presentDestructiveConfirmation(title: "Copy data from \(preview.deviceName)?",
                                       message: DeviceCopyTVC.makeConfirmationMessage(for: preview),
                                       destructiveTitle: "Replace All Data") { [weak self] in
            self?.copy(preview)
        }
    }

    fileprivate func copy(_ preview: DeviceCopyPreview) {
        do {
            try container.copyDataFromDevice.handle(CopyDataFromDeviceCommand(deviceName: preview.deviceName, data: preview.data))
            container.coreDataStack.saveIfNeeded()
            Haptics.playSuccess()
            popupHandler.showPopup(text: "Copied data from \(preview.deviceName).")
            tableView.reloadData()
        }
        catch {
            presentError(title: "Couldn't copy data", message: "Your current data has been kept unchanged.")
        }
    }

    fileprivate func presentError(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        alert.view.tintColor = Color.accent
        present(alert, animated: true)
    }

    fileprivate static func makeConfirmationMessage(for preview: DeviceCopyPreview) -> String {
        let summary = preview.summary
        let contents = [
            makeCountText(summary.catchCount, singular: "shiny", plural: "shinies"),
            makeCountText(summary.huntCount, singular: "hunt", plural: "hunts"),
            makeCountText(summary.journeyCount, singular: "journey", plural: "journeys")
        ].joined(separator: ", ")
        let replacement = "\(preview.deviceName) has \(contents). All data on this device will be replaced with it."
        guard preview.losesData else { return replacement }
        let lost = [
            preview.lostCatchCount > 0 ? makeCountText(preview.lostCatchCount, singular: "shiny", plural: "shinies") : nil,
            preview.lostEncounterCount > 0 ? makeCountText(preview.lostEncounterCount, singular: "encounter", plural: "encounters") : nil
        ].compactMap { $0 }.joined(separator: " and ")
        return "\(replacement)\n\nThis device has \(lost) that \(preview.deviceName) doesn't have. They will be lost."
    }

    fileprivate static func makeCountText(_ count: Int, singular: String, plural: String) -> String {
        return "\(count.grouped) \(count == 1 ? singular : plural)"
    }

    fileprivate func makeStatusFooter() -> String {
        let status = container.getDeviceCopyStatus.handle(GetDeviceCopyStatusQuery())
        let instructions = "Open ShinyDex on your other device on the same Wi-Fi. Copying replaces everything on this device, so copy to the device you'll use next."
        guard let name = status.lastCopyDeviceName, let date = status.lastCopyDate else {
            return "\(instructions)\n\nNo data has been copied to this device yet."
        }
        let formattedDate = DateFormatter.localizedString(from: date, dateStyle: .medium, timeStyle: .short)
        return "\(instructions)\n\nLast copied from \(name) on \(formattedDate)."
    }

    // MARK: Table view

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return max(devices.count, 1)
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        return SectionHeaderView.make(for: tableView, title: "Nearby devices")
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        return makeStatusFooter()
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.backgroundColor = Color.surface
        cell.textLabel?.font = UIFont.make(.body)
        cell.detailTextLabel?.font = UIFont.make(.footnote)
        cell.detailTextLabel?.textColor = Color.textTertiary
        cell.detailTextLabel?.numberOfLines = 0
        guard indexPath.row < devices.count else {
            cell.textLabel?.text = "Looking for devices…"
            cell.textLabel?.textColor = Color.textTertiary
            cell.selectionStyle = .none
            cell.accessoryView = makeSpinner()
            return cell
        }
        let device = devices[indexPath.row]
        cell.textLabel?.text = device.name
        cell.textLabel?.textColor = Color.textPrimary
        cell.imageView?.image = UIImage.makeSymbol("laptopcomputer.and.iphone", pointSize: 18, weight: .medium)
        cell.imageView?.tintColor = Color.accent
        if device.id == downloadingDeviceId {
            cell.detailTextLabel?.text = "Getting data…"
            cell.accessoryView = makeSpinner()
        }
        else {
            cell.detailTextLabel?.text = "Copy its data to this device"
            cell.accessoryType = .disclosureIndicator
        }
        return cell
    }

    fileprivate func makeSpinner() -> UIActivityIndicatorView {
        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.color = Color.textTertiary
        spinner.startAnimating()
        return spinner
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard indexPath.row < devices.count else { return }
        download(from: devices[indexPath.row])
    }
}
