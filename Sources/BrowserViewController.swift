import UIKit

private struct Bookmark: Codable, Equatable {
    let title: String
    let url: String
}

final class BrowserViewController: UIViewController, ATVWebViewBridgeDelegate {
    private enum InteractionMode {
        case cursor
        case scroll
    }

    private var webBridge: ATVWebViewBridge!
    private var interactionMode: InteractionMode = .cursor

    // MARK: - UI Elements
    private let cursorView = UIView()
    private var cursorPosition: CGPoint = .zero
    private var lastPanTranslation: CGPoint = .zero

    private let toolbarView = UIVisualEffectView(effect: UIBlurEffect(style: .dark))
    private let urlLabel = UILabel()
    private let statusIndicator = UIActivityIndicatorView(style: .medium)
    private let modeButton = UIButton(type: .system)
    private let backButton = UIButton(type: .system)
    private let forwardButton = UIButton(type: .system)
    private var isToolbarVisible = false

    private let bookmarksKey = "atv_browser_bookmarks_v1"
    private let defaultBookmarks: [Bookmark] = [
        Bookmark(title: "Google", url: "https://www.google.com"),
        Bookmark(title: "DuckDuckGo", url: "https://duckduckgo.com"),
        Bookmark(title: "YouTube", url: "https://www.youtube.com"),
        Bookmark(title: "Wikipedia", url: "https://en.wikipedia.org"),
        Bookmark(title: "GitHub", url: "https://github.com")
    ]

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        setupWebView()
        setupCursor()
        setupToolbar()
        setupGestures()

