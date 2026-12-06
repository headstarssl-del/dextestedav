import UIKit
import GameController

extension Notification.Name {
    static let wallpaperChanged = Notification.Name("wallpaperChanged")
    static let displayChanged = Notification.Name("displayChanged")
    static let filesChanged = Notification.Name("filesChanged")
    static let refocusKeys = Notification.Name("refocusKeys")
}

@main final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ a: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        Input.start(); return true
    }
}

final class PhoneSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ s: UIScene, willConnectTo: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let ws = s as? UIWindowScene else { return }
        window = UIWindow(windowScene: ws)
        window?.rootViewController = PhoneViewController()
        window?.makeKeyAndVisible()
    }
}

final class ExternalSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ s: UIScene, willConnectTo: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let ws = s as? UIWindowScene else { return }
        let w = UIWindow(windowScene: ws)
        w.frame = ws.coordinateSpace.bounds
        let vc = UIViewController()
        let d = DesktopView(frame: w.bounds)
        d.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        vc.view = d
        w.rootViewController = vc
        w.isHidden = false
        window = w
        Desktop.shared.view = d
    }
    func sceneDidDisconnect(_ scene: UIScene) { Desktop.shared.view = nil; window = nil }
}

final class Desktop {
    static let shared = Desktop()
    var importFiles: (() -> Void)?
    weak var view: DesktopView? { didSet { NotificationCenter.default.post(name: .displayChanged, object: nil) } }
}

class Tappable: UIView { var onTap: (() -> Void)? }

enum Input {
    static var lastGC = Date.distantPast
    static var gcActive: Bool { Date().timeIntervalSince(lastGC) < 1 }
    static func start() {
        NotificationCenter.default.addObserver(forName: .GCMouseDidConnect, object: nil, queue: .main) { n in
            if let m = n.object as? GCMouse { attach(m) }
        }
        GCMouse.mice().forEach(attach)
    }
    static func attach(_ m: GCMouse) {
        guard let i = m.mouseInput else { return }
        i.mouseMovedHandler = { _, dx, dy in Input.lastGC = Date(); Desktop.shared.view?.moveCursor(CGFloat(dx) * 1.6, CGFloat(dy) * 1.6) }
        i.leftButton.pressedChangedHandler = { _, _, p in Input.lastGC = Date(); if p { Desktop.shared.view?.mouseDown() } else { Desktop.shared.view?.mouseUp() } }
        i.scroll.valueChangedHandler = { _, x, y in Input.lastGC = Date(); Desktop.shared.view?.scroll(-CGFloat(x), -CGFloat(y)) }
    }
}

enum Wallpaper {
    static let presets: [(String, [UIColor])] = [
        ("Aurora", [.systemIndigo, .systemPurple, .systemPink]),
        ("Oceano", [.systemTeal, .systemBlue, .systemIndigo]),
        ("Pôr do sol", [.systemYellow, .systemOrange, .systemPink]),
        ("Grafite", [.darkGray, .black])]
    static var fileURL: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("wallpaper.jpg") }
    static var index: Int { UserDefaults.standard.integer(forKey: "wp") % presets.count }
    static var current: UIImage {
        if let d = try? Data(contentsOf: fileURL), let i = UIImage(data: d) { return i }
        return gradient(presets[index].1)
    }
    static func gradient(_ colors: [UIColor]) -> UIImage {
        let size = CGSize(width: 1920, height: 1080)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors.map { $0.cgColor } as CFArray, locations: nil)!
            ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
        }
    }
    static func choose(_ i: Int) {
        try? FileManager.default.removeItem(at: fileURL)
        UserDefaults.standard.set(i, forKey: "wp")
        NotificationCenter.default.post(name: .wallpaperChanged, object: nil)
    }
    static func next() { choose((index + 1) % presets.count) }
    static func set(_ image: UIImage) {
        try? image.jpegData(compressionQuality: 0.9)?.write(to: fileURL)
        NotificationCenter.default.post(name: .wallpaperChanged, object: nil)
    }
}
