import UIKit

enum StarDateChoice {
    case earned(on: Date?)
    case removed
}

final class StarDateVC: UIViewController {
    fileprivate let star: SaveFileProgress.Item
    fileprivate let onChoose: (StarDateChoice) -> Void
    fileprivate let datePicker = UIDatePicker()

    init(star: SaveFileProgress.Item, onChoose: @escaping (StarDateChoice) -> Void) {
        self.star = star
        self.onChoose = onChoose
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    static func makeNavigationController(star: SaveFileProgress.Item, onChoose: @escaping (StarDateChoice) -> Void) -> UINavigationController {
        let navigationController = UINavigationController(rootViewController: StarDateVC(star: star, onChoose: onChoose))
        navigationController.overrideUserInterfaceStyle = .dark
        return navigationController
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Star Earned"
        view.backgroundColor = Color.background
        navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .cancel, target: self, action: #selector(cancelPressed))
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .save, target: self, action: #selector(savePressed))
        navigationController?.navigationBar.tintColor = Color.accent

        let titleLabel = UILabel(style: .title3, weight: .semibold, color: Color.textPrimary)
        titleLabel.text = star.title
        titleLabel.numberOfLines = 0

        datePicker.datePickerMode = .date
        datePicker.preferredDatePickerStyle = .inline
        datePicker.maximumDate = Date()
        datePicker.date = min(star.completedDate ?? Date(), Date())
        datePicker.tintColor = Color.accent

        let withoutDateButton = UIButton.make(.secondary, title: "Save Without Date", symbolName: "calendar.badge.minus")
        withoutDateButton.addTarget(self, action: #selector(withoutDatePressed), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [titleLabel, datePicker, withoutDateButton])
        stack.axis = .vertical
        stack.spacing = Spacing.medium
        if star.isCompleted {
            let removeButton = UIButton.make(.destructive, title: "Remove Star", symbolName: "star.slash")
            removeButton.addTarget(self, action: #selector(removePressed), for: .touchUpInside)
            stack.addArrangedSubview(removeButton)
        }

        let scrollView = UIScrollView()
        scrollView.alwaysBounceVertical = true
        view.addAutoLayoutSubviews(scrollView)
        scrollView.addAutoLayoutSubviews(stack)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: Spacing.medium),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -Spacing.screenMargin),
            stack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: Spacing.screenMargin),
            stack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -Spacing.screenMargin)
        ])
    }

    fileprivate func choose(_ choice: StarDateChoice) {
        onChoose(choice)
        dismiss(animated: true)
    }

    @objc fileprivate func cancelPressed() {
        dismiss(animated: true)
    }

    @objc fileprivate func savePressed() {
        choose(.earned(on: datePicker.date))
    }

    @objc fileprivate func withoutDatePressed() {
        choose(.earned(on: nil))
    }

    @objc fileprivate func removePressed() {
        choose(.removed)
    }
}
