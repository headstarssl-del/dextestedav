import UIKit
import WebKit

enum Kind { case browser, files, trash, notes, pdf, calc, settings, search }

func findScroll(_ v: UIView) -> UIScrollView? {
    if let s = v as? UIScrollView, s.contentSize.height > 0 { return s }
    for c in v.subviews { if let s = findScroll(c) { return s } }
    return nil
}

/// Janela base: barra de título com botões, sombra, cantos suaves e ganchos de rato/teclado.
class DeskWindow: UIView {
    let kind: Kind
    var appName: String { "" }
    let content = UIView(), bar = UIView(), body = UIView(), titleLabel = UILabel()
    private(set) var lights: [Tappable] = []
    private(set) var barButtons: [Tappable] = []
    var onClose: (() -> Void)?, onMinimize: (() -> Void)?, onZoom: (() -> Void)?
    var minimized = false, snapped = false
    var restoreFrame: CGRect?
    var barButtonsEnd: CGFloat { 96 + CGFloat(barButtons.count) * 34 }

    init(kind: Kind, frame: CGRect) {
        self.kind = kind
        super.init(frame: frame)
        overrideUserInterfaceStyle = .dark
        layer.shadowOpacity = 0.45; layer.shadowRadius = 30; layer.shadowOffset = CGSize(width: 0, height: 14)
        content.layer.cornerRadius = 14; content.layer.cornerCurve = .continuous; content.clipsToBounds = true
        content.backgroundColor = UIColor(white: 0.1, alpha: 1); bar.backgroundColor = UIColor(white: 0.17, alpha: 1)
        titleLabel.font = .systemFont(ofSize: 14, weight: .semibold); titleLabel.textColor = .white; titleLabel.textAlignment = .center
        addSubview(content); content.addSubview(body); content.addSubview(bar); bar.addSubview(titleLabel)
        lights = [UIColor.systemRed, .systemYellow, .systemGreen].map { c in
            let t = Tappable(); let d = UIView(frame: CGRect(x: 3, y: 3, width: 12, height: 12))
            d.backgroundColor = c; d.layer.cornerRadius = 6; t.addSubview(d); bar.addSubview(t); return t }
        lights[0].onTap = { [weak self] in self?.onClose?() }
        lights[1].onTap = { [weak self] in self?.onMinimize?() }
        lights[2].onTap = { [weak self] in self?.onZoom?() }
    }
    required init?(coder: NSCoder) { fatalError() }

    @discardableResult func addBarButton(_ symbol: String, _ act: @escaping () -> Void) -> Tappable {
        let t = Tappable(); t.onTap = act
        let i = UIImageView(image: UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold)))
        i.tintColor = .lightGray; i.contentMode = .center; i.frame = CGRect(x: 0, y: 0, width: 28, height: 28)
        t.addSubview(i); bar.addSubview(t); barButtons.append(t); return t
    }
    func tint(_ b: Tappable, _ on: Bool) { (b.subviews.first as? UIImageView)?.tintColor = on ? .systemBlue : .lightGray }

    override func layoutSubviews() {
        super.layoutSubviews()
        content.frame = bounds
        bar.frame = CGRect(x: 0, y: 0, width: bounds.width, height: 52)
        body.frame = CGRect(x: 0, y: 52, width: bounds.width, height: max(0, bounds.height - 52))
        for (i, l) in lights.enumerated() { l.frame = CGRect(x: 14 + CGFloat(i) * 24, y: 17, width: 18, height: 18) }
        for (i, b) in barButtons.enumerated() { b.frame = CGRect(x: 96 + CGFloat(i) * 34, y: 12, width: 28, height: 28) }
        titleLabel.frame = CGRect(x: barButtonsEnd + 8, y: 0, width: max(60, bounds.width - barButtonsEnd - 24), height: 52)
    }

    // Ganchos
    func blur() {}
    func contentClick(_ p: CGPoint) {}
    func contentDrag(_ p: CGPoint) {}
    func contentUp() {}
    func keyType(_ s: String) {}
    func keyBackspace() {}
    func keyEnter() {}
    func keySpecial(_ k: String) {}
    func scrolled(_ x: CGFloat, _ y: CGFloat) {}
    func openFile(_ u: URL) {}
}

final class BrowserWindow: DeskWindow {
    override var appName: String { "Navegador" }
    let web: WKWebView
    private let address = Tappable(), addressLabel = UILabel()
    private var typed = "", editing = false, webFocus = false
    private var obs: NSKeyValueObservation?

