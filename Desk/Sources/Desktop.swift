import UIKit
import WebKit

final class DesktopView: UIView {
    enum Focus { case none, address, web }
    private let wallpaper = UIImageView(image: Wallpaper.current)
    private let menuBar = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
    private let appLabel = UILabel(), clock = UILabel()
    private let dock = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterialDark))
    private var icons: [Tappable] = []
    private let cursor = UIImageView(image: UIImage(systemName: "cursorarrow"))
    private var browser: BrowserWindow?
    private var pos = CGPoint.zero
    private var placed = false
    private var focus = Focus.none
    private var timer: Timer?

    override init(frame: CGRect) {
        super.init(frame: frame)
        wallpaper.contentMode = .scaleAspectFill; wallpaper.clipsToBounds = true
        addSubview(wallpaper); addSubview(menuBar); addSubview(dock)
        appLabel.font = .systemFont(ofSize: 14, weight: .bold); appLabel.textColor = .white; appLabel.text = "Desk"
        clock.font = .systemFont(ofSize: 14, weight: .medium); clock.textColor = .white; clock.textAlignment = .right
        menuBar.contentView.addSubview(appLabel); menuBar.contentView.addSubview(clock)
        dock.layer.cornerRadius = 26; dock.layer.cornerCurve = .continuous; dock.clipsToBounds = true
        dock.layer.borderWidth = 0.5; dock.layer.borderColor = UIColor.white.withAlphaComponent(0.25).cgColor
        icons = [makeIcon("safari.fill", .systemBlue) { [weak self] in self?.openBrowser() },
                 makeIcon("photo.fill", .systemPink) { Wallpaper.next() }]
        icons.forEach { dock.contentView.addSubview($0) }
        cursor.tintColor = .white; cursor.isUserInteractionEnabled = false
        cursor.layer.shadowOpacity = 0.5; cursor.layer.shadowRadius = 2; cursor.layer.shadowOffset = .zero
        cursor.frame.size = CGSize(width: 22, height: 22)
        addSubview(cursor)
        NotificationCenter.default.addObserver(forName: .wallpaperChanged, object: nil, queue: .main) { [weak self] _ in
            guard let s = self else { return }
            UIView.transition(with: s.wallpaper, duration: 0.5, options: .transitionCrossDissolve) { s.wallpaper.image = Wallpaper.current }
        }
        tick()
        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in self?.tick() }
    }
    required init?(coder: NSCoder) { fatalError() }

    private func tick() {
        let f = DateFormatter(); f.locale = Locale(identifier: "pt_PT"); f.dateFormat = "EEE d MMM  HH:mm"
        clock.text = f.string(from: Date())
    }

    private func makeIcon(_ symbol: String, _ color: UIColor, _ tap: @escaping () -> Void) -> Tappable {
        let t = Tappable(frame: CGRect(x: 0, y: 0, width: 60, height: 60))
        t.backgroundColor = color; t.layer.cornerRadius = 14; t.layer.cornerCurve = .continuous; t.onTap = tap
        let i = UIImageView(image: UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 28, weight: .medium)))
        i.tintColor = .white; i.contentMode = .center; i.frame = t.bounds
        t.addSubview(i)
        return t
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        wallpaper.frame = bounds
        menuBar.frame = CGRect(x: 0, y: 0, width: bounds.width, height: 30)
        appLabel.frame = CGRect(x: 16, y: 0, width: 300, height: 30)
        clock.frame = CGRect(x: bounds.width - 216, y: 0, width: 200, height: 30)
        let w = CGFloat(icons.count) * 74 + 14
        dock.frame = CGRect(x: (bounds.width - w) / 2, y: bounds.height - 94, width: w, height: 78)
        for (i, ic) in icons.enumerated() { ic.bounds = CGRect(x: 0, y: 0, width: 60, height: 60); ic.center = CGPoint(x: 44 + CGFloat(i) * 74, y: 39) }
        if !placed { placed = true; pos = CGPoint(x: bounds.midX, y: bounds.midY); cursor.frame.origin = pos }
    }

    // MARK: Janela do navegador
    private var normalFrame: CGRect { CGRect(x: bounds.width * 0.12, y: 56, width: bounds.width * 0.76, height: bounds.height - 170) }
    private var zoomFrame: CGRect { CGRect(x: 0, y: 30, width: bounds.width, height: bounds.height - 30) }

    private func openBrowser() {
        guard browser == nil else { return }
        let b = BrowserWindow(frame: normalFrame)
        b.onClose = { [weak self] in self?.browser = nil; self?.focus = .none; self?.appLabel.text = "Desk" }
        b.onAddress = { [weak self] in self?.focus = .address }
        b.onZoom = { [weak self, weak b] in
            guard let s = self, let b = b else { return }
            b.zoomed.toggle()
            UIView.animate(withDuration: 0.4, delay: 0, usingSpringWithDamping: 0.85, initialSpringVelocity: 0) { b.frame = b.zoomed ? s.zoomFrame : s.normalFrame }
        }
        insertSubview(b, belowSubview: cursor)
        browser = b; appLabel.text = "Navegador"
        b.alpha = 0; b.transform = CGAffineTransform(scaleX: 0.9, y: 0.9)
        UIView.animate(withDuration: 0.45, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0) { b.alpha = 1; b.transform = .identity }
        b.load("google.com")
    }

    // MARK: Rato
    func moveCursor(_ dx: CGFloat, _ dy: CGFloat) {
        pos.x = min(max(0, pos.x + dx), bounds.width)
        pos.y = min(max(0, pos.y - dy), bounds.height)   // se o rato andar ao contrário na vertical, troca para + dy
        cursor.frame.origin = pos
        let hov = hit().0
        for ic in icons {
            let s: CGFloat = ic === hov ? 1.18 : 1
            if ic.transform.a != s {
                UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0, options: .allowUserInteraction) { ic.transform = CGAffineTransform(scaleX: s, y: s) }
            }
        }
    }

    private func hit() -> (Tappable?, WKWebView?) {
        var v = hitTest(pos, with: nil)
        while let c = v {
            if let t = c as? Tappable { return (t, nil) }
            if let w = c as? WKWebView { return (nil, w) }
            v = c.superview
        }
        return (nil, nil)
    }

    func click() {
        browser?.stopEditing()
        focus = .none
        let (t, w) = hit()
        if let t { t.onTap?() }
        else if let w {
            focus = .web
            let p = w.convert(pos, from: self)
            w.evaluateJavaScript("(function(x,y){var e=document.elementFromPoint(x,y);if(e){if(e.focus)e.focus();if(e.click)e.click();}})(\(p.x),\(p.y))")
        }
    }

    func scroll(_ x: CGFloat, _ y: CGFloat) {   // se o scroll vier invertido, remove os sinais de menos
        hit().1?.evaluateJavaScript("window.scrollBy(\(-x * 30),\(-y * 30))")
    }

    // MARK: Teclado
    private static func js(_ s: String) -> String {
        let d = (try? JSONSerialization.data(withJSONObject: [s])) ?? Data()
        return String(String(data: d, encoding: .utf8)?.dropFirst().dropLast() ?? "\"\"")
    }
    func type(_ s: String) {
        switch focus {
        case .address: browser?.addressInput(s)
        case .web: browser?.web.evaluateJavaScript("document.execCommand('insertText',false,\(Self.js(s)))")
        case .none: break }
    }
    func backspace() {
        switch focus {
        case .address: browser?.addressDelete()
        case .web: browser?.web.evaluateJavaScript("document.execCommand('delete')")
        case .none: break }
    }
    func enter() {
        switch focus {
        case .address: browser?.addressCommit(); focus = .web
        case .web: browser?.web.evaluateJavaScript("var a=document.activeElement;if(a&&a.tagName!='TEXTAREA'&&a.form){a.form.requestSubmit?a.form.requestSubmit():a.form.submit()}else{document.execCommand('insertParagraph')}")
        case .none: break }
    }
}

