import UIKit
import PhotosUI
import GameController
import UniformTypeIdentifiers

/// Recebe o teclado físico (e, se pedido, mostra o teclado do iPhone) e reencaminha para a janela ativa do desktop.
final class KeyCatcher: UIView, UIKeyInput {
    private let empty = UIView()
    override var canBecomeFirstResponder: Bool { true }
    var systemKeyboard = false
    var autocorrectionType: UITextAutocorrectionType = .no
    var spellCheckingType: UITextSpellCheckingType = .no
    var smartQuotesType: UITextSmartQuotesType = .no
    var smartDashesType: UITextSmartDashesType = .no
    override var inputView: UIView? { systemKeyboard ? nil : empty }
    override var inputAccessoryView: UIView? { systemKeyboard ? accessory : nil }
    private lazy var accessory: UIView = {
        let v = UIView(frame: CGRect(x: 0, y: 0, width: 100, height: 48)); v.autoresizingMask = .flexibleWidth
        let st = UIStackView(frame: v.bounds.insetBy(dx: 8, dy: 4)); st.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        st.distribution = .fillEqually; st.spacing = 6
        for (t, k) in [("esc", "Escape"), ("tab", "Tab"), ("◀", "ArrowLeft"), ("▲", "ArrowUp"), ("▼", "ArrowDown"), ("▶", "ArrowRight")] {
            var c = UIButton.Configuration.gray(); c.title = t
            st.addArrangedSubview(UIButton(configuration: c, primaryAction: UIAction { _ in Desktop.shared.view?.special(k) }))
        }
        v.addSubview(st); return v
    }()
    var hasText: Bool { true }
    func insertText(_ t: String) { t == "\n" ? Desktop.shared.view?.enter() : Desktop.shared.view?.type(t) }
    func deleteBackward() { Desktop.shared.view?.backspace() }
}

final class HubRow: UIStackView {
    private let dot = UIView(), value = UILabel()
    init(_ symbol: String, _ title: String) {
        super.init(frame: .zero); spacing = 10; alignment = .center
        let i = UIImageView(image: UIImage(systemName: symbol)); i.tintColor = .white; i.contentMode = .scaleAspectFit
        i.widthAnchor.constraint(equalToConstant: 28).isActive = true
        let t = UILabel(); t.text = title; t.textColor = .white
        value.font = .preferredFont(forTextStyle: .subheadline); value.textColor = UIColor(white: 1, alpha: 0.6); value.textAlignment = .right
        dot.layer.cornerRadius = 4
        dot.widthAnchor.constraint(equalToConstant: 8).isActive = true; dot.heightAnchor.constraint(equalToConstant: 8).isActive = true
        [i, t, value, dot].forEach { addArrangedSubview($0) }
    }
    required init(coder: NSCoder) { fatalError() }
    func set(_ v: String, _ on: Bool) { value.text = v; dot.backgroundColor = on ? .systemGreen : .systemGray3 }
}

private func glassCard(_ views: [UIView]) -> UIVisualEffectView {
    let c = UIVisualEffectView(effect: Glass.effect(.systemThinMaterialDark))
    c.layer.cornerRadius = 26; c.layer.cornerCurve = .continuous; c.clipsToBounds = true
    let st = UIStackView(arrangedSubviews: views); st.axis = .vertical; st.spacing = 12
    st.isLayoutMarginsRelativeArrangement = true; st.layoutMargins = UIEdgeInsets(top: 18, left: 18, bottom: 18, right: 18)
    st.translatesAutoresizingMaskIntoConstraints = false; c.contentView.addSubview(st)
    NSLayoutConstraint.activate([st.topAnchor.constraint(equalTo: c.contentView.topAnchor), st.bottomAnchor.constraint(equalTo: c.contentView.bottomAnchor),
                                 st.leadingAnchor.constraint(equalTo: c.contentView.leadingAnchor), st.trailingAnchor.constraint(equalTo: c.contentView.trailingAnchor)])
    return c
}
private func label(_ t: String, _ style: UIFont.TextStyle, _ alpha: CGFloat = 1, bold: Bool = false) -> UILabel {
    let l = UILabel(); l.text = t; l.numberOfLines = 0; l.textColor = UIColor(white: 1, alpha: alpha)
    l.font = bold ? .systemFont(ofSize: UIFont.preferredFont(forTextStyle: style).pointSize, weight: .bold) : .preferredFont(forTextStyle: style); return l
}
private func glassButton(_ title: String, _ symbol: String, prominent: Bool = false, _ act: @escaping () -> Void) -> UIButton {
    var c = Glass.button(prominent); c.title = title; c.image = UIImage(systemName: symbol); c.imagePadding = 8; c.buttonSize = .large
    return UIButton(configuration: c, primaryAction: UIAction { _ in act() })
}

