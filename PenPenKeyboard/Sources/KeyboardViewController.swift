import EchoCore
import UIKit

final class KeyboardViewController: UIInputViewController {
    private let bridge = SharedBridge()
    private let keyboardView = VoiceKeyboardView()

    private var stateNotifier: DarwinNotifier?
    private var insertionNotifier: DarwinNotifier?
    private var refreshTask: Task<Void, Never>?
    private var delayedAppearInsertTask: Task<Void, Never>?
    private var inPlaceStartWatchdogTask: Task<Void, Never>?

    private var selectedMode: OutputMode = .polish
    private var currentState = SharedVoiceState()
    private var isStartingInPlace = false
    private var isViewVisible = false
    private var lastInsertedCharCount: Int = 0
    private var lastInsertedPendingID: String?
    private var heightConstraint: NSLayoutConstraint?

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = .clear
        inputView?.backgroundColor = .clear
        keyboardView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(keyboardView)

        let height = view.heightAnchor.constraint(equalToConstant: preferredKeyboardHeight())
        height.priority = .defaultHigh
        self.heightConstraint = height

        NSLayoutConstraint.activate([
            height,
            keyboardView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            keyboardView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            keyboardView.topAnchor.constraint(equalTo: view.topAnchor),
            keyboardView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        keyboardView.globeButton.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
        keyboardView.onAction = { [weak self] action in
            self?.handleAction(action)
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        updateKeyboardHeight()
        // Avoid calling needsInputModeSwitchKey in viewWillAppear (crashes on iOS 27.2 before _controllerState is ready).
        // Modern Face ID iPhones provide the system globe key below the keyboard; show ours on iPad only.
        keyboardView.setShowsGlobeKey(UIDevice.current.userInterfaceIdiom == .pad)
        keyboardView.updateReturnKeyTitle(textDocumentProxy.returnKeyType)
        // Render state immediately, but wait until viewDidAppear before consuming PendingInsertion
        // so WeChat / third-party host text proxies are guaranteed to be attached.
        refreshState(allowInsert: false)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        isViewVisible = true
        startObservers()
        startPollingTimer()
        refreshState(allowInsert: false)

        // Wait briefly for host apps like WeChat to finish attaching textDocumentProxy before consuming PendingInsertion.
        delayedAppearInsertTask?.cancel()
        delayedAppearInsertTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(120))
            guard let self, !Task.isCancelled, self.isViewVisible else { return }
            self.refreshState(allowInsert: true)
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        isViewVisible = false
        delayedAppearInsertTask?.cancel()
        delayedAppearInsertTask = nil
        stopObservers()
        stopPollingTimer()
        cancelInPlaceWatchdog()
        keyboardView.dismissSymbolMenu()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        updateKeyboardHeight()
    }

    override func viewWillTransition(to size: CGSize, with coordinator: any UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        coordinator.animate(alongsideTransition: { [weak self] _ in
            self?.updateKeyboardHeight(forWidth: size.width)
        })
    }

    override func textDidChange(_ textInput: (any UITextInput)?) {
        super.textDidChange(textInput)
        keyboardView.updateReturnKeyTitle(textDocumentProxy.returnKeyType)
        if isViewVisible {
            refreshState(allowInsert: true)
        }
    }

    private func updateKeyboardHeight(forWidth width: CGFloat? = nil) {
        let target = preferredKeyboardHeight(forWidth: width)
        if let heightConstraint, abs(heightConstraint.constant - target) > 0.5 {
            heightConstraint.constant = target
        }
    }

    /// Uses custom portrait height if configured in PenPen Settings; otherwise matches Apple's native keyboard height.
    private func preferredKeyboardHeight(forWidth width: CGFloat? = nil) -> CGFloat {
        let screenBounds = UIScreen.main.bounds
        let activeWidth = width ?? (view.bounds.width > 0 ? view.bounds.width : screenBounds.width)
        let shortSide = min(screenBounds.width, screenBounds.height)
        let isLandscape = activeWidth > shortSide + 10
        let isPad = UIDevice.current.userInterfaceIdiom == .pad

        if isLandscape {
            return isPad ? 313 : 170
        }

        if hasFullAccess, let customHeight = bridge.readKeyboardPreferences().portraitHeight {
            return CGFloat(KeyboardHeightSpec.clamp(customHeight))
        }

        return CGFloat(KeyboardHeightSpec.defaultPortraitHeight(screenShortSide: Double(shortSide), isPad: isPad))
    }

    // MARK: - Cross-Process Sync

    /// Only observe Darwin notifications while this keyboard instance is actually visible on screen,
    /// preventing backgrounded or previous-chat keyboard instances from consuming PendingInsertion
    /// and dropping text into a detached textDocumentProxy.
    private func startObservers() {
        stopObservers()
        stateNotifier = DarwinNotifier(name: SharedConstants.stateChangedNotification) { [weak self] in
            DispatchQueue.main.async { [weak self] in
                guard let self, self.isViewVisible else { return }
                self.refreshState(allowInsert: true)
            }
        }
        insertionNotifier = DarwinNotifier(name: SharedConstants.pendingInsertionNotification) { [weak self] in
            DispatchQueue.main.async { [weak self] in
                guard let self, self.isViewVisible else { return }
                self.refreshState(allowInsert: true)
            }
        }
    }

    private func stopObservers() {
        stateNotifier?.unregister()
        stateNotifier = nil
        insertionNotifier?.unregister()
        insertionNotifier = nil
    }

    private func startPollingTimer() {
        stopPollingTimer()
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(350))
                guard let self, !Task.isCancelled, self.isViewVisible else { break }
                self.refreshState(allowInsert: true)
            }
        }
    }

    private func stopPollingTimer() {
        refreshTask?.cancel()
        refreshTask = nil
    }

    private func refreshState(allowInsert: Bool) {
        updateKeyboardHeight()
        if allowInsert && isViewVisible && view.window != nil && hasFullAccess {
            if let pending = bridge.consumePendingInsertion() {
                if pending.id != lastInsertedPendingID {
                    lastInsertedPendingID = pending.id
                    NSLog("[PenPen][KB] consuming pending insertion id=%@ len=%d", pending.id, pending.text.count)
                    insertVoiceText(pending.text)
                }
            }
        }

        currentState = hasFullAccess ? bridge.readState() : SharedVoiceState()
        if isStartingInPlace && (currentState.phase == .recording || currentState.phase == .error) {
            cancelInPlaceWatchdog()
        }

        keyboardView.render(
            state: currentState,
            mode: selectedMode,
            hasFullAccess: hasFullAccess,
            canUndo: lastInsertedCharCount > 0,
            isStartingInPlace: isStartingInPlace
        )
    }

    private func cancelInPlaceWatchdog() {
        inPlaceStartWatchdogTask?.cancel()
        inPlaceStartWatchdogTask = nil
        isStartingInPlace = false
    }

    private func insertVoiceText(_ text: String) {
        guard !text.isEmpty else { return }
        textDocumentProxy.insertText(text)
        lastInsertedCharCount = text.count
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    // MARK: - Actions

    private func handleAction(_ action: VoiceKeyboardView.Action) {
        switch action {
        case .primaryTap:
            handlePrimaryTap()
        case .cancelTap:
            bridge.postCommand(.cancelRecording)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .toggleMode:
            selectedMode = (selectedMode == .polish) ? .translateToEnglish : .polish
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            refreshState(allowInsert: true)
        case .openSettings:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            openHostApp(SharedConstants.settingsURL)
        case .dismissKeyboard:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            dismissKeyboard()
        case .undoLastInsertion:
            guard lastInsertedCharCount > 0 else { return }
            for _ in 0..<lastInsertedCharCount {
                textDocumentProxy.deleteBackward()
            }
            lastInsertedCharCount = 0
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            refreshState(allowInsert: false)
        case .insertQuickSymbol(let symbol):
            textDocumentProxy.insertText(symbol)
            lastInsertedCharCount = 0
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .insertNewline:
            // In chat apps like WeChat/QQ where returnKeyType == .send, inserting "\n" triggers Send.
            // Inserting "\r" bypasses WeChat's "\n" send hook and inserts an actual line break.
            let newline = (textDocumentProxy.returnKeyType == .send) ? "\r" : "\n"
            textDocumentProxy.insertText(newline)
            lastInsertedCharCount = 0
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .backspaceTap:
            textDocumentProxy.deleteBackward()
            if lastInsertedCharCount > 0 {
                lastInsertedCharCount -= 1
            }
        case .returnTap:
            textDocumentProxy.insertText("\n")
            lastInsertedCharCount = 0
        }
    }

    private func handlePrimaryTap() {
        guard hasFullAccess else {
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            return
        }

        currentState = bridge.readState()

        if currentState.isActive(), currentState.phase == .recording {
            cancelInPlaceWatchdog()
            bridge.postCommand(.stopRecording)
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            var optimistic = currentState
            optimistic.phase = .finalizing
            optimistic.statusMessage = "正在收尾整理…"
            keyboardView.render(
                state: optimistic,
                mode: selectedMode,
                hasFullAccess: hasFullAccess,
                canUndo: lastInsertedCharCount > 0,
                isStartingInPlace: false
            )
            return
        }

        if currentState.isWarmSessionOnline() {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            isStartingInPlace = true
            bridge.postCommand(.startRecording, mode: selectedMode)
            keyboardView.render(
                state: currentState,
                mode: selectedMode,
                hasFullAccess: hasFullAccess,
                canUndo: lastInsertedCharCount > 0,
                isStartingInPlace: true
            )

            inPlaceStartWatchdogTask?.cancel()
            let mode = selectedMode
            inPlaceStartWatchdogTask = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(1800))
                guard let self, !Task.isCancelled, self.isStartingInPlace else { return }
                let latest = self.bridge.readState()
                self.isStartingInPlace = false
                if latest.isActive() && latest.phase == .recording {
                    self.refreshState(allowInsert: true)
                } else {
                    self.openHostApp(SharedConstants.recordURL(mode: mode))
                }
            }
            return
        }

        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        openHostApp(SharedConstants.recordURL(mode: selectedMode))
    }

    /// Launches the containing host app via URL scheme from a keyboard extension (iOS 17/18+ compatible).
    private func openHostApp(_ url: URL) {
        var responder: UIResponder? = self
        while let current = responder {
            if let application = current as? UIApplication {
                application.open(url, options: [:], completionHandler: nil)
                return
            }
            responder = current.next
        }
        extensionContext?.open(url, completionHandler: nil)
    }
}
