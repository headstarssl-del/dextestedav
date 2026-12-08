import UIKit

private extension UIColor {
    func darker() -> UIColor {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        return UIColor(hue: h, saturation: s, brightness: b * 0.72, alpha: a)
    }
}

/// Apps: sites que abrem no navegador do ambiente e atalhos para apps instaladas no iPhone.
final class AppsWindow: DeskWindow {
    override var appName: String { "Apps" }
    private let sc = UIScrollView(), msg = UILabel()
    private var lastW: CGFloat = 0
    private let web: [(String, String, String, UInt32)] = [
        ("Classroom", "https://classroom.google.com", "C", 0x1E8E3E), ("Kahoot!", "https://kahoot.it", "K", 0x46178F),
        ("Google Docs", "https://docs.google.com", "D", 0x4285F4), ("Gmail", "https://mail.google.com", "M", 0xEA4335),
        ("Drive", "https://drive.google.com", "▲", 0x1FA463), ("YouTube", "https://www.youtube.com", "▶", 0xFF0000),
        ("WhatsApp", "https://web.whatsapp.com", "W", 0x25D366), ("Meet", "https://meet.google.com", "M", 0x00897B),
        ("Canva", "https://www.canva.com", "C", 0x00C4CC), ("Office", "https://www.office.com", "O", 0xD83B01),
        ("Wikipédia", "https://pt.wikipedia.org", "W", 0x636466), ("Claude", "https://claude.ai", "C", 0xD97757)]
    private let phone: [(String, String, String, UInt32)] = [
        ("Kahoot!", "kahoot://", "K", 0x46178F), ("Classroom", "googleclassroom://", "C", 0x1E8E3E), ("WhatsApp", "whatsapp://", "W", 0x25D366),
        ("Instagram", "instagram://", "I", 0xE1306C), ("Spotify", "spotify://", "S", 0x1DB954), ("YouTube", "youtube://", "Y", 0xFF0000)]

    init(frame: CGRect) {
        super.init(kind: .apps, frame: frame)
        titleLabel.text = "Apps"
        body.backgroundColor = UIColor(white: 0.1, alpha: 1)
        msg.textColor = .white; msg.font = .systemFont(ofSize: 13, weight: .medium); msg.textAlignment = .center
        msg.backgroundColor = UIColor(white: 0.25, alpha: 0.95); msg.layer.cornerRadius = 12; msg.clipsToBounds = true; msg.alpha = 0
        body.addSubview(sc); body.addSubview(msg)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        sc.frame = body.bounds
        msg.frame = CGRect(x: body.bounds.midX - 160, y: body.bounds.height - 50, width: 320, height: 34)
        if abs(lastW - bounds.width) > 1 { lastW = bounds.width; build() }
    }

    private func flash(_ t: String) {
        msg.text = t; UIView.animate(withDuration: 0.2) { self.msg.alpha = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { UIView.animate(withDuration: 0.3) { self.msg.alpha = 0 } }
    }

    private func header(_ t: String, _ sub: String, _ y: CGFloat) -> CGFloat {
        let l = UILabel(frame: CGRect(x: 20, y: y, width: sc.bounds.width - 40, height: 20)); l.text = t.uppercased()
        l.font = .systemFont(ofSize: 12, weight: .semibold); l.textColor = .secondaryLabel; sc.addSubview(l)
        let s = UILabel(frame: CGRect(x: 20, y: y + 20, width: sc.bounds.width - 40, height: 34)); s.text = sub; s.numberOfLines = 2
        s.font = .systemFont(ofSize: 12); s.textColor = UIColor(white: 1, alpha: 0.45); sc.addSubview(s)
        return y + 62
    }

    private func grid(_ items: [(String, String, String, UInt32)], _ y: CGFloat, _ act: @escaping (String, String) -> Void) -> CGFloat {
        let cols = max(1, Int((sc.bounds.width - 20) / 116))
        for (i, it) in items.enumerated() {
            let t = Tappable(frame: CGRect(x: 20 + CGFloat(i % cols) * 116, y: y + CGFloat(i / cols) * 116, width: 104, height: 104)); t.layer.cornerRadius = 14
            let c = UIColor(hex: it.3)
            let ic = IconView(symbol: "", colors: [c, c.darker()], letter: it.2); ic.isUserInteractionEnabled = false; ic.frame = CGRect(x: 20, y: 4, width: 64, height: 64)
            let l = UILabel(frame: CGRect(x: 0, y: 72, width: 104, height: 28)); l.text = it.0; l.textColor = .white; l.font = .systemFont(ofSize: 12, weight: .medium); l.textAlignment = .center
            t.addSubview(ic); t.addSubview(l); t.onTap = { act(it.0, it.1) }; sc.addSubview(t)
        }
        return y + CGFloat((items.count + cols - 1) / cols) * 116 + 8
    }

    private func build() {
        sc.subviews.forEach { $0.removeFromSuperview() }
        var y: CGFloat = 20
        y = header("Sites e apps web", "Abrem aqui, no ambiente, numa janela do navegador.", y)
        y = grid(web, y) { _, url in if let u = URL(string: url) { Desktop.shared.view?.openURL(u, newWindow: true) } }
        y = header("Apps do iPhone", "Abrem no telemóvel: o iOS não deixa pôr outras apps dentro do Desk, e o ecrã grande fica parado até voltares ao Desk.", y)
        y = grid(phone, y) { [weak self] name, scheme in
            guard let u = URL(string: scheme) else { return }
            if UIApplication.shared.canOpenURL(u) { UIApplication.shared.open(u) } else { self?.flash("\(name) não está instalada no iPhone.") }
        }
        sc.contentSize = CGSize(width: sc.bounds.width, height: y + 40)
    }

    override func scrolled(_ x: CGFloat, _ y: CGFloat) {
        let m = max(0, sc.contentSize.height - sc.bounds.height)
        sc.contentOffset.y = min(max(0, sc.contentOffset.y - y * 30), m)
    }
}