        loadURLString("https://www.google.com")
    }

    private func setupWebView() {
        webBridge = ATVWebViewBridge(frame: view.bounds)
        webBridge.delegate = self
        let wv = webBridge.webView
        wv.frame = view.bounds
        wv.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        wv.isUserInteractionEnabled = false
        view.addSubview(wv)
    }

    private func setupCursor() {
        let size: CGFloat = 28
        cursorView.frame = CGRect(x: 0, y: 0, width: size, height: size)
        cursorView.layer.cornerRadius = size / 2
        cursorView.backgroundColor = UIColor.white.withAlphaComponent(0.9)
        cursorView.layer.borderColor = UIColor.systemBlue.cgColor
        cursorView.layer.borderWidth = 3
        cursorView.layer.shadowColor = UIColor.black.cgColor
        cursorView.layer.shadowOpacity = 0.5
        cursorView.layer.shadowRadius = 6
        cursorView.isUserInteractionEnabled = false

        cursorPosition = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        cursorView.center = cursorPosition
        view.addSubview(cursorView)
    }

    private func setupToolbar() {
        toolbarView.translatesAutoresizingMaskIntoConstraints = false
        toolbarView.layer.cornerRadius = 18
        toolbarView.clipsToBounds = true
        toolbarView.alpha = 0
        toolbarView.isHidden = true
        view.addSubview(toolbarView)

        NSLayoutConstraint.activate([
            toolbarView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            toolbarView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 40),
            toolbarView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -40),
            toolbarView.heightAnchor.constraint(equalToConstant: 88)
        ])

        let stack = UIStackView()
        stack.axis = .horizontal
        stack.spacing = 16
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        toolbarView.contentView.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: toolbarView.contentView.topAnchor, constant: 12),
            stack.bottomAnchor.constraint(equalTo: toolbarView.contentView.bottomAnchor, constant: -12),
            stack.leadingAnchor.constraint(equalTo: toolbarView.contentView.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: toolbarView.contentView.trailingAnchor, constant: -20)
        ])

        backButton.setTitle("◀", for: .normal)
        backButton.addTarget(self, action: #selector(goBackTapped), for: .primaryActionTriggered)

        forwardButton.setTitle("▶", for: .normal)
        forwardButton.addTarget(self, action: #selector(goForwardTapped), for: .primaryActionTriggered)

        let reloadButton = UIButton(type: .system)
        reloadButton.setTitle("↻", for: .normal)
        reloadButton.addTarget(self, action: #selector(reloadTapped), for: .primaryActionTriggered)

        let urlButton = UIButton(type: .system)
        urlButton.setTitle("URL / Поиск", for: .normal)
        urlButton.addTarget(self, action: #selector(openAddressPrompt), for: .primaryActionTriggered)

        let bookmarksButton = UIButton(type: .system)
        bookmarksButton.setTitle("Закладки", for: .normal)
        bookmarksButton.addTarget(self, action: #selector(openBookmarks), for: .primaryActionTriggered)

        modeButton.setTitle("Режим: Курсор", for: .normal)
        modeButton.addTarget(self, action: #selector(toggleMode), for: .primaryActionTriggered)

        urlLabel.textColor = .lightGray
        urlLabel.font = .systemFont(ofSize: 22)
        urlLabel.lineBreakMode = .byTruncatingMiddle
        urlLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)

        statusIndicator.color = .white
        statusIndicator.hidesWhenStopped = true

        [backButton, forwardButton, reloadButton, urlButton, bookmarksButton, modeButton, statusIndicator, urlLabel].forEach {
            stack.addArrangedSubview($0)
        }
    }

    private func setupGestures() {
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        view.addGestureRecognizer(pan)

        let selectTap = UITapGestureRecognizer(target: self, action: #selector(handleSelectTap))
        selectTap.allowedPressTypes = [NSNumber(value: UIPress.PressType.select.rawValue)]
        view.addGestureRecognizer(selectTap)

        let menuTap = UITapGestureRecognizer(target: self, action: #selector(handleMenuTap))
        menuTap.allowedPressTypes = [NSNumber(value: UIPress.PressType.menu.rawValue)]
        view.addGestureRecognizer(menuTap)

        let playPauseTap = UITapGestureRecognizer(target: self, action: #selector(toggleMode))
        playPauseTap.allowedPressTypes = [NSNumber(value: UIPress.PressType.playPause.rawValue)]
        view.addGestureRecognizer(playPauseTap)
    }

    // MARK: - Gestures & Cursor
    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard !isToolbarVisible else { return }

        let translation = gesture.translation(in: view)
        if gesture.state == .began {
            lastPanTranslation = translation
            return
        }

        let delta = CGPoint(
            x: translation.x - lastPanTranslation.x,
            y: translation.y - lastPanTranslation.y
        )
        lastPanTranslation = translation

        switch interactionMode {
        case .cursor:
            moveCursor(by: delta)
        case .scroll:
            scrollPage(by: CGPoint(x: -delta.x * 1.4, y: -delta.y * 1.4))
        }
    }

    private func moveCursor(by delta: CGPoint) {
        let speed: CGFloat = 1.25
        let bounds = view.bounds
        let nextX = max(12, min(bounds.width - 12, cursorPosition.x + delta.x * speed))
        let nextY = max(12, min(bounds.height - 12, cursorPosition.y + delta.y * speed))
        cursorPosition = CGPoint(x: nextX, y: nextY)
        cursorView.center = cursorPosition

        // Edge auto-scroll
        let edgeMargin: CGFloat = 60
        if nextY < edgeMargin {
            scrollPage(by: CGPoint(x: 0, y: -18))
        } else if nextY > bounds.height - edgeMargin {
            scrollPage(by: CGPoint(x: 0, y: 18))
        }
    }

    private func scrollPage(by offsetDelta: CGPoint) {
        guard let scrollView = webBridge.scrollView else { return }
        let maxOffsetX = max(0, scrollView.contentSize.width - scrollView.bounds.width)
        let maxOffsetY = max(0, scrollView.contentSize.height - scrollView.bounds.height)
        let newX = max(0, min(maxOffsetX, scrollView.contentOffset.x + offsetDelta.x))
        let newY = max(0, min(maxOffsetY, scrollView.contentOffset.y + offsetDelta.y))
        scrollView.setContentOffset(CGPoint(x: newX, y: newY), animated: false)
    }

    @objc private func handleSelectTap() {
        guard !isToolbarVisible, interactionMode == .cursor else { return }

        UIView.animate(withDuration: 0.08, animations: {
            self.cursorView.transform = CGAffineTransform(scaleX: 0.78, y: 0.78)
        }) { _ in
            UIView.animate(withDuration: 0.08) {
                self.cursorView.transform = .identity
            }
        }

        let x = cursorPosition.x
        let y = cursorPosition.y
        let js = """
        (function() {
            var el = document.elementFromPoint(\(x), \(y));
            if (!el) return 'none';
            var tag = (el.tagName || '').toLowerCase();
            if (tag === 'input' || tag === 'textarea') {
                el.focus();
                return 'input:' + (el.value || '');
            }
            el.click();
            return 'clicked:' + tag;
        })();
        """
        webBridge.evaluateJavaScript(js) { [weak self] result, _ in
            guard let self, let str = result as? String, str.hasPrefix("input:") else { return }
            let existingText = String(str.dropFirst("input:".count))
            DispatchQueue.main.async {
                self.promptInputForFocusedElement(currentValue: existingText)
            }
        }
    }

    private func promptInputForFocusedElement(currentValue: String) {
        let alert = UIAlertController(title: "Ввод текста", message: nil, preferredStyle: .alert)
        alert.addTextField { tf in
            tf.text = currentValue
            tf.placeholder = "Введите текст..."
        }
        alert.addAction(UIAlertAction(title: "Готово", style: .default) { [weak self] _ in
            let text = alert.textFields?.first?.text ?? ""
            let escaped = text
                .replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: "'", with: "\\'")
                .replacingOccurrences(of: "\n", with: "\\n")
            let js = """
            (function() {
                var el = document.activeElement;
                if (el && ('value' in el)) {
                    el.value = '\(escaped)';
                    el.dispatchEvent(new Event('input', { bubbles: true }));
                    el.dispatchEvent(new Event('change', { bubbles: true }));
                }
            })();
            """
            self?.webBridge.evaluateJavaScript(js, completion: nil)
        })
        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        present(alert, animated: true)
    }

    @objc private func handleMenuTap() {
        setToolbarVisible(!isToolbarVisible)
    }

    private func setToolbarVisible(_ visible: Bool) {
        isToolbarVisible = visible
        updateNavigationButtons()
        if visible {
            toolbarView.isHidden = false
            UIView.animate(withDuration: 0.2) {
                self.toolbarView.alpha = 1
                self.cursorView.alpha = 0.25
            } completion: { _ in
                self.setNeedsFocusUpdate()
                self.updateFocusIfNeeded()
            }
        } else {
            UIView.animate(withDuration: 0.2, animations: {
                self.toolbarView.alpha = 0
                self.cursorView.alpha = self.interactionMode == .cursor ? 1 : 0
            }) { _ in
                self.toolbarView.isHidden = true
            }
        }
    }

    override var preferredFocusEnvironments: [UIFocusEnvironment] {
        if isToolbarVisible {
            return [toolbarView]
        }
        return super.preferredFocusEnvironments
    }

    // MARK: - Actions
    @objc private func goBackTapped() {
        webBridge.goBack()
    }

    @objc private func goForwardTapped() {
        webBridge.goForward()
    }

    @objc private func reloadTapped() {
        if webBridge.isLoading {
            webBridge.stopLoading()
        } else {
            webBridge.reload()
        }
    }

    @objc private func toggleMode() {
        interactionMode = (interactionMode == .cursor) ? .scroll : .cursor
        let title = interactionMode == .cursor ? "Режим: Курсор" : "Режим: Скролл"
        modeButton.setTitle(title, for: .normal)
        cursorView.isHidden = (interactionMode != .cursor)
    }

    @objc private func openAddressPrompt() {
        let alert = UIAlertController(title: "Открыть URL или поиск", message: "Введите адрес сайта или поисковый запрос", preferredStyle: .alert)
        alert.addTextField { [weak self] tf in
            tf.text = self?.webBridge.currentURL?.absoluteString
            tf.placeholder = "https://example.com"
            tf.keyboardType = .URL
        }
        alert.addAction(UIAlertAction(title: "Перейти", style: .default) { [weak self] _ in
            guard let text = alert.textFields?.first?.text else { return }
            self?.loadURLString(text)
            self?.setToolbarVisible(false)
        })
        alert.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        present(alert, animated: true)
    }

    @objc private func openBookmarks() {
        let bookmarks = loadBookmarks()
        let alert = UIAlertController(title: "Закладки", message: nil, preferredStyle: .actionSheet)

        for bm in bookmarks {
            alert.addAction(UIAlertAction(title: bm.title, style: .default) { [weak self] _ in
                self?.loadURLString(bm.url)
                self?.setToolbarVisible(false)
            })
        }

        if let current = webBridge.currentURL?.absoluteString {
            let title = webBridge.currentTitle?.isEmpty == false ? webBridge.currentTitle! : current
            alert.addAction(UIAlertAction(title: "+ Добавить текущую страницу", style: .default) { [weak self] _ in
                self?.addBookmark(Bookmark(title: title, url: current))
            })
        }

        alert.addAction(UIAlertAction(title: "Закрыть", style: .cancel))
        present(alert, animated: true)
    }

    // MARK: - URL & Bookmarks Helpers
    private func loadURLString(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let url: URL?
        if trimmed.contains("://") {
            url = URL(string: trimmed)
        } else if trimmed.contains(".") && !trimmed.contains(" ") {
            url = URL(string: "https://\(trimmed)")
        } else {
            let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
            url = URL(string: "https://www.google.com/search?q=\(encoded)")
        }

        if let targetURL = url {
            webBridge.loadURL(targetURL)
        }
    }

    private func loadBookmarks() -> [Bookmark] {
        guard let data = UserDefaults.standard.data(forKey: bookmarksKey),
              let saved = try? JSONDecoder().decode([Bookmark].self, from: data),
              !saved.isEmpty else {
            return defaultBookmarks
        }
        return saved
    }

    private func addBookmark(_ bookmark: Bookmark) {
        var list = loadBookmarks()
        if !list.contains(bookmark) {
            list.insert(bookmark, at: 0)
            if let data = try? JSONEncoder().encode(list) {
                UserDefaults.standard.set(data, forKey: bookmarksKey)
            }
        }
    }

    private func updateNavigationButtons() {
        backButton.isEnabled = webBridge.canGoBack
        forwardButton.isEnabled = webBridge.canGoForward
        urlLabel.text = webBridge.currentURL?.absoluteString ?? ""
    }

    // MARK: - ATVWebViewBridgeDelegate
    func webViewDidStartLoading() {
        DispatchQueue.main.async {
            self.statusIndicator.startAnimating()
            self.updateNavigationButtons()
        }
    }

    func webViewDidFinishLoading(withTitle title: String?, url: URL?) {
        DispatchQueue.main.async {
            self.statusIndicator.stopAnimating()
            self.updateNavigationButtons()
        }
    }

    func webViewDidFailWithError(_ error: Error) {
        DispatchQueue.main.async {
            self.statusIndicator.stopAnimating()
            self.updateNavigationButtons()
        }
    }
}
