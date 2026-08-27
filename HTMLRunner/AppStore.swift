import UIKit
import UniformTypeIdentifiers

enum AppError: LocalizedError {
    case noEntry
    case copyFailed

    var errorDescription: String? {
        switch self {
        case .noEntry: return "没有找到可用的 html 入口文件"
        case .copyFailed: return "文件复制失败"
        }
    }
}

/// 数据层：管理所有 HTML 应用（文件夹 + 元数据 + 默认打开）
final class AppStore: NSObject {

    static let shared = AppStore()

    private let fm = FileManager.default

    /// 已导入的应用列表
    private(set) var apps: [HTMLApp] = []

    private var docsDir: URL {
        fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    /// 所有 HTML 应用数据存放目录（Documents/HTMLApps）
    var appsDir: URL {
        docsDir.appendingPathComponent("HTMLApps", isDirectory: true)
    }

    // MARK: - 默认打开

    private var defaultKey = "defaultAppId"

    var defaultAppId: String? {
        get { UserDefaults.standard.string(forKey: defaultKey) }
        set { UserDefaults.standard.set(newValue, forKey: defaultKey) }
    }

    var defaultApp: HTMLApp? {
        guard let id = defaultAppId else { return nil }
        return apps.first { $0.id == id }
    }

    // MARK: - 元数据持久化

    private var savedAppsKey = "savedApps"

    func load() {
        if let data = UserDefaults.standard.data(forKey: savedAppsKey),
           let arr = try? JSONDecoder().decode([HTMLApp].self, from: data) {
            apps = arr
        } else {
            apps = []
        }
        // 清理：记录里文件夹已不存在的条目
        let filtered = apps.filter { fm.fileExists(atPath: appFolderURL(for: $0).path) }
        if filtered.count != apps.count {
            apps = filtered
        }
        if let def = defaultAppId, !apps.contains(where: { $0.id == def }) {
            defaultAppId = nil
        }
        save(silent: true)
    }

    func save(silent: Bool = false) {
        if let data = try? JSONEncoder().encode(apps) {
            UserDefaults.standard.set(data, forKey: savedAppsKey)
        }
        if !silent {
            NotificationCenter.default.post(name: .appsDidChange, object: nil)
        }
    }

    // MARK: - URL helpers

    func appFolderURL(for app: HTMLApp) -> URL {
        appsDir.appendingPathComponent(app.id, isDirectory: true)
    }

    func entryURL(for app: HTMLApp) -> URL {
        appFolderURL(for: app).appendingPathComponent(app.entry)
    }

    func iconURL(for app: HTMLApp) -> URL {
        appFolderURL(for: app).appendingPathComponent(app.iconName)
    }

    // MARK: - 导入

    /// 从任意 URL（html 文件或文件夹）导入为一个 HTML 应用
    @discardableResult
    func importItem(at url: URL) throws -> HTMLApp {
        let didAccess = url.startAccessingSecurityScopedResource()
        defer { if didAccess { url.stopAccessingSecurityScopedResource() } }

        try fm.createDirectory(at: appsDir, withIntermediateDirectories: true)
        let id = UUID().uuidString
        let dest = appsDir.appendingPathComponent(id, isDirectory: true)
        try fm.createDirectory(at: dest, withIntermediateDirectories: true)

        var isDir: ObjCBool = false
        _ = fm.fileExists(atPath: url.path, isDirectory: &isDir)

        var entry: String?
        if isDir.boolValue {
            // 文件夹：内容整体拷入
            let contents = try fm.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)
            for item in contents {
                let target = dest.appendingPathComponent(item.lastPathComponent)
                try fm.copyItem(at: item, to: target)
            }
            entry = findEntry(in: dest)
        } else {
            // 单个 html 文件：复制为 index.html
            let ext = url.pathExtension.lowercased()
            let fileName = (ext == "html" || ext == "htm") ? "index.html" : url.lastPathComponent
            try fm.copyItem(at: url, to: dest.appendingPathComponent(fileName))
            entry = fileName
        }

        guard let e = entry else {
            try? fm.removeItem(at: dest)
            throw AppError.noEntry
        }

        let baseName = url.lastPathComponent
        let displayName = isDir.boolValue ? baseName : (baseName as NSString).deletingPathExtension
        let app = HTMLApp(id: id, name: displayName, entry: e, iconName: "icon.png")
        generateDefaultIcon(for: app)
        apps.append(app)
        save()
        return app
    }

