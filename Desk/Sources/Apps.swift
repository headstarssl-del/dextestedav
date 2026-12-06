import UIKit
import PDFKit

// MARK: - Notas
final class NotesWindow: DeskWindow {
    override var appName: String { "Notas" }
    private var url: URL
    private var text = ""
    private let label = UILabel(), sc = UIScrollView()

    init(frame: CGRect) {
        url = FileStore.unique("Nota.txt", in: FileStore.notes)
        super.init(kind: .notes, frame: frame)
        body.backgroundColor = UIColor(white: 0.12, alpha: 1); body.addSubview(sc); sc.addSubview(label)
        label.numberOfLines = 0; label.textColor = .white; label.font = .systemFont(ofSize: 17)
        addBarButton("square.and.pencil") { [weak self] in
            self?.url = FileStore.unique("Nota.txt", in: FileStore.notes); self?.text = ""; self?.render() }
        render()
    }
    required init?(coder: NSCoder) { fatalError() }

    override func openFile(_ u: URL) { url = u; text = (try? String(contentsOf: u, encoding: .utf8)) ?? ""; render() }

    private func render() {
        titleLabel.text = url.lastPathComponent
        label.text = text + "│"
        setNeedsLayout()
    }
    private func save() {
        guard !text.isEmpty || FileManager.default.fileExists(atPath: url.path) else { return }
        try? text.write(to: url, atomically: true, encoding: .utf8)
        NotificationCenter.default.post(name: .filesChanged, object: nil)
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        sc.frame = body.bounds
        let w = sc.bounds.width - 40
        let h = label.sizeThatFits(CGSize(width: w, height: .greatestFiniteMagnitude)).height
        label.frame = CGRect(x: 20, y: 20, width: w, height: h)
        sc.contentSize = CGSize(width: sc.bounds.width, height: h + 40)
    }
    override func keyType(_ s: String) { text += s; render(); save() }
    override func keyBackspace() { _ = text.popLast(); render(); save() }
    override func keyEnter() { text += "\n"; render(); save() }
    override func scrolled(_ x: CGFloat, _ y: CGFloat) {
        let m = max(0, sc.contentSize.height - sc.bounds.height)
        sc.contentOffset.y = min(max(0, sc.contentOffset.y - y * 30), m)
    }
}

// MARK: - Calculadora
final class CalcWindow: DeskWindow {
    override var appName: String { "Calculadora" }
    private let display = UILabel()
    private var keyViews: [(Tappable, Int, Int)] = []
    private var cur = "0", acc: Double?, op: String?, fresh = true
    private let rowsDef = [["AC", "±", "%", "÷"], ["7", "8", "9", "×"], ["4", "5", "6", "−"], ["1", "2", "3", "+"], ["0", ".", "="]]

    init(frame: CGRect) {
        super.init(kind: .calc, frame: frame)
        titleLabel.text = "Calculadora"
        body.backgroundColor = .black
        display.textColor = .white; display.font = .systemFont(ofSize: 56, weight: .light); display.textAlignment = .right
        display.adjustsFontSizeToFitWidth = true; display.minimumScaleFactor = 0.4; display.text = "0"; body.addSubview(display)
        for (r, row) in rowsDef.enumerated() {
            for (c, k) in row.enumerated() {
                let t = Tappable(); t.onTap = { [weak self] in self?.press(k) }
                let fn = ["AC", "±", "%"].contains(k)
                t.backgroundColor = "÷×−+=".contains(k) ? .systemOrange : (fn ? UIColor(white: 0.65, alpha: 1) : UIColor(white: 0.2, alpha: 1))
                let l = UILabel(); l.text = k; l.textAlignment = .center; l.font = .systemFont(ofSize: 26, weight: .medium); l.textColor = fn ? .black : .white
                t.addSubview(l); body.addSubview(t); keyViews.append((t, r, c))
            }
        }
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        let pad: CGFloat = 10, top: CGFloat = 90
        display.frame = CGRect(x: 16, y: 10, width: body.bounds.width - 32, height: 76)
        let cw = (body.bounds.width - pad * 5) / 4, ch = (body.bounds.height - top - pad * 6) / 5
        for (t, r, c) in keyViews {
            let span = (r == 4 && c == 0) ? 2 : 1, col = (r == 4 && c > 0) ? c + 1 : c
            t.frame = CGRect(x: pad + CGFloat(col) * (cw + pad), y: top + pad + CGFloat(r) * (ch + pad), width: cw * CGFloat(span) + pad * CGFloat(span - 1), height: max(10, ch))
            t.layer.cornerRadius = t.frame.height / 2; t.subviews.first?.frame = t.bounds
        }
    }

