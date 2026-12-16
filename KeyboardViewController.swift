import UIKit
#if canImport(Translation)
import Translation
#endif

final class KeyboardViewController: UIInputViewController {
    private let preview = UILabel()
    private let detail = UILabel()
    private let use = UIButton(type: .system)
    private let direction = UIButton(type: .system)
    private let liveButton = UIButton(type: .system)
    private let keys = UIStackView()
    private var letterKeys: [(UIButton, String)] = []
    private var shiftKey: UIButton?
    private var shifted = false
    private var caps = false
    private var lastShift = Date.distantPast
    private var symbols = 0
    private var live = true
    private var online = false
    private let checker = UITextChecker()
    private var suggestionWork: DispatchWorkItem?
    private var inputWork: DispatchWorkItem?
    private var suggestionSource = ""
    private var suggestionCache: [String: [String]] = [:]
        private let suggestions = UIStackView()
    private var suggestionButtons: [UIButton] = []
    private var reverse = false
    private var typed = ""
    private var translated = ""
    private var translatedSource = ""
    private var generation = 0
    private var pending: Task<Void, Never>?
    private var cache: [String: String] = [:]
    private var isApplyingInput = false
    private var deleteTimer: Timer?
    
    private let session = URLSession(configuration: {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 8
        c.timeoutIntervalForResource = 12
        return c
    }())
    private let phrases = [
        "hello": "Bonjour", "good morning": "Bonjour", "good evening": "Bonsoir",
        "thank you": "Merci", "thank you very much": "Merci beaucoup",
        "my name": "Mon nom", "how are you": "Comment vas-tu ?",
        "i don't understand": "Je ne comprends pas.",
        "i am learning french": "J'apprends le français.",
        "how much does this cost": "Combien ça coûte ?",
        "see you tomorrow": "À demain !", "please": "S'il vous plaît",
        "yes": "Oui", "no": "Non", "excuse me": "Excusez-moi.",
        "i need help": "J'ai besoin d'aide."
    ]
    private func adaptive(_ light: UIColor, _ dark: UIColor) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? dark : light }
    }
    private var keyColor: UIColor { adaptive(.white, UIColor(white: 0.34, alpha: 1)) }
    private var specialColor: UIColor { adaptive(UIColor(red: 0.69, green: 0.72, blue: 0.77, alpha: 1), UIColor(white: 0.23, alpha: 1)) }
    override func viewDidLoad() {
        super.viewDidLoad()
        live = UserDefaults.standard.object(forKey: "japha.live") as? Bool ?? true
        // Online fallback remains opt-in for each keyboard session.
        online = false
        view.backgroundColor = adaptive(UIColor(red: 0.82, green: 0.84, blue: 0.87, alpha: 1), UIColor(white: 0.12, alpha: 1))
        let root = UIStackView()
        root.axis = .vertical; root.spacing = 8
        root.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(root)
        let height = view.heightAnchor.constraint(equalToConstant: 340)
        height.priority = UILayoutPriority(999)
        NSLayoutConstraint.activate([height, root.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 4), root.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -4), root.topAnchor.constraint(equalTo: view.topAnchor, constant: 6), root.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -5)])
        let bar = UIStackView()
        bar.axis = .horizontal; bar.spacing = 8; bar.alignment = .center
        bar.isLayoutMarginsRelativeArrangement = true
        bar.layoutMargins = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        bar.backgroundColor = adaptive(UIColor(white: 0.96, alpha: 1), UIColor(white: 0.20, alpha: 1))
        bar.layer.cornerRadius = 12
        bar.heightAnchor.constraint(equalToConstant: 56).isActive = true
        configureControl(direction, title: "EN → FR") { [weak self] in
            guard let self else { return }; self.reverse.toggle()
            self.direction.setTitle(self.reverse ? "FR → EN" : "EN → FR", for: .normal); self.schedule()
        }
        direction.widthAnchor.constraint(equalToConstant: 58).isActive = true
        configureControl(liveButton, title: live ? "Live on" : "Live off") { [weak self] in
            guard let self else { return }; self.live.toggle()
            UserDefaults.standard.set(self.live, forKey: "japha.live")
            self.liveButton.setTitle(self.live ? "Live on" : "Live off", for: .normal); self.schedule()
        }
        liveButton.widthAnchor.constraint(equalToConstant: 50).isActive = true
        configureControl(use, title: "Use") { [weak self] in self?.apply() }
        use.widthAnchor.constraint(equalToConstant: 39).isActive = true
        let labels = UIStackView(arrangedSubviews: [preview, detail])
        labels.axis = .vertical; labels.spacing = 2
        preview.font = .systemFont(ofSize: 15, weight: .semibold)
        preview.numberOfLines = 2; preview.lineBreakMode = .byTruncatingTail
        detail.font = .systemFont(ofSize: 10, weight: .medium); detail.textColor = .secondaryLabel
        detail.lineBreakMode = .byTruncatingTail
        labels.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        for v in [direction, labels, use, liveButton] { bar.addArrangedSubview(v) }
        root.addArrangedSubview(bar)
        liveButton.menu = UIMenu(children: [
            UIAction(title: "Offline first (private)") { [weak self] _ in self?.online = false; self?.live = true; UserDefaults.standard.set(true, forKey: "japha.live"); self?.liveButton.setTitle("Live on", for: .normal); self?.schedule() },
            UIAction(title: "Allow MyMemory online fallback") { [weak self] _ in self?.online = true; self?.live = true; UserDefaults.standard.set(true, forKey: "japha.live"); self?.liveButton.setTitle("Live on", for: .normal); self?.schedule() },
            UIAction(title: "Pause translation") { [weak self] _ in self?.live = false; self?.online = false; UserDefaults.standard.set(false, forKey: "japha.live"); self?.liveButton.setTitle("Live off", for: .normal); self?.schedule() }
        ])
        liveButton.showsMenuAsPrimaryAction = true
        suggestions.axis = .horizontal; suggestions.distribution = .fillEqually; suggestions.spacing = 4
        suggestions.heightAnchor.constraint(equalToConstant: 30).isActive = true
        for i in 0..<3 {
            let b = UIButton(type: .system)
            b.titleLabel?.font = .systemFont(ofSize: 15, weight: .medium)
            b.titleLabel?.lineBreakMode = .byTruncatingTail
            b.addAction(UIAction { [weak self] _ in self?.acceptSuggestion(i) }, for: .touchUpInside)
            suggestions.addArrangedSubview(b); suggestionButtons.append(b)
        }
        root.addArrangedSubview(suggestions)
        keys.axis = .vertical; keys.spacing = 9; keys.distribution = .fillEqually
        root.addArrangedSubview(keys)
        rebuildKeys()
        updatePreview("Type to translate", live ? "Live · Apple offline first" : "Tap Live to translate", ready: false)
        shifted = true; updateShift(); refreshSuggestions()
    }
    private func configureControl(_ b: UIButton, title: String, action: @escaping () -> Void) {
        b.setTitle(title, for: .normal); b.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
        b.tintColor = .systemBlue
        b.addAction(UIAction { _ in action() }, for: .touchUpInside)
    }
    private func key(_ title: String, special: Bool = false, icon: String? = nil, action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(icon == nil ? title : nil, for: .normal)
        if let icon { b.setImage(UIImage(systemName: icon, withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .medium)), for: .normal) }
        b.accessibilityLabel = title
        b.titleLabel?.font = .systemFont(ofSize: special ? 16 : 25, weight: .regular)
        b.tintColor = .label
        b.backgroundColor = special ? specialColor : keyColor
        b.layer.cornerRadius = 6
        b.layer.shadowColor = UIColor.black.cgColor; b.layer.shadowOpacity = 0.20
        b.layer.shadowOffset = CGSize(width: 0, height: 1); b.layer.shadowRadius = 0
        b.addAction(UIAction { [weak self] _ in
            action()
        }, for: .touchUpInside)
        b.addAction(UIAction { [weak b] _ in UIView.performWithoutAnimation { b?.alpha = 0.65 } }, for: .touchDown)
        b.addAction(UIAction { [weak b] _ in UIView.performWithoutAnimation { b?.alpha = 1 } }, for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit])
        return b
    }
    private func row(_ items: [(UIView, CGFloat)], inset: CGFloat = 0) {
        let r = UIStackView(); r.axis = .horizontal; r.spacing = 5
        r.isLayoutMarginsRelativeArrangement = true
        r.layoutMargins = UIEdgeInsets(top: 0, left: inset, bottom: 0, right: inset)
        for (v, _) in items { r.addArrangedSubview(v) }
        if let first = items.first {
            for (v, weight) in items.dropFirst() {
                v.widthAnchor.constraint(equalTo: first.0.widthAnchor, multiplier: weight / first.1).isActive = true
            }
        }
        keys.addArrangedSubview(r)
    }
    private func letter(_ s: String) -> UIButton {
        let b = key(s) { [weak self] in
            guard let self else { return }
            self.insert(self.shifted && self.symbols == 0 ? s.uppercased() : s)
            if self.shifted && !self.caps { self.shifted = false; self.updateShift() }
        }
        let variants: [String: String] = ["a":"àâäæ", "e":"éèêë", "i":"îï", "o":"ôöœ", "u":"ùûü", "c":"ç", "y":"ÿ"]
        if symbols == 0, let options = variants[s] {
            b.menu = UIMenu(children: options.map { ch in
                UIAction(title: String(ch)) { [weak self] _ in
                    guard let self else { return }
                    self.insert(self.shifted ? String(ch).uppercased() : String(ch))
                    if !self.caps { self.shifted = false; self.updateShift() }
                }
            })
        }
        letterKeys.append((b,s))
        return b
    }
    private func rebuildKeys() {
        deleteTimer?.invalidate(); deleteTimer = nil
        for v in keys.arrangedSubviews { keys.removeArrangedSubview(v); v.removeFromSuperview() }
        letterKeys.removeAll()
        let lines = symbols == 0 ? ["qwertyuiop","asdfghjkl","zxcvbnm"] : symbols == 1 ? ["1234567890","-/:;()$&@",".,?!'"] : ["éèêëàâçùû","îïôœüæÿ","«»…–_"]
        row(lines[0].map { (letter(String($0)), 1) })
        row(lines[1].map { (letter(String($0)), 1) }, inset: symbols == 0 ? 18 : 8)
        let shift = key(symbols == 0 ? "Shift" : symbols == 1 ? "éàç" : "123", special: true, icon: symbols == 0 ? "shift" : nil) { [weak self] in
            guard let self else { return }
            if self.symbols != 0 { self.symbols = self.symbols == 1 ? 2 : 1; self.rebuildKeys(); return }
            let now = Date()
            if now.timeIntervalSince(self.lastShift) < 0.32 { self.caps = true; self.shifted = true }
            else { self.caps = false; self.shifted.toggle() }
            self.lastShift = now; self.updateShift()
        }
        shiftKey = shift
        let del = key("Delete", special: true, icon: "delete.left") { [weak self] in self?.erase() }
        del.addAction(UIAction { [weak self] _ in
            self?.deleteTimer?.invalidate()
            self?.deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.38, repeats: false) { [weak self] _ in
                self?.erase()
                self?.deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.085, repeats: true) { [weak self] _ in self?.erase() }
            }
        }, for: .touchDown)
        del.addAction(UIAction { [weak self] _ in self?.deleteTimer?.invalidate(); self?.deleteTimer = nil }, for: [.touchUpInside, .touchUpOutside, .touchCancel, .touchDragExit])
        row([(shift,1.3)] + lines[2].map { (letter(String($0)), 1) } + [(del,1.3)])
        let numbers = key(symbols == 0 ? "123" : "ABC", special: true) { [weak self] in
            guard let self else { return }; self.symbols = self.symbols == 0 ? 1 : 0; self.rebuildKeys()
        }
        let globe = key("Next keyboard", special: true, icon: "globe") { [weak self] in self?.reset(); self?.advanceToNextInputMode() }
        let accent = key("éà", special: true) { [weak self] in
            guard let self else { return }; self.symbols = self.symbols == 2 ? 0 : 2; self.rebuildKeys()
        }
        let space = key("space") { [weak self] in self?.insert(" ") }
        space.titleLabel?.font = .systemFont(ofSize: 16)
        let enter = key("Return", special: true, icon: "return") { [weak self] in self?.insert("\n"); self?.reset() }
        row([(numbers,1.25),(globe,1),(accent,1),(space,4.4),(enter,1.8)])
        updateShift()
    }
    private func updateShift() {
        guard symbols == 0 else { return }
        for (b,s) in letterKeys { b.setTitle(shifted ? s.uppercased() : s, for: .normal) }
        shiftKey?.setImage(UIImage(systemName: caps ? "capslock.fill" : shifted ? "shift.fill" : "shift"), for: .normal)
    }
    private func updatePreview(_ text: String, _ note: String, ready: Bool) {
        preview.text = text; detail.text = note; use.isEnabled = ready
    }
    private func reset() {
        contextWork?.cancel()
        inputWork?.cancel(); suggestionWork?.cancel(); suggestionSource = ""
        pending?.cancel(); generation += 1; typed = ""; translated = ""; translatedSource = ""
        updatePreview("Type to translate", live ? "Live · Apple offline first" : "Tap Live to translate", ready: false)
        for b in suggestionButtons { b.setTitle(nil, for: .normal); b.isEnabled = false }
    }
    private func insert(_ s: String) {
        isApplyingInput = true; textDocumentProxy.insertText(s); typed += s; isApplyingInput = false
        if s == " " && !caps {
            let sentence = (textDocumentProxy.documentContextBeforeInput ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if let last = sentence.last, ".!?".contains(last) { shifted = true; updateShift() }
        }
        queueInputUpdates()
    }
    private func erase() {
        isApplyingInput = true; textDocumentProxy.deleteBackward(); if !typed.isEmpty { typed.removeLast() }; isApplyingInput = false
        queueInputUpdates()
    }
    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        guard !isApplyingInput, !typed.isEmpty else { return }
        // Host context is checked after typing settles, and again before replacement.
        queueContextCheck()
    }
    private var contextWork: DispatchWorkItem?
    private func queueContextCheck() {
        contextWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.isApplyingInput, !self.typed.isEmpty else { return }
            if !(self.textDocumentProxy.documentContextBeforeInput?.hasSuffix(self.typed) ?? false) { self.reset() }
        }
        contextWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: work)
    }
    private func queueInputUpdates() {
        // The host insertion is already complete. Cancel stale output immediately,
        // but perform dictionary lookups and preview updates only after a quiet interval.
        generation += 1; pending?.cancel(); translated = ""; translatedSource = ""
        if use.isEnabled { use.isEnabled = false }
        inputWork?.cancel(); suggestionWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.schedule() }
        inputWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.10, execute: work)
        let words = DispatchWorkItem { [weak self] in self?.refreshSuggestions() }
        suggestionWork = words
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28, execute: words)
    }
    private func currentWord() -> String {
        String(typed.split(whereSeparator: { !$0.isLetter && $0 != "'" && $0 != "’" }).last ?? "")
    }
    private func refreshSuggestions() {
        guard !suggestionButtons.isEmpty else { return }
        let word = currentWord()
        let active = typed.last?.isLetter == true
        var values: [String] = []
        suggestionSource = active ? word : ""
        let cacheKey = (reverse ? "fr|" : "en|") + word
        if active, let cached = suggestionCache[cacheKey] { values = cached }
        else if active && !word.isEmpty && word.count <= 32 {
            let lang = reverse ? "fr_FR" : "en_US"
            let range = NSRange(location: 0, length: word.utf16.count)
            if checker.rangeOfMisspelledWord(in: word, range: range, startingAt: 0, wrap: false, language: lang).location != NSNotFound {
                values += checker.guesses(forWordRange: range, in: word, language: lang) ?? []
            }
            values += checker.completions(forPartialWordRange: range, in: word, language: lang) ?? []
            if suggestionCache.count >= 128 { suggestionCache.removeAll(keepingCapacity: true) }
            suggestionCache[cacheKey] = Array(values.prefix(12))
        }
        var seen = Set<String>()
        values = values.filter { seen.insert($0).inserted && $0 != word }
        for (i,b) in suggestionButtons.enumerated() { b.setTitle(i < values.count ? values[i] : nil, for: .normal); b.isEnabled = i < values.count }
    }
    private func acceptSuggestion(_ i: Int) {
        guard i < suggestionButtons.count, let value = suggestionButtons[i].title(for: .normal) else { return }
        let word = currentWord()
        guard !word.isEmpty, word == suggestionSource, typed.last?.isLetter == true, typed.hasSuffix(word), textDocumentProxy.documentContextBeforeInput?.hasSuffix(word) == true else { return }
        isApplyingInput = true
        for _ in word { textDocumentProxy.deleteBackward(); typed.removeLast() }
        textDocumentProxy.insertText(value + " "); typed += value + " "; isApplyingInput = false
        queueInputUpdates()
    }
    private func publish(_ value: String, source: String, note: String) {
        translated = value; translatedSource = source; updatePreview(value, note, ready: true)
    }
    private func schedule() {
        generation += 1; pending?.cancel(); translated = ""; translatedSource = ""; use.isEnabled = false
        let source = typed, text = source.trimmingCharacters(in: .whitespacesAndNewlines), id = generation
        guard !text.isEmpty else { updatePreview("Type to translate", live ? "Live · Apple offline first" : "Tap Live to translate", ready: false); return }
        guard live else { updatePreview("Translation paused", "Tap Live to enable", ready: false); return }
        let normalized = text.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".!? "))
        let cacheKey = (reverse ? "fr|" : "en|") + text
        if let value = cache[cacheKey] { publish(value, source: source, note: "Saved translation"); return }
        if !reverse, let value = phrases[normalized] { publish(value, source: source, note: "Instant · offline phrase"); return }
        if reverse, let match = phrases.first(where: { $0.value.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ".!? ")) == normalized }) { publish(match.key, source: source, note: "Instant · offline phrase"); return }
        guard live else { updatePreview("Translation paused", "Tap Live to enable", ready: false); return }
        guard text.utf8.count <= 500 else { updatePreview("Phrase too long", "Limit: 500 UTF-8 bytes", ready: false); return }
        detail.text = "Typing…"; let pair = reverse ? "fr|en" : "en|fr"
        pending = Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: 450_000_000)
                guard let self, !Task.isCancelled, self.generation == id else { return }
                self.detail.text = "Translating on device…"
                #if canImport(Translation)
                if #available(iOS 26.0, *) {
                    let sourceLanguage = Locale.Language(identifier: pair == "fr|en" ? "fr" : "en")
                    let targetLanguage = Locale.Language(identifier: pair == "fr|en" ? "en" : "fr")
                    do {
                        let engine = TranslationSession(installedSource: sourceLanguage, target: targetLanguage)
                        let result = try await engine.translate(text)
                        guard !Task.isCancelled, self.generation == id else { return }
                        if self.cache.count >= 150 { self.cache.removeAll(keepingCapacity: true) }
                        self.cache[cacheKey] = result.targetText
                        self.publish(result.targetText, source: source, note: "Apple · on device")
                        return
                    } catch {
                        guard !Task.isCancelled, self.generation == id else { return }
                    }
                }
                #endif
                guard self.online && self.hasFullAccess else {
                    self.updatePreview("Offline translation unavailable", "Download EN + FR or enable online fallback", ready: false); return
                }
                self.detail.text = "MyMemory · online"
                var url = URLComponents(string: "https://api.mymemory.translated.net/get")!
                url.queryItems = [URLQueryItem(name: "q", value: text), URLQueryItem(name: "langpair", value: pair)]
                let (data, response) = try await self.session.data(from: url.url!)
                guard !Task.isCancelled, self.generation == id else { return }
                guard (response as? HTTPURLResponse)?.statusCode == 200,
                      let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                      obj["responseStatus"] as? Int == 200,
                      let result = obj["responseData"] as? [String: Any],
                      let value = result["translatedText"] as? String else {
                    self.updatePreview("Translation unavailable", "Service limit or error", ready: false); return
                }
                if self.cache.count >= 150 { self.cache.removeAll(keepingCapacity: true) }
                self.cache[cacheKey] = value
                self.publish(value, source: source, note: "Tap Use to replace")
            } catch {
                if !Task.isCancelled, let self, self.generation == id { self.updatePreview("Translation unavailable", "Check internet or retry", ready: false) }
            }
        }
    }
    private func apply() {
        guard !translated.isEmpty, typed == translatedSource, !typed.isEmpty,
              (textDocumentProxy.selectedText ?? "").isEmpty,
              textDocumentProxy.documentContextBeforeInput?.hasSuffix(typed) == true else { return }
        let value = translated; isApplyingInput = true
        for _ in typed { textDocumentProxy.deleteBackward() }
        textDocumentProxy.insertText(value); isApplyingInput = false; reset()
    }
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated); deleteTimer?.invalidate(); contextWork?.cancel(); reset()
        online = false; liveButton.setTitle(live ? "Live on" : "Live off", for: .normal)
    }
}