final class BrowserWindow: UIView {
    let content = UIView(), bar = UIView(), web: WKWebView
    private let address = Tappable(), addressLabel = UILabel()
    private var lights: [Tappable] = [], navs: [Tappable] = []
    var onClose: (() -> Void)?, onAddress: (() -> Void)?, onZoom: (() -> Void)?
    var zoomed = false
    private var typed = "", editing = false
    private var obs: NSKeyValueObservation?

    override init(frame: CGRect) {
        let cfg = WKWebViewConfiguration(); cfg.defaultWebpagePreferences.preferredContentMode = .desktop
        web = WKWebView(frame: .zero, configuration: cfg)
        super.init(frame: frame)
        overrideUserInterfaceStyle = .dark
        layer.shadowOpacity = 0.45; layer.shadowRadius = 30; layer.shadowOffset = CGSize(width: 0, height: 14)
        content.layer.cornerRadius = 12; content.layer.cornerCurve = .continuous; content.clipsToBounds = true
        content.backgroundColor = .black; bar.backgroundColor = UIColor(white: 0.17, alpha: 1)
        addSubview(content); content.addSubview(bar); content.addSubview(web)
        lights = [UIColor.systemRed, .systemYellow, .systemGreen].map { c in
            let t = Tappable(); t.backgroundColor = c; t.layer.cornerRadius = 6; bar.addSubview(t); return t }
        lights[0].onTap = { [weak self] in self?.close() }
        lights[2].onTap = { [weak self] in self?.onZoom?() }
        navs = [("chevron.left", { [weak self] in self?.web.goBack() }),
                ("chevron.right", { [weak self] in self?.web.goForward() }),
                ("arrow.clockwise", { [weak self] in self?.web.reload() })].map { (sym, act) in
            let t = Tappable(); t.onTap = act
            let i = UIImageView(image: UIImage(systemName: sym, withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold)))
            i.tintColor = .lightGray; i.contentMode = .center; i.frame = CGRect(x: 0, y: 0, width: 28, height: 28)
            t.addSubview(i); bar.addSubview(t); return t }
        address.backgroundColor = UIColor(white: 0.26, alpha: 1); address.layer.cornerRadius = 8; address.layer.cornerCurve = .continuous
        address.onTap = { [weak self] in self?.onAddress?(); self?.editing = true; self?.typed = ""; self?.refresh() }
        addressLabel.font = .systemFont(ofSize: 13); addressLabel.textColor = .white; addressLabel.textAlignment = .center
        address.addSubview(addressLabel); bar.addSubview(address)
        obs = web.observe(\.url) { [weak self] _, _ in self?.refresh() }
        refresh()
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        content.frame = bounds
        bar.frame = CGRect(x: 0, y: 0, width: bounds.width, height: 52)
        web.frame = CGRect(x: 0, y: 52, width: bounds.width, height: bounds.height - 52)
        for (i, l) in lights.enumerated() { l.frame = CGRect(x: 16 + CGFloat(i) * 20, y: 20, width: 12, height: 12) }
        for (i, n) in navs.enumerated() { n.frame = CGRect(x: 90 + CGFloat(i) * 34, y: 12, width: 28, height: 28) }
        address.frame = CGRect(x: 200, y: 11, width: max(100, bounds.width - 216), height: 30)
        addressLabel.frame = address.bounds.insetBy(dx: 10, dy: 0)
    }

    private func refresh() {
        addressLabel.textAlignment = editing ? .left : .center
        addressLabel.text = editing ? typed + "│" : (web.url?.host ?? "Pesquisar ou escrever endereço")
    }
    func addressInput(_ s: String) { typed += s; refresh() }
    func addressDelete() { _ = typed.popLast(); refresh() }
    func addressCommit() { editing = false; load(typed); refresh() }
    func stopEditing() { if editing { editing = false; refresh() } }

    func load(_ s: String) {
        let t = s.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return }
        var u: URL?
        if t.contains(".") && !t.contains(" ") { u = URL(string: t.hasPrefix("http") ? t : "https://" + t) }
        if u == nil { u = URL(string: "https://www.google.com/search?q=" + (t.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")) }
        if let u { web.load(URLRequest(url: u)) }
    }

    func close() {
        UIView.animate(withDuration: 0.2, animations: { self.alpha = 0; self.transform = CGAffineTransform(scaleX: 0.92, y: 0.92) }) { _ in self.removeFromSuperview() }
        onClose?()
    }
}
