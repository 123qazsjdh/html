import Foundation

/// 一个 HTML 应用 = 一个文件夹（HTML/资源/图标）+ 入口 html 文件
struct HTMLApp: Codable, Equatable {
    /// 文件夹名（唯一标识）
    var id: String
    /// 显示名
    var name: String
    /// 入口 html 文件名，如 index.html
    var entry: String
    /// 图标文件名，如 icon.png
    var iconName: String
}

extension Notification.Name {
    static let appsDidChange = Notification.Name("appsDidChange")
}
