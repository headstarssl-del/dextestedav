import UIKit

final class IconView: Tappable {
    private let g = CAGradientLayer(), glyph = UIImageView()
    init(symbol: String, colors: [UIColor]) {
        super.init(frame: CGRect(x: 0, y: 0, width: 60, height: 60))
        g.colors = colors.map { $0.cgColor }; g.startPoint = CGPoint(x: 0.5, y: 0); g.endPoint = CGPoint(x: 0.5, y: 1)
        layer.insertSublayer(g, at: 0); layer.cornerRadius = 14; layer.cornerCurve = .continuous; clipsToBounds = true
        layer.borderWidth = 0.5; layer.borderColor = UIColor.white.withAlphaComponent(0.3).cgColor
        glyph.image = UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 28, weight: .medium))
        glyph.tintColor = .white; glyph.contentMode = .center; addSubview(glyph)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layoutSubviews() { super.layoutSubviews(); g.frame = bounds; glyph.frame = bounds }
}

final class DesktopView: UIView {
    private struct DockItem { let kind: Kind?; let icon: IconView; let dot: UIView }
    private let wallpaper = UIImageView(image: Wallpaper.current)
    private let snapView = UIView()
    private let menuBar = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
    private let appLabel = UILabel(), clock = UILabel()
    private let dock = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterialDark))
    private let cursor = UIImageView(image: UIImage(systemName: "cursorarrow"))
    private var dockItems: [DockItem] = []
    private var windows: [DeskWindow] = []
    private var active: DeskWindow?
    private var drag: DeskWindow?, dragOff = CGPoint.zero, snapTarget: CGRect?
    private var pos = CGPoint.zero, placed = false
    private var timer: Timer?

    override init(frame: CGRect) {
        super.init(frame: frame)
        wallpaper.contentMode = .scaleAspectFill; wallpaper.clipsToBounds = true
        snapView.backgroundColor = UIColor.white.withAlphaComponent(0.16); snapView.alpha = 0
        snapView.layer.cornerRadius = 14; snapView.layer.cornerCurve = .continuous
        snapView.layer.borderWidth = 1; snapView.layer.borderColor = UIColor.white.withAlphaComponent(0.4).cgColor
        [wallpaper, snapView, menuBar, dock].forEach { addSubview($0) }
        appLabel.font = .systemFont(ofSize: 14, weight: .bold); appLabel.textColor = .white
        clock.font = .systemFont(ofSize: 14, weight: .medium); clock.textColor = .white; clock.textAlignment = .right
        menuBar.contentView.addSubview(appLabel); menuBar.contentView.addSubview(clock)
        dock.layer.cornerRadius = 28; dock.layer.cornerCurve = .continuous; dock.clipsToBounds = true
        dock.layer.borderWidth = 0.5; dock.layer.borderColor = UIColor.white.withAlphaComponent(0.25).cgColor
        addItem(.browser, "safari.fill", [.systemTeal, .systemBlue]) { [weak self] in self?.dockTap(.browser) }
        addItem(.files, "folder.fill", [.systemCyan, .systemIndigo]) { [weak self] in self?.dockTap(.files) }
        addItem(nil, "photo.fill", [.systemOrange, .systemPink]) { Wallpaper.next() }
        cursor.tintColor = .white; cursor.isUserInteractionEnabled = false
        cursor.layer.shadowOpacity = 0.6; cursor.layer.shadowRadius = 2; cursor.layer.shadowOffset = .zero
        cursor.frame.size = CGSize(width: 22, height: 22); addSubview(cursor)
        NotificationCenter.default.addObserver(forName: .wallpaperChanged, object: nil, queue: .main) { [weak self] _ in
            guard let s = self else { return }
            UIView.transition(with: s.wallpaper, duration: 0.5, options: .transitionCrossDissolve) { s.wallpaper.image = Wallpaper.current }
        }
        tick(); updateChrome()
        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in self?.tick() }
    }
    required init?(coder: NSCoder) { fatalError() }

    private func tick() {
        let f = DateFormatter(); f.locale = Locale(identifier: "pt_PT"); f.dateFormat = "EEE d MMM  HH:mm"
        clock.text = f.string(from: Date())
    }

    private func addItem(_ k: Kind?, _ sym: String, _ cols: [UIColor], _ act: @escaping () -> Void) {
        let ic = IconView(symbol: sym, colors: cols); ic.onTap = act
        let dot = UIView(frame: CGRect(x: 0, y: 0, width: 5, height: 5)); dot.backgroundColor = UIColor(white: 1, alpha: 0.85); dot.layer.cornerRadius = 2.5; dot.isHidden = true
        dock.contentView.addSubview(ic); dock.contentView.addSubview(dot)
        dockItems.append(DockItem(kind: k, icon: ic, dot: dot))
    }

    private var usable: CGRect { CGRect(x: 0, y: 30, width: bounds.width, height: bounds.height - 30) }

    override func layoutSubviews() {
        super.layoutSubviews()
        wallpaper.frame = bounds
        menuBar.frame = CGRect(x: 0, y: 0, width: bounds.width, height: 30)
        appLabel.frame = CGRect(x: 16, y: 0, width: 300, height: 30)
        clock.frame = CGRect(x: bounds.width - 216, y: 0, width: 200, height: 30)
        let w = CGFloat(dockItems.count) * 74 + 14
        dock.frame = CGRect(x: (bounds.width - w) / 2, y: bounds.height - 104, width: w, height: 90)
        for (i, it) in dockItems.enumerated() {
            let cx = 44 + CGFloat(i) * 74
            it.icon.bounds = CGRect(x: 0, y: 0, width: 60, height: 60); it.icon.center = CGPoint(x: cx, y: 40)
            it.dot.center = CGPoint(x: cx, y: 79)
        }
        if !placed { placed = true; pos = CGPoint(x: bounds.midX, y: bounds.midY); cursor.frame.origin = pos }
    }

    // MARK: Janelas
    private func updateChrome() {
        appLabel.text = active?.appName ?? "Desk"
        for it in dockItems { it.dot.isHidden = it.kind == nil || !windows.contains { $0.kind == it.kind } }
    }

    private func dockTap(_ kind: Kind) {
        let ws = windows.filter { $0.kind == kind }
        if ws.isEmpty { open(kind) }
        else if let m = ws.first(where: { $0.minimized }), ws.allSatisfy({ $0.minimized }) { restore(m); activate(m) }
        else if let w = ws.last { activate(w) }
    }

    private func open(_ kind: Kind, file: URL? = nil) {
        let n = CGFloat(windows.count % 5)
        let f = CGRect(x: bounds.width * 0.1 + n * 32, y: 56 + n * 32, width: bounds.width * 0.72, height: bounds.height - 200)
        let w: DeskWindow
        switch kind {
        case .browser:
            let b = BrowserWindow(frame: f); if let file { b.loadFile(file) } else { b.load("google.com") }; w = b
        case .files:
            let fw = FilesWindow(frame: f); fw.onOpen = { [weak self] u in self?.openFile(u) }; w = fw
        }
        w.onClose = { [weak self, weak w] in if let w { self?.close(w) } }
        w.onMinimize = { [weak self, weak w] in if let w { self?.minimize(w) } }
        w.onZoom = { [weak self, weak w] in if let w { self?.toggleZoom(w) } }
        windows.append(w); insertSubview(w, belowSubview: menuBar)
        w.alpha = 0; w.transform = CGAffineTransform(scaleX: 0.9, y: 0.9)
        UIView.animate(withDuration: 0.45, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0) { w.alpha = 1; w.transform = .identity }
        activate(w)
    }

    private func openFile(_ u: URL) {
        if let b = windows.first(where: { $0.kind == .browser }) as? BrowserWindow {
            b.loadFile(u); if b.minimized { restore(b) }; activate(b)
        } else { open(.browser, file: u) }
    }

    private func activate(_ w: DeskWindow) { active = w; insertSubview(w, belowSubview: menuBar); updateChrome() }

    private func close(_ w: DeskWindow) {
        windows.removeAll { $0 === w }
        if active === w { active = windows.last { !$0.minimized } }
        updateChrome()
        UIView.animate(withDuration: 0.2, animations: { w.alpha = 0; w.transform = CGAffineTransform(scaleX: 0.92, y: 0.92) }) { _ in w.removeFromSuperview() }
    }

    private func minimize(_ w: DeskWindow) {
        guard let it = dockItems.first(where: { $0.kind == w.kind }) else { return }
        let c = dock.convert(it.icon.center, to: self)
        w.minimized = true
        if active === w { active = windows.last { !$0.minimized && $0 !== w } }
        updateChrome()
        UIView.animate(withDuration: 0.4, delay: 0, options: .curveEaseIn, animations: {
            w.transform = CGAffineTransform(translationX: c.x - w.center.x, y: c.y - w.center.y).scaledBy(x: 0.1, y: 0.1); w.alpha = 0
        }) { _ in w.isHidden = true }
    }

    private func restore(_ w: DeskWindow) {
        w.minimized = false; w.isHidden = false
        UIView.animate(withDuration: 0.45, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0) { w.transform = .identity; w.alpha = 1 }
    }

    private func toggleZoom(_ w: DeskWindow) {
        let target: CGRect
        if w.snapped, let r = w.restoreFrame { target = r; w.snapped = false }
        else { w.restoreFrame = w.frame; target = usable; w.snapped = true }
        UIView.animate(withDuration: 0.4, delay: 0, usingSpringWithDamping: 0.85, initialSpringVelocity: 0) { w.frame = target }
    }

    // MARK: Encaixe nos cantos e nas metades
    private func snapRect(_ p: CGPoint) -> CGRect? {
        let u = usable, t: CGFloat = 26, hw = u.width / 2, hh = u.height / 2
        let l = p.x < t, r = p.x > bounds.width - t, tp = p.y < 30 + t, bt = p.y > bounds.height - t
        if l && tp { return CGRect(x: 0, y: u.minY, width: hw, height: hh) }
        if r && tp { return CGRect(x: hw, y: u.minY, width: hw, height: hh) }
        if l && bt { return CGRect(x: 0, y: u.minY + hh, width: hw, height: hh) }
        if r && bt { return CGRect(x: hw, y: u.minY + hh, width: hw, height: hh) }
        if tp { return u }
        if l { return CGRect(x: 0, y: u.minY, width: hw, height: u.height) }
        if r { return CGRect(x: hw, y: u.minY, width: hw, height: u.height) }
        return nil
    }

    private func startDrag(_ w: DeskWindow) {
        if w.snapped, let r = w.restoreFrame {
            w.frame = CGRect(x: pos.x - r.width / 2, y: w.frame.minY, width: r.width, height: r.height); w.snapped = false
        }
        drag = w; dragOff = CGPoint(x: pos.x - w.frame.minX, y: pos.y - w.frame.minY)
    }

    private func updateSnap() {
        snapTarget = snapRect(pos)
        if let r = snapTarget { snapView.frame = r.insetBy(dx: 8, dy: 8); UIView.animate(withDuration: 0.2) { self.snapView.alpha = 1 } }
        else { UIView.animate(withDuration: 0.2) { self.snapView.alpha = 0 } }
    }

    // MARK: Rato / trackpad
    func moveCursor(_ dx: CGFloat, _ dy: CGFloat) {
        pos.x = min(max(0, pos.x + dx), bounds.width)
        pos.y = min(max(0, pos.y - dy), bounds.height)   // se o rato andar ao contrário na vertical, troca para + dy
        cursor.frame.origin = pos
        if let d = drag {
            d.frame.origin = CGPoint(x: pos.x - dragOff.x, y: max(30, pos.y - dragOff.y)); updateSnap(); return
        }
        var hov: IconView?, v = hitTest(pos, with: nil)
        while let c = v { if let i = c as? IconView { hov = i; break }; v = c.superview }
        for it in dockItems {
            let s: CGFloat = it.icon === hov ? 1.18 : 1
            if it.icon.transform.a != s {
                UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0, options: .allowUserInteraction) { it.icon.transform = CGAffineTransform(scaleX: s, y: s) }
            }
        }
    }

    func mouseDown() {
        windows.forEach { $0.blur() }
        var tap: Tappable?, win: DeskWindow?, v = hitTest(pos, with: nil)
        while let c = v {
            if tap == nil, let t = c as? Tappable { tap = t }
            if let w = c as? DeskWindow { win = w; break }
            v = c.superview
        }
        if let w = win { activate(w) }
        if let t = tap { t.onTap?(); return }
        guard let w = win else { active = nil; updateChrome(); return }
        let p = w.convert(pos, from: self)
        if w.bar.frame.contains(p) { startDrag(w) } else { w.contentClick(p) }
    }

    func mouseUp() {
        guard let d = drag else { return }
        drag = nil
        UIView.animate(withDuration: 0.2) { self.snapView.alpha = 0 }
        if let r = snapTarget {
            if !d.snapped { d.restoreFrame = d.frame }
            d.snapped = true
            UIView.animate(withDuration: 0.35, delay: 0, usingSpringWithDamping: 0.85, initialSpringVelocity: 0) { d.frame = r }
        }
        snapTarget = nil
    }

    func click() { mouseDown(); mouseUp() }

    func scroll(_ x: CGFloat, _ y: CGFloat) {
        var v = hitTest(pos, with: nil)
        while let c = v { if let w = c as? DeskWindow { w.scrolled(x, y); return }; v = c.superview }
    }

    // MARK: Teclado (vai para a janela ativa)
    func type(_ s: String) { active?.keyType(s) }
    func backspace() { active?.keyBackspace() }
    func enter() { active?.keyEnter() }
    func special(_ k: String) { active?.keySpecial(k) }
}
