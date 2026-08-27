import UIKit
import WebKit

/// 全屏 HTML 运行器：无任何自绘 UI，仅三指下滑退出
final class HTMLRunnerViewController: UIViewController {

    let app: HTMLApp
    /// 退出回调（由外部决定是 dismiss 还是切换根视图）
    var onExit: (() -> Void)?

    private var webView: WKWebView!

    init(app: HTMLApp) {
        self.app = app
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .white

        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        webView = WKWebView(frame: .zero, configuration: config)
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.uiDelegate = self
        webView.navigationDelegate = self
        view.addSubview(webView)

        // 全屏：铺满整块屏幕（含刘海/底部，忽略 safe area）
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        webView.scrollView.contentInsetAdjustmentBehavior = .never

        // 禁用网页内长按（文本选择/链接预览等系统菜单），保持纯展示
        for g in webView.scrollView.gestureRecognizers ?? [] {
            if g is UILongPressGestureRecognizer {
                g.isEnabled = false
            }
        }

        // 三指下滑退出
        let swipeDown = UISwipeGestureRecognizer(target: self, action: #selector(threeFingerSwipeDown(_:)))
        swipeDown.direction = .down
        swipeDown.numberOfTouchesRequired = 3
        swipeDown.cancelsTouchesInView = false
        view.addGestureRecognizer(swipeDown)

        // 加载本地 html（允许读取整个应用文件夹，便于引用相对资源）
        let folder = AppStore.shared.appFolderURL(for: app)
        let entry = AppStore.shared.entryURL(for: app)
        webView.loadFileURL(entry, allowingReadAccessTo: folder)
    }

    @objc private func threeFingerSwipeDown(_ gr: UISwipeGestureRecognizer) {
        guard gr.state == .ended else { return }
        onExit?()
    }
}

// MARK: - WKUIDelegate

extension HTMLRunnerViewController: WKUIDelegate {

    /// 网页 target=_blank / window.open 不弹新窗口，直接在当前页打开
    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
        }
        return nil
    }
}

// MARK: - WKNavigationDelegate

extension HTMLRunnerViewController: WKNavigationDelegate {

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        showLoadError(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        showLoadError(error)
    }

    private func showLoadError(_ error: Error) {
        guard let url = AppStore.shared.entryURL(for: app) else { return }
        let msg = "无法加载 \(app.name)\n\n\(url.lastPathComponent)\n\(error.localizedDescription)"
        let alert = UIAlertController(title: "加载失败", message: msg, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "三指下滑返回", style: .default) { [weak self] _ in
            self?.onExit?()
        })
        present(alert, animated: true)
    }
}
