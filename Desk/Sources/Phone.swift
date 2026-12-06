import UIKit
import PhotosUI
import GameController
import UniformTypeIdentifiers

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
        let i = UIImageView(image: UIImage(systemName: symbol)); i.tintColor = .label; i.contentMode = .scaleAspectFit
        i.widthAnchor.constraint(equalToConstant: 28).isActive = true
        let t = UILabel(); t.text = title
        value.font = .preferredFont(forTextStyle: .subheadline); value.textColor = .secondaryLabel; value.textAlignment = .right
        dot.layer.cornerRadius = 4
        dot.widthAnchor.constraint(equalToConstant: 8).isActive = true; dot.heightAnchor.constraint(equalToConstant: 8).isActive = true
        [i, t, value, dot].forEach { addArrangedSubview($0) }
    }
    required init(coder: NSCoder) { fatalError() }
    func set(_ v: String, _ on: Bool) { value.text = v; dot.backgroundColor = on ? .systemGreen : .systemGray3 }
}

final class PhoneViewController: UIViewController, PHPickerViewControllerDelegate, UIDocumentPickerDelegate {
    private let keys = KeyCatcher()
    private let rowScreen = HubRow("display", "Ecrã externo"), rowMouse = HubRow("computermouse.fill", "Rato"), rowKeys = HubRow("keyboard", "Teclado")
    private let hint = UILabel()
    private var lastHover: CGPoint?