final class PhoneViewController: UIViewController, PHPickerViewControllerDelegate, UIDocumentPickerDelegate {
    private let keys = KeyCatcher(), bg = UIImageView()
    private let rowScreen = HubRow("display", "Ecrã externo"), rowMouse = HubRow("computermouse.fill", "Rato"), rowKeys = HubRow("keyboard", "Teclado")
    private let hint = UILabel()
    private var lastHover: CGPoint?

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .dark
        view.backgroundColor = .black
        bg.contentMode = .scaleAspectFill; bg.clipsToBounds = true; bg.image = Wallpaper.current; bg.frame = view.bounds
        bg.autoresizingMask = [.flexibleWidth, .flexibleHeight]; view.addSubview(bg)
        let dim = UIView(frame: view.bounds); dim.backgroundColor = UIColor(white: 0, alpha: 0.35); dim.autoresizingMask = [.flexibleWidth, .flexibleHeight]; view.addSubview(dim)
        view.addSubview(keys)

        let title = label("Desk", .largeTitle, bold: true)
        let sub = label("O teu desktop no ecrã grande", .subheadline, 0.65)
        hint.numberOfLines = 0; hint.font = .preferredFont(forTextStyle: .footnote); hint.textColor = UIColor(white: 1, alpha: 0.6)

        let devices = glassCard([label("DISPOSITIVOS", .caption1, 0.55), rowScreen, rowMouse, rowKeys, hint])
        let wireless = glassCard([label("SEM CABOS (AIRPLAY)", .caption1, 0.55),
            label("Abre o Centro de Controlo → Espelhar ecrã → escolhe a tua TV ou monitor AirPlay. O Desk aparece no ecrã tal como com o cabo HDMI.", .subheadline, 0.85)])
        let controls = glassCard([label("CONTROLO", .caption1, 0.55),
            glassButton("Trackpad e teclado", "hand.point.up.left.fill", prominent: true) { [weak self] in self?.openControl() },
            glassButton("Importar ficheiros", "square.and.arrow.down") { [weak self] in self?.importFiles() },
            glassButton("Escolher foto de fundo", "photo.on.rectangle") { [weak self] in self?.pickPhoto() }])

