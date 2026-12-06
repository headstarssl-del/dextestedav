import UIKit
import PhotosUI

final class KeyCatcher: UIView, UIKeyInput {
    private let empty = UIView()
    override var canBecomeFirstResponder: Bool { true }
    override var inputView: UIView? { empty }
    var hasText: Bool { true }
    func insertText(_ t: String) { t == "\n" ? Desktop.shared.view?.enter() : Desktop.shared.view?.type(t) }
    func deleteBackward() { Desktop.shared.view?.backspace() }
}

final class PhoneViewController: UIViewController, PHPickerViewControllerDelegate {
    private let keys = KeyCatcher(), status = UILabel(), icon = UIImageView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGroupedBackground
        view.addSubview(keys)

        let title = UILabel(); title.text = "Desk"; title.font = .systemFont(ofSize: 34, weight: .bold)
        icon.contentMode = .scaleAspectFit; icon.setContentHuggingPriority(.required, for: .horizontal)
        status.font = .preferredFont(forTextStyle: .headline)
        let row = UIStackView(arrangedSubviews: [icon, status]); row.spacing = 12; row.alignment = .center
        row.isLayoutMarginsRelativeArrangement = true; row.layoutMargins = UIEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
        let card = UIView(); card.backgroundColor = .secondarySystemGroupedBackground
        card.layer.cornerRadius = 14; card.layer.cornerCurve = .continuous
        card.addSubview(row); row.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([row.topAnchor.constraint(equalTo: card.topAnchor), row.bottomAnchor.constraint(equalTo: card.bottomAnchor),
                                     row.leadingAnchor.constraint(equalTo: card.leadingAnchor), row.trailingAnchor.constraint(equalTo: card.trailingAnchor)])

        let caption = UILabel(); caption.text = "FUNDO DE ECRÃ"; caption.font = .preferredFont(forTextStyle: .footnote); caption.textColor = .secondaryLabel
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
        let hint = UILabel(); hint.numberOfLines = 0; hint.font = .preferredFont(forTextStyle: .footnote); hint.textColor = .secondaryLabel
        hint.text = "Liga o ecrã por HDMI e o rato e teclado ao iPhone. Mantém esta app aberta e o iPhone desbloqueado."

        let stack = UIStackView(arrangedSubviews: [title, card, caption, swatches, pick, hint])
        stack.axis = .vertical; stack.spacing = 14; stack.setCustomSpacing(24, after: card)
        stack.translatesAutoresizingMaskIntoConstraints = false; view.addSubview(stack)
        NSLayoutConstraint.activate([stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
                                     stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
                                     stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20)])
        view.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(focusKeys)))
        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(refresh), name: .displayChanged, object: nil)
        nc.addObserver(self, selector: #selector(focusKeys), name: UIApplication.didBecomeActiveNotification, object: nil)
        refresh()
    }
    override func viewDidAppear(_ a: Bool) { super.viewDidAppear(a); focusKeys() }
    @objc private func focusKeys() { keys.becomeFirstResponder() }
    @objc private func swatch(_ g: UITapGestureRecognizer) { if let v = g.view { Wallpaper.choose(v.tag) } }
    @objc private func refresh() {
        let on = Desktop.shared.view != nil
        icon.image = UIImage(systemName: "display", withConfiguration: UIImage.SymbolConfiguration(pointSize: 28))
        icon.tintColor = on ? .systemGreen : .secondaryLabel
        status.text = on ? "Ecrã externo ligado" : "Liga um ecrã por HDMI"
    }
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