    private func caption(_ s: String) -> UILabel {
        let l = UILabel(); l.text = s; l.font = .preferredFont(forTextStyle: .footnote); l.textColor = .secondaryLabel; return l
    }
    private func modeButton(_ title: String, _ symbol: String, _ vc: @escaping () -> UIViewController) -> UIButton {
        var c = UIButton.Configuration.tinted(); c.title = title; c.image = UIImage(systemName: symbol)
        c.imagePadding = 8; c.cornerStyle = .large; c.buttonSize = .large
        return UIButton(configuration: c, primaryAction: UIAction { [weak self] _ in
            let v = vc(); v.modalPresentationStyle = .overFullScreen; v.modalTransitionStyle = .crossDissolve
            self?.present(v, animated: true) })
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGroupedBackground
        view.addSubview(keys)

        let title = UILabel(); title.text = "Desk"; title.font = .systemFont(ofSize: 34, weight: .bold)
        let hub = UIStackView(arrangedSubviews: [rowScreen, rowMouse, rowKeys]); hub.axis = .vertical; hub.spacing = 14
        hub.isLayoutMarginsRelativeArrangement = true; hub.layoutMargins = UIEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        let card = UIView(); card.backgroundColor = .secondarySystemGroupedBackground
        card.layer.cornerRadius = 14; card.layer.cornerCurve = .continuous
        card.addSubview(hub); hub.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([hub.topAnchor.constraint(equalTo: card.topAnchor), hub.bottomAnchor.constraint(equalTo: card.bottomAnchor),
                                     hub.leadingAnchor.constraint(equalTo: card.leadingAnchor), hub.trailingAnchor.constraint(equalTo: card.trailingAnchor)])
        hint.numberOfLines = 0; hint.font = .preferredFont(forTextStyle: .footnote); hint.textColor = .secondaryLabel

        let modes = UIStackView(arrangedSubviews: [modeButton("Trackpad", "hand.point.up.left.fill") { TrackpadViewController() },
                                                   modeButton("Teclado", "keyboard.fill") { KeyboardViewController() }])
        modes.spacing = 10; modes.distribution = .fillEqually

        let swatches = UIStackView(); swatches.spacing = 10; swatches.distribution = .fillEqually
        for (i, p) in Wallpaper.presets.enumerated() {
            let t = Tappable(); t.layer.cornerRadius = 10; t.layer.cornerCurve = .continuous; t.clipsToBounds = true
            let iv = UIImageView(image: Wallpaper.gradient(p.1)); iv.contentMode = .scaleAspectFill; iv.frame = CGRect(x: 0, y: 0, width: 200, height: 200)
            iv.autoresizingMask = [.flexibleWidth, .flexibleHeight]; t.addSubview(iv)
            t.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(swatch(_:)))); t.tag = i
            t.heightAnchor.constraint(equalToConstant: 44).isActive = true
            swatches.addArrangedSubview(t)
        }
        var cfg = UIButton.Configuration.filled(); cfg.title = "Escolher foto…"; cfg.image = UIImage(systemName: "photo.on.rectangle")
        cfg.imagePadding = 8; cfg.cornerStyle = .large
        let pick = UIButton(configuration: cfg, primaryAction: UIAction { [weak self] _ in self?.pickPhoto() })

        let stack = UIStackView(arrangedSubviews: [title, caption("DISPOSITIVOS"), card, hint, caption("CONTROLO"), modes, caption("FUNDO DE ECRÃ"), swatches, pick])
        stack.axis = .vertical; stack.spacing = 12
        stack.setCustomSpacing(4, after: title); stack.setCustomSpacing(20, after: hint); stack.setCustomSpacing(20, after: modes)
        stack.translatesAutoresizingMaskIntoConstraints = false; view.addSubview(stack)
        NSLayoutConstraint.activate([stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
                                     stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
                                     stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20)])

        view.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(focusKeys)))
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
        Desktop.shared.importFiles = { [weak self] in self?.importFiles() }
        refresh()
    }

    override func viewDidAppear(_ a: Bool) { super.viewDidAppear(a); focusKeys() }
    @objc private func focusKeys() { keys.becomeFirstResponder() }
    @objc private func swatch(_ g: UITapGestureRecognizer) { if let v = g.view { Wallpaper.choose(v.tag) } }

    @objc private func hovered(_ g: UIHoverGestureRecognizer) {
        let p = g.location(in: view)
        if g.state == .changed, let l = lastHover, !Input.gcActive {
            Desktop.shared.view?.moveCursor((p.x - l.x) * 1.6, -(p.y - l.y) * 1.6)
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
        rowScreen.set(ext ? "Ligado" : "Sem HDMI", ext)
        rowMouse.set(mice.isEmpty ? "Não detetado" : (mice.first?.vendorName ?? "Ligado"), !mice.isEmpty)
        rowKeys.set(kb ? "Ligado" : "Não detetado", kb)
        hint.text = mice.isEmpty ? "Rato USB não detetado? Liga o AssistiveTouch em Definições → Acessibilidade → Toque → AssistiveTouch (o iPhone só aceita ratos com ele ligado). Entretanto usa o Trackpad." : nil
        hint.isHidden = !mice.isEmpty
    }

    private func importFiles() {
        let p = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: true)
        p.allowsMultipleSelection = true; p.delegate = self
        var top: UIViewController = self
        while let n = top.presentedViewController { top = n }
        top.present(p, animated: true)
    }
    func documentPicker(_ c: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        for u in urls {
            let d = FileStore.importTarget.appendingPathComponent(u.lastPathComponent)
            try? FileManager.default.removeItem(at: d); try? FileManager.default.copyItem(at: u, to: d)
        }
        NotificationCenter.default.post(name: .filesChanged, object: nil)
        focusKeys()
    }
    func documentPickerWasCancelled(_ c: UIDocumentPickerViewController) { focusKeys() }

    private func pickPhoto() {
        var c = PHPickerConfiguration(); c.filter = .images; c.selectionLimit = 1
        let p = PHPickerViewController(configuration: c); p.delegate = self; present(p, animated: true)
    }
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true) { self.focusKeys() }
        results.first?.itemProvider.loadObject(ofClass: UIImage.self) { o, _ in
            if let i = o as? UIImage { DispatchQueue.main.async { Wallpaper.set(i) } }
        }
    }
}