    private func fmt(_ v: Double) -> String { v == v.rounded() && abs(v) < 1e12 ? String(Int(v)) : String(format: "%.8g", v) }
    private func compute() {
        guard let v = Double(cur) else { return }
        if let a = acc, let o = op {
            switch o { case "+": acc = a + v; case "−": acc = a - v; case "×": acc = a * v; default: acc = v == 0 ? 0 : a / v }
            cur = fmt(acc ?? 0)
        } else { acc = v }
    }
    private func press(_ k: String) {
        if "0123456789.".contains(k) {
            if fresh { cur = k == "." ? "0." : k; fresh = false }
            else if !(k == "." && cur.contains(".")) { cur = cur == "0" && k != "." ? k : cur + k }
        } else {
            switch k {
            case "AC": cur = "0"; acc = nil; op = nil; fresh = true
            case "±": if let v = Double(cur) { cur = fmt(-v) }
            case "%": if let v = Double(cur) { cur = fmt(v / 100) }
            case "=": compute(); op = nil; fresh = true
            default: compute(); op = k; fresh = true }
        }
        display.text = cur
    }
    override func keyType(_ s: String) {
        let m = ["-": "−", "*": "×", "/": "÷", ",": ".", "x": "×"]
        press(m[s] ?? s)
    }
    override func keyEnter() { press("=") }
    override func keyBackspace() { if !fresh, cur.count > 1 { cur.removeLast() } else { cur = "0"; fresh = true }; display.text = cur }
}

// MARK: - PDF (ver, anotar, rodar, apagar páginas)
final class PDFWindow: DeskWindow {
    override var appName: String { "PDF" }
    private enum Tool { case none, text, highlight, ink }
    private let pdf = PDFView(), hint = UILabel()
    private var url: URL?
    private var tool = Tool.none
    private var toolButtons: [(Tool, Tappable)] = []
    private var editing: (PDFAnnotation, PDFPage)?, typed = ""
    private var start: CGPoint?, pts: [CGPoint] = [], page: PDFPage?, temp: PDFAnnotation?

