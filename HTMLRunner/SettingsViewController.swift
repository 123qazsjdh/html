import UIKit
import PhotosUI
import UniformTypeIdentifiers

/// 设置页：导入 / 管理存档（导出、删除、设为默认打开）/ 更改图标
final class SettingsViewController: UITableViewController {

    private let store = AppStore.shared
    private var currentIconTarget: HTMLApp?

    private enum Section: Int, CaseIterable {
        case actions
        case apps
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "设置"
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        NotificationCenter.default.addObserver(self, selector: #selector(reload),
                                               name: .appsDidChange, object: nil)
    }

    @objc private func reload() {
        tableView.reloadData()
    }

    // MARK: - DataSource

    override func numberOfSections(in tableView: UITableView) -> Int {
        Section.allCases.count
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section)! {
        case .actions: return 1
        case .apps: return store.apps.count
        }
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section(rawValue: section)! {
        case .actions: return "操作"
        case .apps: return store.apps.isEmpty ? nil : "HTML 应用存档"
        }
    }

    override func tableView(_ tableView: UITableView,
                            titleForFooterInSection section: Int) -> String? {
        switch Section(rawValue: section)! {
        case .actions:
            return "从文件 App 导入 html 文件或整个文件夹；" +
                   "也可用电脑（文件 App/Finder）把 html 拖进本 App 的 Documents。\n" +
                   "设为默认后，下次启动直接打开该 HTML，仅三指下滑可退出。"
        case .apps:
            return store.apps.isEmpty ? "还没有任何存档，先导入一个吧" : nil
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: "cell")

        switch Section(rawValue: indexPath.section)! {
        case .actions:
            cell.textLabel?.text = "导入 HTML…"
            cell.accessoryType = .disclosureIndicator
        case .apps:
            let app = store.apps[indexPath.row]
            cell.textLabel?.text = app.name
            cell.imageView?.image = UIImage(contentsOfFile: store.iconURL(for: app).path)
            cell.imageView?.layer.cornerRadius = 10
            cell.imageView?.clipsToBounds = true
            let isDefault = store.defaultAppId == app.id
            cell.detailTextLabel?.text = isDefault ? "默认打开 · 点按管理" : "点按管理"
            cell.textLabel?.textColor = isDefault ? .systemBlue : .label
        }
        return cell
    }

    // MARK: - Delegate

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch Section(rawValue: indexPath.section)! {
        case .actions:
            let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder, .html, .item],
                                                        asCopy: true)
            picker.delegate = self
            picker.allowsMultipleSelection = true
            present(picker, animated: true)
        case .apps:
            let app = store.apps[indexPath.row]
            showMenu(for: app, at: indexPath)
        }
    }

    // MARK: - 操作菜单

    private func showMenu(for app: HTMLApp, at indexPath: IndexPath) {
        let alert = UIAlertController(title: app.name, message: nil, preferredStyle: .actionSheet)

        let isDefault = store.defaultAppId == app.id
        alert.addAction(UIAlertAction(
            title: isDefault ? "取消默认打开" : "设为默认打开（启动直接进入）",
            style: .default) { [weak self] _ in
            self?.store.defaultAppId = isDefault ? nil : app.id
            self?.store.save()
        })

        alert.addAction(UIAlertAction(title: "更改图标", style: .default) { [weak self] _ in
            self?.pickIcon(for: app)
        })

        alert.addAction(UIAlertAction(title: "导出存档", style: .default) { [weak self] _ in
            self?.export(app)
        })

        alert.addAction(UIAlertAction(title: "删除（连同存档数据）", style: .destructive) { [weak self] _ in
            self?.confirmDelete(app)
        })

        alert.addAction(UIAlertAction(title: "取消", style: .cancel))

        if let pop = alert.popoverPresentationController {
            pop.sourceView = tableView
            pop.sourceRect = tableView.rectForRow(at: indexPath)
        }
        present(alert, animated: true)
    }

    private func export(_ app: HTMLApp) {
        guard let url = store.exportURL(for: app) else { return }
        let picker = UIDocumentPickerViewController(forExporting: [url])
        picker.delegate = self
        present(picker, animated: true)
    }

    private func confirmDelete(_ app: HTMLApp) {
        let alert = UIAlertController(title: "删除 \(app.name)",
                                      message: "将删除该应用的存档数据（HTML、图标），不可恢复。",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "删除", style: .destructive) { [weak self] _ in
            self?.store.delete(app)
        })
        present(alert, animated: true)
    }

    private func pickIcon(for app: HTMLApp) {
        var config = PHPickerConfiguration()
        config.filter = .images
        config.selectionLimit = 1
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = self
        currentIconTarget = app
        present(picker, animated: true)
    }
}

// MARK: - Delegates

extension SettingsViewController: UIDocumentPickerDelegate {
    func documentPicker(_ controller: UIDocumentPickerViewController,
                        didPickDocumentsAt urls: [URL]) {
        for url in urls {
            try? store.importItem(at: url)
        }
        reload()
    }
}

extension SettingsViewController: PHPickerViewControllerDelegate {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard let result = results.first, let target = currentIconTarget else { return }
        result.itemProvider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
            DispatchQueue.main.async {
                if let image = object as? UIImage {
                    self?.store.setIcon(image, for: target)
                }
            }
        }
        currentIconTarget = nil
    }
}