        let stack = UIStackView(arrangedSubviews: [title, sub, devices, wireless, controls]); stack.axis = .vertical; stack.spacing = 14
        stack.setCustomSpacing(2, after: title); stack.setCustomSpacing(22, after: sub)
        let sc = UIScrollView(); sc.alwaysBounceVertical = true; sc.showsVerticalScrollIndicator = false
        sc.translatesAutoresizingMaskIntoConstraints = false; stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(sc); sc.addSubview(stack)
        NSLayoutConstraint.activate([
            sc.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor), sc.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            sc.leadingAnchor.constraint(equalTo: view.leadingAnchor), sc.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.topAnchor.constraint(equalTo: sc.contentLayoutGuide.topAnchor, constant: 16), stack.bottomAnchor.constraint(equalTo: sc.contentLayoutGuide.bottomAnchor, constant: -30),
            stack.leadingAnchor.constraint(equalTo: sc.frameLayoutGuide.leadingAnchor, constant: 20), stack.trailingAnchor.constraint(equalTo: sc.frameLayoutGuide.trailingAnchor, constant: -20)])

        // Plano B para ratos que o GameController não vê: eventos do ponteiro do sistema (AssistiveTouch)
        let hover = UIHoverGestureRecognizer(target: self, action: #selector(hovered(_:)))
        let click = UITapGestureRecognizer(target: self, action: #selector(pointerClick))
        click.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.indirectPointer.rawValue)]
        let scroll = UIPanGestureRecognizer(target: self, action: #selector(pointerScroll(_:)))
        scroll.allowedScrollTypesMask = .all; scroll.allowedTouchTypes = []
        [hover, click, scroll].forEach { view.addGestureRecognizer($0) }

        let nc = NotificationCenter.default
        for n in [Notification.Name.displayChanged, .GCMouseDidConnect, .GCMouseDidDisconnect, .GCKeyboardDidConnect, .GCKeyboardDidDisconnect] {
            nc.addObserver(self, selector: #selector(refresh), name: n, object: nil)
        }
        nc.addObserver(self, selector: #selector(focusKeys), name: UIApplication.didBecomeActiveNotification, object: nil)
        nc.addObserver(self, selector: #selector(focusKeys), name: .refocusKeys, object: nil)
        nc.addObserver(self, selector: #selector(newWallpaper), name: .wallpaperChanged, object: nil)
        Desktop.shared.importFiles = { [weak self] in self?.importFiles() }
        Desktop.shared.pickPhoto = { [weak self] in self?.pickPhoto() }
        refresh()
    }

    override func viewDidAppear(_ a: Bool) { super.viewDidAppear(a); focusKeys() }
    @objc private func focusKeys() { keys.becomeFirstResponder() }
    @objc private func newWallpaper() { UIView.transition(with: bg, duration: 0.5, options: .transitionCrossDissolve) { self.bg.image = Wallpaper.current } }

    private func openControl() {
        let v = ControlViewController(); v.modalPresentationStyle = .overFullScreen; v.modalTransitionStyle = .crossDissolve
        present(v, animated: true)
    }

    @objc private func hovered(_ g: UIHoverGestureRecognizer) {
        let p = g.location(in: view)
        if g.state == .changed, let l = lastHover, !Input.gcActive {
            let k = CGFloat(Prefs.mouseSpeed)
            Desktop.shared.view?.moveCursor((p.x - l.x) * k, -(p.y - l.y) * k)
        }
        lastHover = g.state == .ended || g.state == .cancelled ? nil : p
    }
    @objc private func pointerClick() { if !Input.gcActive { Desktop.shared.view?.click() } }
    @objc private func pointerScroll(_ g: UIPanGestureRecognizer) {
        let t = g.translation(in: view); g.setTranslation(.zero, in: view)
        if !Input.gcActive { Desktop.shared.view?.scroll(t.x / 30, t.y / 30) }
    }

    @objc private func refresh() {
        let ext = Desktop.shared.view != nil, mice = GCMouse.mice(), kb = GCKeyboard.coalesced != nil
        rowScreen.set(ext ? "Ligado" : "Sem ecrã", ext)
        rowMouse.set(mice.isEmpty ? "Não detetado" : (mice.first?.vendorName ?? "Ligado"), !mice.isEmpty)
        rowKeys.set(kb ? "Ligado" : "Não detetado", kb)
        hint.text = mice.isEmpty ? "Rato não detetado? Liga o AssistiveTouch em Definições → Acessibilidade → Toque → AssistiveTouch, ou usa o Trackpad." : nil
        hint.isHidden = !mice.isEmpty
    }

    private var top: UIViewController { var t: UIViewController = self; while let n = t.presentedViewController { t = n }; return t }
    private func importFiles() {
        let p = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: true)
        p.allowsMultipleSelection = true; p.delegate = self; top.present(p, animated: true)
    }
    func documentPicker(_ c: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        for u in urls {
            let d = FileStore.unique(u.lastPathComponent, in: FileStore.importTarget)
            try? FileManager.default.copyItem(at: u, to: d)
        }
        NotificationCenter.default.post(name: .filesChanged, object: nil); focusKeys()
    }
    func documentPickerWasCancelled(_ c: UIDocumentPickerViewController) { focusKeys() }

    private func pickPhoto() {
        var c = PHPickerConfiguration(); c.filter = .images; c.selectionLimit = 1
        let p = PHPickerViewController(configuration: c); p.delegate = self; top.present(p, animated: true)
    }
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true) { self.focusKeys() }
        results.first?.itemProvider.loadObject(ofClass: UIImage.self) { o, _ in
            if let i = o as? UIImage { DispatchQueue.main.async { Wallpaper.set(i) } }
        }
    }
}