// MARK: - Ecrãs inteiros

private func closeButton(_ vc: UIViewController) -> UIButton {
    var c = UIButton.Configuration.tinted(); c.title = "Fechar"; c.image = UIImage(systemName: "xmark"); c.imagePadding = 6; c.cornerStyle = .capsule
    return UIButton(configuration: c, primaryAction: UIAction { [weak vc] _ in vc?.dismiss(animated: true) { NotificationCenter.default.post(name: .refocusKeys, object: nil) } })
}

final class TrackpadViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(white: 0.08, alpha: 1)
        let l = UILabel(); l.text = "Desliza para mover\nToca para clicar\nDois dedos para fazer scroll"
        l.numberOfLines = 0; l.textAlignment = .center; l.textColor = UIColor(white: 1, alpha: 0.35); l.font = .systemFont(ofSize: 17, weight: .medium)
        let x = closeButton(self)
        [l, x].forEach { $0.translatesAutoresizingMaskIntoConstraints = false; view.addSubview($0) }
        NSLayoutConstraint.activate([l.centerXAnchor.constraint(equalTo: view.centerXAnchor), l.centerYAnchor.constraint(equalTo: view.centerYAnchor),
                                     x.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12), x.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16)])
        let move = UIPanGestureRecognizer(target: self, action: #selector(moved(_:))); move.maximumNumberOfTouches = 1
        let scroll = UIPanGestureRecognizer(target: self, action: #selector(scrolled(_:))); scroll.minimumNumberOfTouches = 2; scroll.maximumNumberOfTouches = 2
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped))
        let hold = UILongPressGestureRecognizer(target: self, action: #selector(dragged(_:))); hold.minimumPressDuration = 0.35; hold.allowableMovement = 10000
        [move, scroll, tap, hold].forEach { view.addGestureRecognizer($0) }
    }
    @objc private func moved(_ g: UIPanGestureRecognizer) {
        let t = g.translation(in: view); g.setTranslation(.zero, in: view)
        let k = 1.4 + min(hypot(t.x, t.y) / 8, 2.5)
        Desktop.shared.view?.moveCursor(t.x * k, -t.y * k)
    }
    @objc private func scrolled(_ g: UIPanGestureRecognizer) {
        let t = g.translation(in: view); g.setTranslation(.zero, in: view)
        Desktop.shared.view?.scroll(t.x / 30, t.y / 30)
    }
    @objc private func tapped() { Desktop.shared.view?.click() }
    private var lastDrag = CGPoint.zero
    @objc private func dragged(_ g: UILongPressGestureRecognizer) {   // toque longo + arrastar = arrastar janelas
        let p = g.location(in: view)
        switch g.state {
        case .began: lastDrag = p; Desktop.shared.view?.mouseDown()
        case .changed: Desktop.shared.view?.moveCursor((p.x - lastDrag.x) * 1.8, -(p.y - lastDrag.y) * 1.8); lastDrag = p
        default: Desktop.shared.view?.mouseUp()
        }
    }
}

final class KeyboardViewController: UIViewController {
    private let keys = KeyCatcher()
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(white: 0.08, alpha: 1)
        keys.systemKeyboard = true; view.addSubview(keys)
        let l = UILabel(); l.text = "O teclado do iPhone escreve\nno ecrã externo"; l.numberOfLines = 0; l.textAlignment = .center
        l.textColor = UIColor(white: 1, alpha: 0.35); l.font = .systemFont(ofSize: 17, weight: .medium)
        let x = closeButton(self)
        [l, x].forEach { $0.translatesAutoresizingMaskIntoConstraints = false; view.addSubview($0) }
        NSLayoutConstraint.activate([l.centerXAnchor.constraint(equalTo: view.centerXAnchor), l.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -80),
                                     x.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12), x.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16)])
    }
    override func viewDidAppear(_ a: Bool) { super.viewDidAppear(a); keys.becomeFirstResponder() }
}