    init(frame: CGRect) {
        super.init(kind: .pdf, frame: frame)
        titleLabel.text = "PDF"; titleLabel.textAlignment = .right
        pdf.displayMode = .singlePageContinuous; pdf.autoScales = true; pdf.backgroundColor = UIColor(white: 0.14, alpha: 1)
        hint.text = "Abre um PDF no gestor de ficheiros\n(duplo clique num ficheiro .pdf)"; hint.numberOfLines = 0; hint.textAlignment = .center
        hint.textColor = UIColor(white: 1, alpha: 0.4); hint.font = .systemFont(ofSize: 16)
        body.addSubview(pdf); body.addSubview(hint)
        addBarButton("chevron.up") { [weak self] in self?.pdf.goToPreviousPage(nil) }
        addBarButton("chevron.down") { [weak self] in self?.pdf.goToNextPage(nil) }
        addBarButton("minus.magnifyingglass") { [weak self] in self?.pdf.autoScales = false; self?.pdf.scaleFactor /= 1.2 }
        addBarButton("plus.magnifyingglass") { [weak self] in self?.pdf.autoScales = false; self?.pdf.scaleFactor *= 1.2 }
        addBarButton("rotate.right") { [weak self] in if let p = self?.pdf.currentPage { p.rotation += 90 } }
        addBarButton("minus.square") { [weak self] in
            if let d = self?.pdf.document, d.pageCount > 1, let p = self?.pdf.currentPage { d.removePage(at: d.index(for: p)) } }
        for (t, sym) in [(Tool.text, "textformat"), (.highlight, "highlighter"), (.ink, "pencil.tip")] {
            let b = addBarButton(sym) { [weak self] in self?.setTool(t) }
            toolButtons.append((t, b))
        }
        addBarButton("square.and.arrow.down.fill") { [weak self] in self?.save() }
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() { super.layoutSubviews(); pdf.frame = body.bounds; hint.frame = body.bounds; hint.isHidden = pdf.document != nil }

    override func openFile(_ u: URL) {
        url = u; pdf.document = PDFDocument(url: u); titleLabel.text = u.lastPathComponent; setNeedsLayout()
    }
    private func setTool(_ t: Tool) {
        commitText(); tool = tool == t ? .none : t
        for (k, b) in toolButtons { tint(b, k == tool) }
    }
    private func save() {
        guard let d = pdf.document else { return }
        let u = url ?? FileStore.unique("Documento.pdf", in: FileStore.root.appendingPathComponent("PDFs"))
        commitText(); d.write(to: u); url = u; titleLabel.text = u.lastPathComponent
        NotificationCenter.default.post(name: .filesChanged, object: nil)
    }

    private func pagePoint(_ p: CGPoint) -> (PDFPage, CGPoint)? {
        let q = pdf.convert(p, from: self)
        guard let pg = pdf.page(for: q, nearest: false) else { return nil }
        return (pg, pdf.convert(q, to: pg))
    }
    private func commitText() {
        if let (a, pg) = editing { a.contents = typed; pg.removeAnnotation(a); pg.addAnnotation(a) }
        editing = nil; typed = ""
    }

    override func contentClick(_ p: CGPoint) {
        guard pdf.document != nil, let (pg, pt) = pagePoint(p) else { return }
        switch tool {
        case .text:
            commitText()
            let a = PDFAnnotation(bounds: CGRect(x: pt.x, y: pt.y - 22, width: 260, height: 26), forType: .freeText, withProperties: nil)
            a.font = .systemFont(ofSize: 14); a.fontColor = .black; a.color = .clear; a.contents = "│"
            pg.addAnnotation(a); editing = (a, pg); typed = ""
        case .highlight, .ink: start = pt; pts = [pt]; page = pg; temp = nil
        case .none: break }
    }
    private func build() -> PDFAnnotation? {
        guard let s = start, let e = pts.last else { return nil }
        if tool == .highlight {
            let a = PDFAnnotation(bounds: CGRect(x: min(s.x, e.x), y: min(s.y, e.y), width: abs(s.x - e.x), height: abs(s.y - e.y)), forType: .square, withProperties: nil)
            a.color = .clear; a.interiorColor = UIColor.systemYellow.withAlphaComponent(0.4)
            let b = PDFBorder(); b.lineWidth = 0; a.border = b; return a
        }
        let xs = pts.map { $0.x }, ys = pts.map { $0.y }
        guard let x0 = xs.min(), let x1 = xs.max(), let y0 = ys.min(), let y1 = ys.max() else { return nil }
        let r = CGRect(x: x0 - 2, y: y0 - 2, width: x1 - x0 + 4, height: y1 - y0 + 4)
        let a = PDFAnnotation(bounds: r, forType: .ink, withProperties: nil); a.color = .systemRed
        let b = PDFBorder(); b.lineWidth = 2; a.border = b
        let path = UIBezierPath(); path.move(to: CGPoint(x: pts[0].x - r.minX, y: pts[0].y - r.minY))
        for q in pts.dropFirst() { path.addLine(to: CGPoint(x: q.x - r.minX, y: q.y - r.minY)) }
        _ = a.add(path); return a
    }
    override func contentDrag(_ p: CGPoint) {
        guard start != nil, let pg = page else { return }
        let q = pdf.convert(p, from: self)
        pts.append(pdf.convert(q, to: pg))
        if let t = temp { pg.removeAnnotation(t) }
        temp = build(); if let t = temp { pg.addAnnotation(t) }
    }
    override func contentUp() { start = nil; pts = []; temp = nil; page = nil }

    private func refreshText() { if let (a, pg) = editing { a.contents = typed + "│"; pg.removeAnnotation(a); pg.addAnnotation(a) } }
    override func keyType(_ s: String) { if editing != nil { typed += s; refreshText() } }
    override func keyBackspace() { if editing != nil { _ = typed.popLast(); refreshText() } }
    override func keyEnter() { commitText() }
    override func blur() { if tool != .text { commitText() } }
    override func scrolled(_ x: CGFloat, _ y: CGFloat) {
        guard let s = findScroll(pdf) else { return }
        let m = max(0, s.contentSize.height - s.bounds.height)
        s.contentOffset.y = min(max(0, s.contentOffset.y - y * 30), m)
    }
}

// MARK: - Pesquisa (apps e ficheiros)
final class SearchWindow: DeskWindow {
    override var appName: String { "Pesquisa" }
    var onApp: ((Kind) -> Void)?, onFile: ((URL) -> Void)?
    private var q = "", rows: [Tappable] = [], acts: [() -> Void] = []
    private let apps: [(String, Kind, String, UIColor)] = [("Navegador", .browser, "safari.fill", .systemBlue), ("Ficheiros", .files, "folder.fill", .systemCyan),
        ("Notas", .notes, "note.text", .systemYellow), ("PDF", .pdf, "doc.richtext.fill", .systemRed), ("Calculadora", .calc, "plus.forwardslash.minus", .systemOrange),
        ("Definições", .settings, "gearshape.fill", .systemGray), ("Lixeira", .trash, "trash.fill", .systemGray)]

