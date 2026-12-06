import UIKit

enum FileStore {
    static let root: URL = {
        let u = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("Ficheiros")
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }()
    static var importTarget = root
}

/// Gestor de ficheiros: pastas e ficheiros da app (também visíveis na app Ficheiros do iPhone > No meu iPhone > Desk).
final class FilesWindow: DeskWindow {
    override var appName: String { "Ficheiros" }
    var onOpen: ((URL) -> Void)?
    private var dir = FileStore.root
    private var items: [URL] = [], rows: [Tappable] = []
    private var selected: URL?, lastURL: URL?, lastTime = Date.distantPast
    private var renaming = false, typed = ""
    private let list = UIScrollView(), titleLabel = UILabel(), empty = UILabel()
    private var labels: [URL: UILabel] = [:]

    init(frame: CGRect) {
        super.init(kind: .files, frame: frame)
        body.addSubview(list); bar.addSubview(titleLabel)
        titleLabel.font = .systemFont(ofSize: 14, weight: .semibold); titleLabel.textColor = .white; titleLabel.textAlignment = .right
        empty.text = "Pasta vazia\nUsa o botão de importar"; empty.numberOfLines = 0; empty.textAlignment = .center
        empty.textColor = UIColor(white: 1, alpha: 0.35); empty.font = .systemFont(ofSize: 15)
        addBarButton("chevron.left") { [weak self] in self?.up() }
        addBarButton("folder.badge.plus") { [weak self] in self?.newFolder() }
        addBarButton("pencil") { [weak self] in self?.startRename() }
        addBarButton("trash") { [weak self] in self?.remove() }
        addBarButton("square.and.arrow.down") { Desktop.shared.importFiles?() }
        NotificationCenter.default.addObserver(forName: .filesChanged, object: nil, queue: .main) { [weak self] _ in self?.reload() }
        reload()
    }
    required init?(coder: NSCoder) { fatalError() }

    private func isDir(_ u: URL) -> Bool { (try? u.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false }

    private func look(_ u: URL) -> (String, UIColor) {
        if isDir(u) { return ("folder.fill", .systemBlue) }
        switch u.pathExtension.lowercased() {
        case "png", "jpg", "jpeg", "gif", "heic", "webp": return ("photo.fill", .systemPink)
        case "pdf": return ("doc.richtext.fill", .systemRed)
        case "txt", "md", "html": return ("doc.text.fill", .lightGray)
        case "mp4", "mov", "m4v": return ("film.fill", .systemPurple)
        case "mp3", "m4a", "wav": return ("music.note", .systemOrange)
        default: return ("doc.fill", .systemGray) }
    }

    func reload() {
        FileStore.importTarget = dir
        list.subviews.forEach { $0.removeFromSuperview() }; rows = []; labels = [:]
        items = ((try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey], options: .skipsHiddenFiles)) ?? [])
            .sorted { a, b in isDir(a) != isDir(b) ? isDir(a) : a.lastPathComponent.localizedCaseInsensitiveCompare(b.lastPathComponent) == .orderedAscending }
        titleLabel.text = dir == FileStore.root ? "Ficheiros" : dir.lastPathComponent
        if items.isEmpty { list.addSubview(empty) }
        for u in items {
            let r = Tappable(); r.layer.cornerRadius = 8; r.layer.cornerCurve = .continuous; r.onTap = { [weak self] in self?.tap(u) }
            let (sym, col) = look(u)
            let ic = UIImageView(image: UIImage(systemName: sym, withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .regular))); ic.tintColor = col; ic.contentMode = .center; ic.frame = CGRect(x: 10, y: 6, width: 32, height: 32)
            let n = UILabel(); n.text = u.lastPathComponent; n.textColor = .white; n.font = .systemFont(ofSize: 15); n.tag = 1
            let sz = UILabel(); sz.textColor = .secondaryLabel; sz.font = .systemFont(ofSize: 13); sz.textAlignment = .right; sz.tag = 2
            let bytes = (try? u.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
            sz.text = isDir(u) ? "—" : ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
            [ic, n, sz].forEach { r.addSubview($0) }
            labels[u] = n; list.addSubview(r); rows.append(r)
        }
        paint(); setNeedsLayout()
    }

    private func paint() { for (i, r) in rows.enumerated() { r.backgroundColor = items[i] == selected ? UIColor.systemBlue.withAlphaComponent(0.4) : .clear } }

    override func layoutSubviews() {
        super.layoutSubviews()
        list.frame = body.bounds
        titleLabel.frame = CGRect(x: barButtonsEnd + 8, y: 0, width: max(60, bounds.width - barButtonsEnd - 24), height: 52)
        empty.frame = CGRect(x: 0, y: 60, width: list.bounds.width, height: 60)
        for (i, r) in rows.enumerated() {
            r.frame = CGRect(x: 8, y: 8 + CGFloat(i) * 44, width: list.bounds.width - 16, height: 44)
            r.viewWithTag(1)?.frame = CGRect(x: 52, y: 0, width: max(40, r.bounds.width - 170), height: 44)
            r.viewWithTag(2)?.frame = CGRect(x: r.bounds.width - 110, y: 0, width: 98, height: 44)
        }
        list.contentSize = CGSize(width: list.bounds.width, height: 16 + CGFloat(rows.count) * 44)
    }

    private func tap(_ u: URL) {
        let now = Date()
        if lastURL == u, now.timeIntervalSince(lastTime) < 0.5 { lastURL = nil; open(u); return }
        lastURL = u; lastTime = now; renaming = false; selected = u; paint()
    }
    private func open(_ u: URL) {
        if isDir(u) { dir = u; selected = nil; reload() } else { onOpen?(u) }
    }
    private func up() { if dir != FileStore.root { dir = dir.deletingLastPathComponent(); selected = nil; reload() } }
    private func newFolder() {
        var n = 0, u = dir.appendingPathComponent("Nova pasta")
        while FileManager.default.fileExists(atPath: u.path) { n += 1; u = dir.appendingPathComponent("Nova pasta \(n)") }
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: false)
        reload(); selected = u; paint()
    }
    private func remove() {
        guard let s = selected else { return }
        try? FileManager.default.removeItem(at: s); selected = nil; reload()
    }
    private func startRename() {
        guard let s = selected else { return }
        renaming = true; typed = s.lastPathComponent; showName()
    }
    private func showName() { if let s = selected { labels[s]?.text = renaming ? typed + "│" : s.lastPathComponent } }

    override func blur() { if renaming { renaming = false; reload() } }
    override func keyType(_ s: String) { if renaming { typed += s; showName() } }
    override func keyBackspace() { if renaming { _ = typed.popLast(); showName() } }
    override func keyEnter() {
        guard let s = selected else { return }
        if renaming {
            renaming = false
            let d = dir.appendingPathComponent(typed)
            if !typed.isEmpty, d != s { try? FileManager.default.moveItem(at: s, to: d); selected = d }
            reload()
        } else { open(s) }
    }
    override func keySpecial(_ k: String) {
        guard !items.isEmpty, !renaming else { return }
        let i = selected.flatMap { items.firstIndex(of: $0) } ?? -1
        if k == "ArrowDown" { selected = items[min(i + 1, items.count - 1)] } else if k == "ArrowUp" { selected = items[max(i - 1, 0)] }
        paint()
    }
    override func scrolled(_ x: CGFloat, _ y: CGFloat) {
        let maxY = max(0, list.contentSize.height - list.bounds.height)
        list.contentOffset.y = min(max(0, list.contentOffset.y - y * 30), maxY)
    }
}