    /// 在文件夹里找一个 html 入口：优先 index.html，其次唯一 html，最后第一个 html
    private func findEntry(in dir: URL) -> String? {
        guard let entries = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { return nil }
        let htmls = entries.filter { ["html", "htm"].contains($0.pathExtension.lowercased()) }
        guard !htmls.isEmpty else { return nil }
        if let index = htmls.first(where: { $0.lastPathComponent.lowercased() == "index.html" }) {
            return index.lastPathComponent
        }
        if htmls.count == 1 {
            return htmls[0].lastPathComponent
        }
        return htmls.first?.lastPathComponent
    }

    // MARK: - 扫描 Documents 根目录（文件 App / Finder 拖入的内容）

    /// Documents 根目录和 Inbox 下待导入的 html 文件/文件夹
    func pendingImports() -> [URL] {
        var result: [URL] = []
        let dirs = [docsDir, docsDir.appendingPathComponent("Inbox", isDirectory: true)]
        for dir in dirs where fm.fileExists(atPath: dir.path) {
            guard let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { continue }
            for item in items {
                let name = item.lastPathComponent
                if name == "HTMLApps" { continue }
                var isDir: ObjCBool = false
                fm.fileExists(atPath: item.path, isDirectory: &isDir)
                if isDir.boolValue {
                    if findEntry(in: item) != nil { result.append(item) }
                } else if ["html", "htm"].contains(item.pathExtension.lowercased()) {
                    result.append(item)
                }
            }
        }
        return result
    }

    /// 自动导入扫描到的内容，导入后删除源
    @discardableResult
    func importAllPending() -> [HTMLApp] {
        var imported: [HTMLApp] = []
        for url in pendingImports() {
            do {
                let app = try importItem(at: url)
                imported.append(app)
                try? fm.removeItem(at: url)
            } catch {
                // 单条失败不影响其它
            }
        }
        return imported
    }

    // MARK: - 删除

    func delete(_ app: HTMLApp) {
        try? fm.removeItem(at: appFolderURL(for: app))
        apps.removeAll { $0.id == app.id }
        if defaultAppId == app.id { defaultAppId = nil }
        save()
    }

    // MARK: - 导出

    /// 复制一份到临时目录，供 UIDocumentPickerViewController(forExporting:) 导出
    func exportURL(for app: HTMLApp) -> URL? {
        let src = appFolderURL(for: app)
        let tmp = fm.temporaryDirectory.appendingPathComponent("Export-\(app.id)", isDirectory: true)
        try? fm.removeItem(at: tmp)
        do {
            try fm.copyItem(at: src, to: tmp)
            return tmp
        } catch {
            return nil
        }
    }

    // MARK: - 图标

    /// 生成默认图标（名字首字符 + 按名字取色的背景）
    func generateDefaultIcon(for app: HTMLApp) {
        let size = CGSize(width: 200, height: 200)
        let image = UIGraphicsImageRenderer(size: size).image { ctx in
            let seed = app.name.unicodeScalars.reduce(0) { $0 &+ Int($1.value) }
            let hue = Double(abs(seed) % 360) / 360.0
            let color = UIColor(hue: CGFloat(hue), saturation: 0.55, brightness: 0.82, alpha: 1)
            let path = UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 44)
            color.setFill()
            path.fill()

            let first = String(app.name.prefix(1)).uppercased()
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 88, weight: .bold),
                .foregroundColor: UIColor.white
            ]
            let str = NSAttributedString(string: first, attributes: attrs)
            let strSize = str.size()
            str.draw(at: CGPoint(x: (size.width - strSize.width) / 2,
                                 y: (size.height - strSize.height) / 2))
        }
        try? image.pngData()?.write(to: iconURL(for: app))
    }

    /// 自定义图标：把用户选的图片缩到合理尺寸后保存
    func setIcon(_ image: UIImage, for app: HTMLApp) {
        var img = image
        let maxDim: CGFloat = 512
        let longest = max(image.size.width, image.size.height)
        if longest > maxDim {
            let scale = maxDim / longest
            let newSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            img = UIGraphicsImageRenderer(size: newSize).image { _ in
                image.draw(in: CGRect(origin: .zero, size: newSize))
            }
        }
        let data = img.pngData() ?? img.jpegData(compressionQuality: 0.9)
        if let data = data {
            try? data.write(to: iconURL(for: app))
        }
        save()
    }
}
