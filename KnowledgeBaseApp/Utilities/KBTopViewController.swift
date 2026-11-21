import UIKit

enum KBTopViewController {
    static var current: UIViewController? {
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }),
            let root = scene.windows.first(where: \.isKeyWindow)?
                .rootViewController
        else { return nil }
        return topViewController(from: root)
    }

    private static func topViewController(from root: UIViewController)
        -> UIViewController {
        if let presented = root.presentedViewController {
            return topViewController(from: presented)
        }
        if let nav = root as? UINavigationController,
            let visible = nav.visibleViewController {
            return topViewController(from: visible)
        }
        if let tab = root as? UITabBarController,
            let selected = tab.selectedViewController {
            return topViewController(from: selected)
        }
        return root
    }
}
