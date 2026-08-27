import UIKit
import PhotosUI
import UniformTypeIdentifiers

/// 主界面：一行四个的 HTML 应用网格
final class MainViewController: UIViewController {

    private let store = AppStore.shared
    private var collectionView: UICollectionView!
    private var emptyLabel: UILabel!
    private var currentIconTarget: HTMLApp?

    override func viewDidLoad() {
        super.viewDidLoad()
        store.load()
        title = "HTML 启动器"
        view.backgroundColor = .systemBackground

        navigationItem.rightBarButtonItems = [
            UIBarButtonItem(image: UIImage(systemName: "gearshape"),
                            style: .plain, target: self, action: #selector(openSettings)),
            UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(addTapped))
        ]

        setupCollectionView()
        setupEmptyLabel()
        reload()

        NotificationCenter.default.addObserver(self, selector: #selector(reload),
                                               name: .appsDidChange, object: nil)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // 自动导入通过文件 App / Finder 拖进沙盒的内容
        let imported = store.importAllPending()
        if !imported.isEmpty { reload() }
    }

    // MARK: - UI

    private func setupCollectionView() {
        let layout = UICollectionViewFlowLayout()
        let spacing: CGFloat = 14
        layout.minimumInteritemSpacing = spacing
        layout.minimumLineSpacing = spacing
        layout.sectionInset = UIEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        layout.itemSize = Self.cellSize(spacing: spacing)

        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.backgroundColor = .systemBackground
        collectionView.register(AppCell.self, forCellWithReuseIdentifier: AppCell.reuseID)
        view.addSubview(collectionView)

        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        // 长按弹出操作菜单
        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(longPress(_:)))
        collectionView.addGestureRecognizer(longPress)
    }

    private func setupEmptyLabel() {
        emptyLabel = UILabel()
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.text = "还没有 HTML 应用\n\n点右上角 + 从文件导入\n或把 html/文件夹拖进本 App 的 Documents"
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.textColor = .secondaryLabel
        emptyLabel.font = .systemFont(ofSize: 15)
        view.addSubview(emptyLabel)
        NSLayoutConstraint.activate([
            emptyLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            emptyLabel.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 40),
            emptyLabel.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -40)
        ])
    }

    /// 一行四个
    static func cellSize(spacing: CGFloat) -> CGSize {
        let cols: CGFloat = 4
        let width = (UIScreen.main.bounds.width - 16 * 2 - spacing * (cols - 1)) / cols
        return CGSize(width: width, height: width + 38)
    }

    @objc private func reload() {
        collectionView?.reloadData()
        emptyLabel?.isHidden = !store.apps.isEmpty
    }

    // MARK: - Actions

    @objc private func openSettings() {
        navigationController?.pushViewController(SettingsViewController(), animated: true)
    }

    @objc private func addTapped() {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder, .html, .item],
                                                    asCopy: true)
        picker.delegate = self
        picker.allowsMultipleSelection = true
        present(picker, animated: true)
    }

    @objc private func longPress(_ gr: UILongPressGestureRecognizer) {
        guard gr.state == .began else { return }
        let point = gr.location(in: collectionView)
        guard let ip = collectionView.indexPathForItem(at: point),
              store.apps.indices.contains(ip.item) else { return }
        let app = store.apps[ip.item]
        let rect = collectionView.layoutAttributesForItem(at: ip)?.frame ?? .zero
        showMenu(for: app, sourceRect: rect)
    }

    /// 长按/设置页共用的操作菜单
    private func showMenu(for app: HTMLApp, sourceRect: CGRect) {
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
            pop.sourceView = collectionView
            pop.sourceRect = sourceRect
        }
        present(alert, animated: true)
    }

    private func export(_ app: HTMLApp) {
        guard let url = store.exportURL(for: app) else {
            let a = UIAlertController(title: "导出失败", message: nil, preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "好", style: .default))
            present(a, animated: true)
            return
        }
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

    /// 打开 HTML 应用（全屏）
    private func presentRunner(for app: HTMLApp) {
        let runner = HTMLRunnerViewController(app: app)
        runner.onExit = { [weak self] in
            self?.dismiss(animated: true, completion: nil)
        }
        present(runner, animated: true)
    }
}

// MARK: - UICollectionViewDataSource / Delegate

extension MainViewController: UICollectionViewDataSource, UICollectionViewDelegate {

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        store.apps.count
    }

    func collectionView(_ collectionView: UICollectionView,
                        cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: AppCell.reuseID,
                                                      for: indexPath) as! AppCell
        let app = store.apps[indexPath.item]
        cell.configure(with: app, isDefault: store.defaultAppId == app.id)
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        collectionView.deselectItem(at: indexPath, animated: true)
        let app = store.apps[indexPath.item]
        presentRunner(for: app)
    }
}

// MARK: - UIDocumentPickerDelegate

extension MainViewController: UIDocumentPickerDelegate {

    func documentPicker(_ controller: UIDocumentPickerViewController,
                        didPickDocumentsAt urls: [URL]) {
        for url in urls {
            try? store.importItem(at: url)
        }
        reload()
    }
}

// MARK: - PHPickerViewControllerDelegate

extension MainViewController: PHPickerViewControllerDelegate {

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
