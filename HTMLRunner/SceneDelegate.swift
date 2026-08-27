import UIKit

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(_ scene: UIScene,
               willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }

        let window = UIWindow(windowScene: windowScene)
        let store = AppStore.shared
        store.load()

        if let def = store.defaultApp {
            // 设置了默认打开：冷启动直接进入该 HTML（全屏）
            let runner = HTMLRunnerViewController(app: def)
            runner.onExit = { [weak self] in
                self?.showMain(in: windowScene)
            }
            window.rootViewController = runner
        } else {
            window.rootViewController = Self.mainController()
        }

        window.makeKeyAndVisible()
        self.window = window
    }

    private static func mainController() -> UIViewController {
        UINavigationController(rootViewController: MainViewController())
    }

    private func showMain(in windowScene: UIWindowScene) {
        let newRoot = Self.mainController()
        if let window = window {
            UIView.transition(with: window, duration: 0.25,
                              options: [.transitionCrossDissolve],
                              animations: {
                window.rootViewController = newRoot
            }, completion: nil)
        } else {
            window?.rootViewController = newRoot
        }
    }
}