    init(frame: CGRect) {
        super.init(kind: .search, frame: frame)
        titleLabel.textAlignment = .left; rebuild()
    }
    required init?(coder: NSCoder) { fatalError() }

    private func rebuild() {
        titleLabel.text = q.isEmpty ? "🔍  Pesquisar apps e ficheiros" : "🔍  " + q + "│"
        titleLabel.textColor = q.isEmpty ? UIColor(white: 1, alpha: 0.5) : .white
        rows.forEach { $0.removeFromSuperview() }; rows = []; acts = []
        func add(_ sym: String, _ col: UIColor, _ title: String, _ sub: String, _ act: @escaping () -> Void) {
            let t = Tappable(); t.layer.cornerRadius = 10; t.layer.cornerCurve = .continuous
            let i = UIImageView(image: UIImage(systemName: sym)); i.tintColor = col; i.contentMode = .center; i.frame = CGRect(x: 8, y: 0, width: 36, height: 46)
            let a = UILabel(); a.text = title; a.textColor = .white; a.font = .systemFont(ofSize: 15, weight: .medium); a.tag = 1
            let b = UILabel(); b.text = sub; b.textColor = .secondaryLabel; b.font = .systemFont(ofSize: 12); b.tag = 2
            [i, a, b].forEach { t.addSubview($0) }
            t.onTap = { [weak self] in act(); self?.onClose?() }
            body.addSubview(t); rows.append(t); acts.append(act)
        }
        for a in apps where q.isEmpty || a.0.localizedCaseInsensitiveContains(q) {
            add(a.2, a.3, a.0, "Aplicação") { [weak self] in self?.onApp?(a.1) }
        }
        if !q.isEmpty, let en = FileManager.default.enumerator(at: FileStore.root, includingPropertiesForKeys: nil, options: .skipsHiddenFiles) {
            var n = 0
            for case let u as URL in en where u.lastPathComponent.localizedCaseInsensitiveContains(q) {
                let (sym, col) = FileStore.look(u)
                let rel = u.deletingLastPathComponent().path.replacingOccurrences(of: FileStore.root.path, with: "Ficheiros")
                add(sym, col, u.lastPathComponent, rel) { [weak self] in
                    if FileStore.isDir(u) { self?.onApp?(.files) } else { self?.onFile?(u) } }
                n += 1; if n >= 30 { break }
            }
        }
        setNeedsLayout()
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        for (i, r) in rows.enumerated() {
            r.frame = CGRect(x: 8, y: 8 + CGFloat(i) * 50, width: body.bounds.width - 16, height: 46)
            r.viewWithTag(1)?.frame = CGRect(x: 52, y: 4, width: r.bounds.width - 60, height: 22)
            r.viewWithTag(2)?.frame = CGRect(x: 52, y: 26, width: r.bounds.width - 60, height: 16)
            r.isHidden = r.frame.maxY > body.bounds.height
        }
    }
    override func keyType(_ s: String) { q += s; rebuild() }
    override func keyBackspace() { _ = q.popLast(); rebuild() }
    override func keyEnter() { if let a = acts.first { a(); onClose?() } }
}

// MARK: - Definições
final class SettingsWindow: DeskWindow {
    override var appName: String { "Definições" }
    private let sc = UIScrollView()
    private var lastW: CGFloat = 0

    init(frame: CGRect) {
        super.init(kind: .settings, frame: frame)
        titleLabel.text = "Definições"; body.addSubview(sc); sc.showsVerticalScrollIndicator = false
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        sc.frame = body.bounds
        if abs(lastW - bounds.width) > 1 { lastW = bounds.width; build() }
    }

