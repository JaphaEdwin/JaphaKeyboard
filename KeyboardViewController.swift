import UIKit

// Add to a Custom Keyboard Extension target in Xcode.
final class KeyboardViewController: UIInputViewController {
    private let preview = UILabel()
    private let status = UILabel()
    private let root = UIStackView()
    private var pending: Task<Void, Never>?
    private var generation = 0
    private var typed = ""
    private var translated = ""
    private var reverse = false
    private var live = false
    private var shifted = false
    private var accents = false
    override func viewDidLoad() {
        super.viewDidLoad()
        root.axis = .vertical; root.spacing = 5
        root.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(root)
        NSLayoutConstraint.activate([root.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 5), root.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -5), root.topAnchor.constraint(equalTo: view.topAnchor, constant: 5), root.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -5)])
        rebuild()
    }
    private func button(_ title: String, _ action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system); b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 17)
        b.backgroundColor = .secondarySystemGroupedBackground; b.layer.cornerRadius = 6
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return b
    }
    private func row(_ buttons: [UIButton]) {
        let r = UIStackView(arrangedSubviews: buttons); r.axis = .horizontal; r.spacing = 4; r.distribution = .fillEqually
        r.heightAnchor.constraint(greaterThanOrEqualToConstant: 36).isActive = true; root.addArrangedSubview(r)
    }
    private func rebuild() {
        for v in root.arrangedSubviews { root.removeArrangedSubview(v); v.removeFromSuperview() }
        preview.numberOfLines = 2; preview.font = .systemFont(ofSize: 16, weight: .medium)
        preview.text = translated.isEmpty ? "French translation appears here" : translated
        status.font = .systemFont(ofSize: 11); status.numberOfLines = 2
        status.text = live ? "Online translation on • text sent to MyMemory" : "Online translation off • tap Live to opt in"
        root.addArrangedSubview(preview); root.addArrangedSubview(status)
        row([button(reverse ? "FR → EN" : "EN → FR") { [weak self] in guard let self else { return }; self.reverse.toggle(); self.invalidate(); self.rebuild(); self.schedule() }, button(live ? "Live: ON" : "Live: OFF") { [weak self] in guard let self else { return }; self.live.toggle(); self.invalidate(); self.rebuild(); self.schedule() }, button("Use") { [weak self] in self?.apply() }])
        let rows = accents ? ["éèêëàâçùû", "îïôœü0123", "456789.,?!"] : ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
        for letters in rows { row(letters.map { c in let s = shifted ? String(c).uppercased() : String(c); return button(s) { [weak self] in self?.insert(s) } }) }
        row([button("🌐") { [weak self] in self?.reset(); self?.advanceToNextInputMode() }, button("⇧") { [weak self] in guard let self else { return }; self.shifted.toggle(); self.rebuild() }, button("é123") { [weak self] in guard let self else { return }; self.accents.toggle(); self.rebuild() }, button("space") { [weak self] in self?.insert(" ") }, button("⌫") { [weak self] in self?.erase() }, button("↵") { [weak self] in self?.textDocumentProxy.insertText("\n"); self?.reset() }])
    }
    private func invalidate() { generation += 1; pending?.cancel(); translated = ""; preview.text = "…" }
    private func reset() { typed = ""; invalidate(); preview.text = "Type to translate" }
    private func insert(_ s: String) { textDocumentProxy.insertText(s); typed += s; schedule() }
    private func erase() { textDocumentProxy.deleteBackward(); if !typed.isEmpty { typed.removeLast() }; schedule() }
    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        if !typed.isEmpty && !(textDocumentProxy.documentContextBeforeInput?.hasSuffix(typed) ?? false) { reset() }
    }
    private func schedule() {
        invalidate()
        let text = typed, id = generation, pair = reverse ? "fr|en" : "en|fr"
        guard live, hasFullAccess else { preview.text = "Enable Live and Full Access for translation"; return }
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { preview.text = "Type to translate"; return }
        guard text.utf8.count <= 500 else { preview.text = "Start a shorter phrase (500-byte limit)"; return }
        pending = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: 700_000_000)
                var url = URLComponents(string: "https://api.mymemory.translated.net/get")!
                url.queryItems = [URLQueryItem(name: "q", value: text), URLQueryItem(name: "langpair", value: pair)]
                let (data, response) = try await URLSession.shared.data(from: url.url!)
                guard !Task.isCancelled, let self, self.generation == id else { return }
                guard (response as? HTTPURLResponse)?.statusCode == 200, let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any], obj["responseStatus"] as? Int == 200, let result = obj["responseData"] as? [String: Any], let value = result["translatedText"] as? String else { self.preview.text = "Translation unavailable or limit reached"; return }
                self.translated = value; self.preview.text = value
            } catch { if !Task.isCancelled, let self, self.generation == id { self.preview.text = "Translation unavailable" } }
        }
    }
    private func apply() {
        guard !translated.isEmpty, !typed.isEmpty, textDocumentProxy.selectedText == nil, textDocumentProxy.documentContextBeforeInput?.hasSuffix(typed) == true else { return }
        let value = translated
        for _ in typed { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(value); reset()
    }
    override func viewWillDisappear(_ animated: Bool) { super.viewWillDisappear(animated); reset() }
}