/// Trackpad + teclado do iPhone num só menu.
final class ControlViewController: UIViewController {
    private let keys = KeyCatcher()
    private var lastDrag = CGPoint.zero

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .dark
        view.backgroundColor = UIColor(white: 0.06, alpha: 1)
        keys.systemKeyboard = true; view.addSubview(keys)
        let l = UILabel(); l.text = "Desliza para mover\nToca para clicar\nDois dedos para scroll\nToque longo e arrasta para mover janelas"
        l.numberOfLines = 0; l.textAlignment = .center; l.textColor = UIColor(white: 1, alpha: 0.3); l.font = .systemFont(ofSize: 17, weight: .medium)
        let kb = glassButton("Teclado", "keyboard") { [weak self] in self?.toggleKeyboard() }
        let x = glassButton("Fechar", "xmark") { [weak self] in
            self?.dismiss(animated: true) { NotificationCenter.default.post(name: .refocusKeys, object: nil) } }
        let bar = UIStackView(arrangedSubviews: [kb, UIView(), x]); bar.spacing = 10
        [l, bar].forEach { $0.translatesAutoresizingMaskIntoConstraints = false; view.addSubview($0) }
        NSLayoutConstraint.activate([l.centerXAnchor.constraint(equalTo: view.centerXAnchor), l.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            bar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            bar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16), bar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16)])
        let move = UIPanGestureRecognizer(target: self, action: #selector(moved(_:))); move.maximumNumberOfTouches = 1
        let scroll = UIPanGestureRecognizer(target: self, action: #selector(scrolled(_:))); scroll.minimumNumberOfTouches = 2; scroll.maximumNumberOfTouches = 2
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped))
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(dragged(_:))); hold.minimumPressDuration = 0.35; hold.allowableMovement = 10000
        [move, scroll, tap, hold].forEach { view.addGestureRecognizer($0) }
    }
    private func toggleKeyboard() {
        if keys.isFirstResponder { keys.resignFirstResponder(); NotificationCenter.default.post(name: .refocusKeys, object: nil) }
        else { keys.becomeFirstResponder() }
    }
    @objc private func moved(_ g: UIPanGestureRecognizer) {
        let t = g.translation(in: view); g.setTranslation(.zero, in: view)
        let k = CGFloat(Prefs.mouseSpeed) * (0.9 + min(hypot(t.x, t.y) / 10, 2.2))
        Desktop.shared.view?.moveCursor(t.x * k, -t.y * k)
    }
    @objc private func scrolled(_ g: UIPanGestureRecognizer) {
        let t = g.translation(in: view); g.setTranslation(.zero, in: view)
        Desktop.shared.view?.scroll(t.x / 30, t.y / 30)
    }
    @objc private func tapped() { Desktop.shared.view?.click() }
    @objc private func dragged(_ g: UILongPressGestureRecognizer) {
        let p = g.location(in: view), k = CGFloat(Prefs.mouseSpeed) * 1.1
        switch g.state {
        case .began: lastDrag = p; Desktop.shared.view?.mouseDown()
        case .changed: Desktop.shared.view?.moveCursor((p.x - lastDrag.x) * k, -(p.y - lastDrag.y) * k); lastDrag = p
        default: Desktop.shared.view?.mouseUp()
        }
    }
}