    private func header(_ t: String, _ y: CGFloat) -> CGFloat {
        let l = UILabel(frame: CGRect(x: 20, y: y, width: sc.bounds.width - 40, height: 20)); l.text = t.uppercased()
        l.font = .systemFont(ofSize: 12, weight: .semibold); l.textColor = .secondaryLabel; sc.addSubview(l); return y + 26
    }
    private func pill(_ title: String, _ on: Bool, _ act: @escaping () -> Void) -> Tappable {
        let p = Tappable(); p.backgroundColor = on ? .systemBlue : UIColor(white: 0.24, alpha: 1)
        p.layer.cornerRadius = 17; p.layer.cornerCurve = .continuous
        let l = UILabel(); l.text = title; l.textColor = .white; l.font = .systemFont(ofSize: 14, weight: .medium); l.textAlignment = .center; l.tag = 7
        p.addSubview(l); p.onTap = { [weak self] in act(); self?.build() }; return p
    }
    private func pills(_ items: [(String, Bool, () -> Void)], _ y: CGFloat) -> CGFloat {
        var x: CGFloat = 20, yy = y
        for it in items {
            let w = CGFloat(it.0.count) * 9 + 36
            if x + w > sc.bounds.width - 20 { x = 20; yy += 42 }
            let t = pill(it.0, it.1, it.2); t.frame = CGRect(x: x, y: yy, width: w, height: 34)
            t.viewWithTag(7)?.frame = t.bounds; sc.addSubview(t); x += w + 8
        }
        return yy + 56
    }

    private func build() {
        sc.subviews.forEach { $0.removeFromSuperview() }
        var y: CGFloat = 20
        y = header("Fundo de ecrã", y)
        var x: CGFloat = 20
        for (i, p) in Wallpaper.presets.enumerated() {
            let t = Tappable(frame: CGRect(x: x, y: y, width: 96, height: 58)); t.layer.cornerRadius = 12; t.layer.cornerCurve = .continuous; t.clipsToBounds = true
            let iv = UIImageView(image: Wallpaper.gradient(p.1)); iv.contentMode = .scaleAspectFill; iv.frame = t.bounds; t.addSubview(iv)
            t.onTap = { [weak self] in Wallpaper.choose(i); self?.build() }; sc.addSubview(t); x += 106
            if i == Wallpaper.index && !FileManager.default.fileExists(atPath: Wallpaper.fileURL.path) { t.layer.borderWidth = 2.5; t.layer.borderColor = UIColor.systemBlue.cgColor }
        }
        y += 70
        let photoItems: [(String, Bool, () -> Void)] = [("Escolher foto…", false, { Desktop.shared.pickPhoto?() })]
        y = pills(photoItems, y)

        y = header("Escala da interface (resolução)", y)
        let scales: [(String, Double)] = [("75%", 0.75), ("100%", 1), ("125%", 1.25), ("150%", 1.5), ("200%", 2)]
        var sItems: [(String, Bool, () -> Void)] = []
        for sc in scales { sItems.append((sc.0, abs(Prefs.uiScale - sc.1) < 0.01, { Prefs.uiScale = sc.1; Desktop.shared.applyScale() })) }
        y = pills(sItems, y)

        y = header("Velocidade do rato", y)
        let speeds: [(String, Double)] = [("Lenta", 1.0), ("Normal", 1.6), ("Rápida", 2.4), ("Muito rápida", 3.4)]
        var vItems: [(String, Bool, () -> Void)] = []
        for sp in speeds { vItems.append((sp.0, abs(Prefs.mouseSpeed - sp.1) < 0.01, { Prefs.mouseSpeed = sp.1 })) }
        y = pills(vItems, y)

        y = header("Scroll do rato", y)
        let scrollItems: [(String, Bool, () -> Void)] = [("Natural", Prefs.invertScroll, { Prefs.invertScroll = true }), ("Clássico", !Prefs.invertScroll, { Prefs.invertScroll = false })]
        y = pills(scrollItems, y)

        y = header("Ecrã", y)
        let s = window?.windowScene?.screen.nativeBounds.size ?? .zero
        let info = UILabel(frame: CGRect(x: 20, y: y, width: sc.bounds.width - 40, height: 44)); info.numberOfLines = 2
        info.text = "Resolução do ecrã: \(Int(s.width)) × \(Int(s.height)) px\nDesk 0.4 · Ficheiros em Documentos do iPhone > Desk"
        info.textColor = .secondaryLabel; info.font = .systemFont(ofSize: 13); sc.addSubview(info)
        sc.contentSize = CGSize(width: sc.bounds.width, height: y + 70)
    }
    override func scrolled(_ x: CGFloat, _ y: CGFloat) {
        let m = max(0, sc.contentSize.height - sc.bounds.height)
        sc.contentOffset.y = min(max(0, sc.contentOffset.y - y * 30), m)
    }
}