    // Cliques completos, escrita e teclas especiais injetados nas páginas. k = escala entre pontos do ecrã e px CSS.
    private static let js = #"""
    window.__dk={
    click:function(x,y,w){var k=w?window.innerWidth/w:1;x=x*k;y=y*k;var e=document.elementFromPoint(x,y);if(!e)return;
     var o={bubbles:true,cancelable:true,clientX:x,clientY:y,view:window,button:0};
     ['pointerdown','mousedown'].forEach(function(t){e.dispatchEvent(new MouseEvent(t,o))});
     var f=e.closest('input,textarea,select,[contenteditable],button,a')||e;if(f.focus)f.focus();
     ['pointerup','mouseup','click'].forEach(function(t){e.dispatchEvent(new MouseEvent(t,o))});},
    set:function(a,v,p){Object.getOwnPropertyDescriptor(a.tagName=='INPUT'?HTMLInputElement.prototype:HTMLTextAreaElement.prototype,'value').set.call(a,v);
     try{a.setSelectionRange(p,p)}catch(x){}a.dispatchEvent(new InputEvent('input',{bubbles:true}));},
    type:function(s){var a=document.activeElement;if(!a)return;
     if(a.tagName=='INPUT'||a.tagName=='TEXTAREA'){var st=a.selectionStart==null?a.value.length:a.selectionStart,en=a.selectionEnd==null?st:a.selectionEnd;
      this.set(a,a.value.slice(0,st)+s+a.value.slice(en),st+s.length);}else document.execCommand('insertText',false,s);},
    del:function(){var a=document.activeElement;if(!a)return;
     if(a.tagName=='INPUT'||a.tagName=='TEXTAREA'){var st=a.selectionStart==null?a.value.length:a.selectionStart,en=a.selectionEnd==null?st:a.selectionEnd;
      if(st==en&&st>0)st--;this.set(a,a.value.slice(0,st)+a.value.slice(en),st);}else document.execCommand('delete');},
    enter:function(){var a=document.activeElement;
     if(a&&a.form&&a.tagName!='TEXTAREA'){a.form.requestSubmit?a.form.requestSubmit():a.form.submit();}
     else if(a&&a.tagName=='TEXTAREA'){this.type('\n');}else{this.key('Enter');}},
    key:function(k){var a=document.activeElement||document.body;var c={Enter:13,Tab:9,Escape:27,ArrowLeft:37,ArrowUp:38,ArrowRight:39,ArrowDown:40}[k]||0;
     ['keydown','keyup'].forEach(function(t){a.dispatchEvent(new KeyboardEvent(t,{key:k,code:k,keyCode:c,which:c,bubbles:true}))});
     if(k=='ArrowDown')window.scrollBy(0,60);if(k=='ArrowUp')window.scrollBy(0,-60);}
    };
    """#

    private static func q(_ s: String) -> String {
        let d = (try? JSONSerialization.data(withJSONObject: [s])) ?? Data()
        return String(String(data: d, encoding: .utf8)?.dropFirst().dropLast() ?? "\"\"")
    }

    init(frame: CGRect) {
        let cfg = WKWebViewConfiguration(); cfg.defaultWebpagePreferences.preferredContentMode = .desktop
        cfg.userContentController.addUserScript(WKUserScript(source: BrowserWindow.js, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        web = WKWebView(frame: .zero, configuration: cfg)
        super.init(kind: .browser, frame: frame)
        web.uiDelegate = self
        body.addSubview(web)
        addBarButton("chevron.left") { [weak self] in self?.web.goBack() }
        addBarButton("chevron.right") { [weak self] in self?.web.goForward() }
        addBarButton("arrow.clockwise") { [weak self] in self?.web.reload() }
        address.backgroundColor = UIColor(white: 0.26, alpha: 1); address.layer.cornerRadius = 9; address.layer.cornerCurve = .continuous
        address.onTap = { [weak self] in self?.editing = true; self?.typed = ""; self?.webFocus = false; self?.refresh() }
        addressLabel.font = .systemFont(ofSize: 13); addressLabel.textColor = .white
        address.addSubview(addressLabel); bar.addSubview(address)
        obs = web.observe(\.url) { [weak self] _, _ in self?.refresh() }
        refresh()
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        web.frame = body.bounds
        address.frame = CGRect(x: barButtonsEnd + 8, y: 11, width: max(100, bounds.width - barButtonsEnd - 24), height: 30)
        addressLabel.frame = address.bounds.insetBy(dx: 10, dy: 0)
    }

    private func refresh() {
        addressLabel.textAlignment = editing ? .left : .center
        addressLabel.text = editing ? typed + "│" : (web.url?.host ?? "Pesquisar ou escrever endereço")
    }

    func load(_ s: String) {
        let t = s.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return }
        var u: URL?
        if t.contains(".") && !t.contains(" ") { u = URL(string: t.hasPrefix("http") ? t : "https://" + t) }
        if u == nil { u = URL(string: "https://www.google.com/search?q=" + (t.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")) }
        if let u { web.load(URLRequest(url: u)) }
    }
    override func openFile(_ u: URL) { web.loadFileURL(u, allowingReadAccessTo: FileStore.docs) }

    override func blur() { if editing { editing = false; refresh() }; webFocus = false }
    override func contentClick(_ p: CGPoint) {
        let q = web.convert(p, from: self)
        guard web.bounds.contains(q) else { return }
        webFocus = true
        web.evaluateJavaScript("__dk.click(\(q.x),\(q.y),\(web.bounds.width))")
    }
    override func keyType(_ s: String) {
        if editing { typed += s; refresh() } else if webFocus { web.evaluateJavaScript("__dk.type(\(BrowserWindow.q(s)))") }
    }
    override func keyBackspace() {
        if editing { _ = typed.popLast(); refresh() } else if webFocus { web.evaluateJavaScript("__dk.del()") }
    }
    override func keyEnter() {
        if editing { editing = false; load(typed); refresh(); webFocus = true } else if webFocus { web.evaluateJavaScript("__dk.enter()") }
    }
    override func keySpecial(_ k: String) { if !editing { web.evaluateJavaScript("__dk.key('\(k)')") } }
    override func scrolled(_ x: CGFloat, _ y: CGFloat) { web.evaluateJavaScript("window.scrollBy(\(-x * 30),\(-y * 30))") }
}

extension BrowserWindow: WKUIDelegate {
    // Links que abrem em "nova janela" abrem aqui; alertas fecham sozinhos
    func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        w.load(a.request); return nil
    }
    func webView(_ w: WKWebView, runJavaScriptAlertPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo, completionHandler: @escaping () -> Void) { completionHandler() }
    func webView(_ w: WKWebView, runJavaScriptConfirmPanelWithMessage m: String, initiatedByFrame f: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) { completionHandler(true) }
}
