import AVFoundation
import UIKit
import WebKit

/// Presents the signed-in user's conversations or an installation's sandbox conversations.
@objc(TopicsChatViewController)
public class TopicsChatViewController: UIViewController {
    /// Set before presenting the controller. Used to attribute usage to the SDK integration.
    @objc public var platform: String = "swift"
    /// Set to false when the host already supplies its own dismiss control.
    @objc public var showsCloseButton = true {
        didSet { if isViewLoaded { updateControls() } }
    }
    /// Called when the current identity expires. Fetch a fresh token and call setIdentityToken.
    @objc public var identityRefreshHandler: (() -> Void)?
    /// Override the default dismissal to coordinate presentation with the host.
    @objc public var closeHandler: (() -> Void)?
    /// Use mint, cobalt or rose for this instance. Set nil to use the application's console theme.
    @objc public var themeOverride: String? { didSet { applyPreferences() } }
    /// Hide selected tools for this instance. The console still controls which features are allowed.
    @objc public var hiddenFeatures: [String] = [] { didSet { applyPreferences() } }
    /// Receives the conversation ID after a conversation opens, including a new one.
    @objc public var conversationOpenedHandler: ((String) -> Void)?
    /// Supply a host-app snapshot when screen sharing is enabled. Run the callback on the main queue.
    public var screenSnapshotProvider: ((@escaping (UIImage?) -> Void) -> Void)?

    let origin: ChatOrigin?
    let appKey: String
    var web: WKWebView!
    var features: [String: Bool] = [:]
    var capture: ChatMediaPicker?
    private var identity: String?
    private var requiresIdentity = false
    private var started = false
    private var waitingForIdentity = false
    private var destination = ["screen": "conversations"]
    private var queuedDestination: [String: String]?
    private var currentConversationID: String?
    private var screen = "list"
    private var busy = true
    private var hasAttachment = false
    private var thinking = false
    private var live = false
    private var realtimeState: ChatRealtimeState?
    private var recording = false
    private var ready = false
    private var themeName = "mint"
    private var palette = ChatPalette.named("mint")
    private var menuFeatures: [String: Bool] = [:]
    private var menuReasoning = false

    private var usesLiquidGlass: Bool {
#if compiler(>=6.2)
        if #available(iOS 26.0, *) { return true }
#endif
        return false
    }

    private let titleLabel = UILabel()
    private let detailLabel = UILabel()
    private let leftButton = UIButton(type: .system)
    private let newButton = UIButton(type: .system)
    private let header = UIView()
    private let topRule = UIView()
    private let bottomRule = UIView()
    private let composer = UIView()
    private let composerBar = UIVisualEffectView()
    private let field = UITextView()
    private let placeholder = UILabel()
    private let plus = UIButton(type: .system)
    private let realtime = UIButton(type: .system)
    private let realtimeDock = ChatRealtimeDock()
    private let microphone = UIButton(type: .system)
    private let discardVoice = UIButton(type: .system)
    private let send = UIButton(type: .system)
    private let recordingIndicator = UIStackView()
    private let recordingGlyph = UIImageView(image: UIImage(systemName: "waveform"))
    private let recordingElapsed = UILabel()
    private let notice = UILabel()
    private let overlay = UIStackView()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private let errorLabel = UILabel()
    private let retryButton = UIButton(type: .system)
    private var fieldHeight: NSLayoutConstraint!
    private var composerHeight: NSLayoutConstraint!
    private var realtimeDockHeight: NSLayoutConstraint!
    private var noticeHeight: NSLayoutConstraint!
    private let headerTopClearance: CGFloat = 12

    var canRecordVoice: Bool { ready && screen == "chat" && !busy && !live && features["voice"] == true }

    @objc(initWithBaseURL:publishableKey:)
    public init(baseURL: URL, publishableKey: String) {
        self.origin = ChatOrigin(baseURL: baseURL)
        self.appKey = publishableKey
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Use init(baseURL:publishableKey:)") }

    @objc(setIdentityToken:)
    public func setIdentityToken(_ token: String) {
        guard !token.isEmpty, token.utf8.count <= 128 else { return }
        requiresIdentity = true
        if waitingForIdentity {
            waitingForIdentity = false
            bridge("provideIdentity", token)
        } else {
            identity = token
        }
    }

    /// Opens the conversation list. Call before presentation to select the initial screen.
    @objc public func showConversations() { navigate(["screen": "conversations"]) }

    /// Opens the conversation ID returned by the SDK for the current user.
    @objc(openConversationWithID:)
    public func openConversation(id: String) { navigate(["screen": "conversation", "conversationId": id]) }

    /// Creates a new conversation and opens it.
    @objc public func startNewConversation() { navigate(["screen": "new"]) }

    private func navigate(_ target: [String: String]) {
        if ready { bridge("navigate", target) }
        else if started { queuedDestination = target }
        else { destination = target }
    }

    private var preferences: [String: Any] {
        ["theme": themeOverride.map { $0 as Any } ?? NSNull(), "hiddenFeatures": hiddenFeatures]
    }

    private func applyPreferences() {
        if started { bridge("setPreferences", preferences) }
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .light
        if modalPresentationStyle == .pageSheet || modalPresentationStyle == .automatic {
            sheetPresentationController?.prefersGrabberVisible = true
        }

        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.userContentController.add(TopicsChatBridge(controller: self), name: "topics")
        web = WKWebView(frame: .zero, configuration: configuration)
        web.navigationDelegate = self
        web.uiDelegate = self
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.scrollView.keyboardDismissMode = .interactive
        web.accessibilityIdentifier = "topics.transcript"
        capture = ChatMediaPicker(controller: self)
        NotificationCenter.default.addObserver(self, selector: #selector(interruptRecording),
                                               name: UIApplication.willResignActiveNotification, object: nil)
        construct()
        configureMaterial()
        applyPalette()
        connect()
    }

    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        fitComposer()
    }

    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if ready { bridge("refresh") }
    }

    public override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed || isMovingFromParent {
            capture?.cancelRecording()
            bridge("disconnect")
        } else if realtimeState != nil {
            bridge("endRealtime")
        }
    }

    private func prepare(_ views: UIView...) {
        views.forEach { $0.translatesAutoresizingMaskIntoConstraints = false }
    }

    private func construct() {
        titleLabel.font = UIFont.preferredFont(forTextStyle: .headline)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.textAlignment = .center
        titleLabel.accessibilityIdentifier = "topics.title"
        titleLabel.accessibilityTraits.insert(.header)
        detailLabel.font = UIFont.preferredFont(forTextStyle: .caption1)
        detailLabel.adjustsFontForContentSizeCategory = true
        detailLabel.textAlignment = .center
        detailLabel.lineBreakMode = .byTruncatingTail
        let titles = UIStackView(arrangedSubviews: [titleLabel, detailLabel])
        titles.axis = .vertical
        titles.spacing = 2

        leftButton.accessibilityIdentifier = "topics.navigation"
        leftButton.addTarget(self, action: #selector(navigateBack), for: .touchUpInside)
        newButton.setImage(UIImage(systemName: "square.and.pencil"), for: .normal)
        newButton.accessibilityIdentifier = "topics.new"
        newButton.accessibilityLabel = "New chat"
        newButton.addTarget(self, action: #selector(newConversation), for: .touchUpInside)
        prepare(titles, leftButton, newButton)
        header.addSubview(leftButton)
        header.addSubview(titles)
        header.addSubview(newButton)
        NSLayoutConstraint.activate([
            leftButton.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 16),
            leftButton.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            leftButton.widthAnchor.constraint(equalToConstant: 44),
            leftButton.heightAnchor.constraint(equalToConstant: 44),
            newButton.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -16),
            newButton.centerYAnchor.constraint(equalTo: header.centerYAnchor),
            newButton.widthAnchor.constraint(equalToConstant: 44),
            newButton.heightAnchor.constraint(equalToConstant: 44),
            titles.leadingAnchor.constraint(equalTo: leftButton.trailingAnchor, constant: 12),
            titles.trailingAnchor.constraint(equalTo: newButton.leadingAnchor, constant: -12),
            titles.topAnchor.constraint(equalTo: header.topAnchor, constant: 12),
            titles.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -11),
            header.heightAnchor.constraint(greaterThanOrEqualToConstant: 62),
        ])

        field.backgroundColor = .clear
        field.font = UIFont.preferredFont(forTextStyle: .body)
        field.adjustsFontForContentSizeCategory = true
        field.delegate = self
        field.accessibilityIdentifier = "topics.message"
        field.accessibilityLabel = "Message"
        field.textContainerInset = UIEdgeInsets(top: 13, left: 3, bottom: 12, right: 3)
        field.alwaysBounceVertical = false
        field.keyboardDismissMode = .interactive
        placeholder.font = field.font
        placeholder.adjustsFontForContentSizeCategory = true
        placeholder.text = "Ask a question…"
        placeholder.isAccessibilityElement = false
        plus.accessibilityIdentifier = "topics.more"
        plus.accessibilityLabel = "Chat options"
        plus.showsMenuAsPrimaryAction = true
        realtime.accessibilityIdentifier = "topics.realtime"
        realtime.accessibilityLabel = "Real-time"
        realtime.addTarget(self, action: #selector(startRealtime), for: .touchUpInside)
        realtimeDock.onVoice = { [weak self] voice in self?.bridge("setRealtimeVoice", voice) }
        realtimeDock.onMute = { [weak self] in self?.bridge("toggleRealtimeMute") }
        realtimeDock.onEnd = { [weak self] in self?.bridge("endRealtime") }
        microphone.accessibilityIdentifier = "topics.microphone"
        microphone.accessibilityLabel = "Record voice message"
        microphone.addTarget(self, action: #selector(recordVoice), for: .touchUpInside)
        discardVoice.accessibilityIdentifier = "topics.discardVoice"
        discardVoice.accessibilityLabel = "Discard recording"
        discardVoice.addTarget(self, action: #selector(cancelVoiceRecording), for: .touchUpInside)
        send.accessibilityIdentifier = "topics.send"
        send.addTarget(self, action: #selector(sendMessage), for: .touchUpInside)

        recordingIndicator.alignment = .center
        recordingIndicator.spacing = 8
        recordingIndicator.isHidden = true
        recordingIndicator.isAccessibilityElement = true
        recordingIndicator.accessibilityIdentifier = "topics.recording"
        recordingIndicator.accessibilityLabel = "Recording voice message"
        recordingGlyph.contentMode = .scaleAspectFit
        recordingGlyph.preferredSymbolConfiguration = UIImage.SymbolConfiguration(textStyle: .body, scale: .medium)
        recordingElapsed.font = UIFontMetrics(forTextStyle: .body).scaledFont(for: .monospacedDigitSystemFont(ofSize: 17, weight: .medium))
        recordingElapsed.adjustsFontForContentSizeCategory = true
        recordingElapsed.setContentCompressionResistancePriority(.required, for: .horizontal)
        recordingIndicator.addArrangedSubview(recordingGlyph)
        recordingIndicator.addArrangedSubview(recordingElapsed)

        let controls = UIStackView(arrangedSubviews: [plus, realtime, discardVoice, composerBar, microphone, send])
        controls.alignment = .bottom
        controls.spacing = 8
        prepare(controls, field, placeholder, recordingIndicator)
        composerBar.contentView.addSubview(field)
        composerBar.contentView.addSubview(recordingIndicator)
        field.addSubview(placeholder)
        composer.addSubview(controls)
        fieldHeight = field.heightAnchor.constraint(equalToConstant: 48)
        composerHeight = composer.heightAnchor.constraint(equalToConstant: 0)
        realtimeDockHeight = realtimeDock.heightAnchor.constraint(equalToConstant: 0)
        let occupied = controls.bottomAnchor.constraint(equalTo: composer.bottomAnchor, constant: -8)
        occupied.priority = .defaultHigh
        // The stack can collapse the supplemental buttons as the composer changes state.
        for button in [plus, realtime, discardVoice, microphone, send] {
            let width = button.widthAnchor.constraint(equalToConstant: 48)
            width.priority = .defaultHigh
            width.isActive = true
            button.heightAnchor.constraint(equalToConstant: 48).isActive = true
        }
        NSLayoutConstraint.activate([
            controls.leadingAnchor.constraint(equalTo: composer.leadingAnchor, constant: 14),
            controls.trailingAnchor.constraint(equalTo: composer.trailingAnchor, constant: -14),
            controls.topAnchor.constraint(equalTo: composer.topAnchor, constant: 8),
            field.leadingAnchor.constraint(equalTo: composerBar.contentView.leadingAnchor, constant: 10),
            field.trailingAnchor.constraint(equalTo: composerBar.contentView.trailingAnchor, constant: -10),
            field.topAnchor.constraint(equalTo: composerBar.contentView.topAnchor),
            field.bottomAnchor.constraint(equalTo: composerBar.contentView.bottomAnchor),
            recordingIndicator.centerXAnchor.constraint(equalTo: composerBar.contentView.centerXAnchor),
            recordingIndicator.centerYAnchor.constraint(equalTo: composerBar.contentView.centerYAnchor),
            recordingIndicator.leadingAnchor.constraint(greaterThanOrEqualTo: composerBar.contentView.leadingAnchor, constant: 8),
            placeholder.leadingAnchor.constraint(equalTo: field.frameLayoutGuide.leadingAnchor, constant: 8),
            placeholder.topAnchor.constraint(equalTo: field.frameLayoutGuide.topAnchor, constant: 13),
            placeholder.trailingAnchor.constraint(lessThanOrEqualTo: field.frameLayoutGuide.trailingAnchor, constant: -6),
            fieldHeight, occupied,
        ])

        notice.font = UIFontMetrics(forTextStyle: .caption1).scaledFont(for: .systemFont(ofSize: 13, weight: .semibold))
        notice.adjustsFontForContentSizeCategory = true
        notice.numberOfLines = 0
        notice.textAlignment = .center
        notice.isHidden = true
        notice.accessibilityIdentifier = "topics.notice"
        noticeHeight = notice.heightAnchor.constraint(equalToConstant: 0)
        overlay.axis = .vertical
        overlay.spacing = 10
        overlay.alignment = .center
        errorLabel.font = UIFont.preferredFont(forTextStyle: .subheadline)
        errorLabel.adjustsFontForContentSizeCategory = true
        errorLabel.numberOfLines = 0
        errorLabel.textAlignment = .center
        errorLabel.accessibilityIdentifier = "topics.connectionStatus"
        retryButton.setTitle("Try again", for: .normal)
        retryButton.accessibilityIdentifier = "topics.retry"
        retryButton.addTarget(self, action: #selector(reloadChat), for: .touchUpInside)
        [spinner, errorLabel, retryButton].forEach(overlay.addArrangedSubview)

        prepare(header, topRule, web, bottomRule, composer, realtimeDock, overlay, notice)
        [header, topRule, web!, bottomRule, composer, realtimeDock, overlay, notice].forEach(view.addSubview)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: safe.topAnchor, constant: headerTopClearance),
            header.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            topRule.topAnchor.constraint(equalTo: header.bottomAnchor),
            topRule.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            topRule.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            topRule.heightAnchor.constraint(equalToConstant: 1 / UIScreen.main.scale),
            web.topAnchor.constraint(equalTo: topRule.bottomAnchor),
            web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            web.bottomAnchor.constraint(equalTo: notice.topAnchor),
            notice.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 15),
            notice.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -15),
            notice.bottomAnchor.constraint(equalTo: bottomRule.topAnchor),
            noticeHeight,
            bottomRule.bottomAnchor.constraint(equalTo: composer.topAnchor),
            bottomRule.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomRule.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomRule.heightAnchor.constraint(equalToConstant: 1 / UIScreen.main.scale),
            composer.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            composer.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            composer.bottomAnchor.constraint(equalTo: realtimeDock.topAnchor),
            realtimeDock.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            realtimeDock.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            realtimeDock.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
            overlay.centerXAnchor.constraint(equalTo: web.centerXAnchor),
            overlay.centerYAnchor.constraint(equalTo: web.centerYAnchor),
            overlay.widthAnchor.constraint(lessThanOrEqualTo: web.widthAnchor, multiplier: 0.82),
        ])
        updateControls()
    }

    private func configureMaterial() {
#if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            let glass = UIGlassEffect(style: .regular)
            glass.isInteractive = true
            composerBar.cornerConfiguration = .capsule()
            composerBar.effect = glass

            leftButton.configuration = chatButton(.glass(), symbol: "xmark")
            newButton.configuration = chatButton(.glass(), symbol: "square.and.pencil")
            plus.configuration = chatButton(.glass(), symbol: "plus")
            realtime.configuration = chatButton(.glass(), symbol: "waveform")
            microphone.configuration = chatButton(.glass(), symbol: "mic")
            discardVoice.configuration = chatButton(.glass(), symbol: "xmark")
            send.configuration = chatButton(.prominentGlass(), symbol: "arrow.up")
            send.configurationUpdateHandler = { [weak self] button in
                guard let self, var configuration = button.configuration else { return }
                configuration.baseBackgroundColor = button.isEnabled ? self.palette.accent : self.palette.fill
                configuration.baseForegroundColor = button.isEnabled ? .white : self.palette.secondary
                button.configuration = configuration
            }
            return
        }
#endif
        composerBar.layer.cornerRadius = 24
        composerBar.layer.borderWidth = 1
        for (button, symbol) in [(plus, "plus"), (realtime, "waveform"), (microphone, "mic"), (discardVoice, "xmark")] {
            button.layer.cornerRadius = 24
            button.setImage(UIImage(systemName: symbol), for: .normal)
        }
        send.layer.cornerRadius = 24
        send.setImage(UIImage(systemName: "arrow.up", withConfiguration: UIImage.SymbolConfiguration(weight: .semibold)), for: .normal)
    }

    private func chatButton(_ style: UIButton.Configuration, symbol: String) -> UIButton.Configuration {
        var configuration = style
        configuration.image = UIImage(systemName: symbol)
        configuration.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold)
        configuration.contentInsets = .zero
        return configuration
    }

    private func applyPalette() {
        view.backgroundColor = palette.canvas
        header.backgroundColor = usesLiquidGlass ? .clear : palette.canvas
        composer.backgroundColor = usesLiquidGlass ? .clear : palette.canvas
        if !usesLiquidGlass {
            composerBar.backgroundColor = .white
            composerBar.layer.borderColor = palette.line.cgColor
            [plus, realtime, microphone, discardVoice].forEach { $0.backgroundColor = palette.fill }
            send.tintColor = .white
        }
        topRule.backgroundColor = palette.line
        topRule.isHidden = usesLiquidGlass
        bottomRule.backgroundColor = palette.line
        titleLabel.textColor = palette.ink
        detailLabel.textColor = palette.secondary
        field.textColor = palette.ink
        field.tintColor = palette.accent
        placeholder.textColor = palette.secondary
        notice.textColor = palette.secondary
        errorLabel.textColor = palette.secondary
        spinner.color = palette.accent
        leftButton.tintColor = palette.accent
        newButton.tintColor = palette.accent
        plus.tintColor = palette.accent
        realtime.tintColor = palette.accent
        realtimeDock.apply(palette)
        microphone.tintColor = palette.accent
        discardVoice.tintColor = palette.accent
        recordingGlyph.tintColor = .systemRed
        recordingElapsed.textColor = palette.ink
        send.setNeedsUpdateConfiguration()
        retryButton.tintColor = palette.accent
        updateControls()
    }

    private func updateControls() {
        titleLabel.text = titleLabel.text ?? "Conversations"
        let isChat = screen == "chat"
        leftButton.isHidden = !isChat && !showsCloseButton
        let navigationIcon = UIImage(systemName: isChat ? "chevron.left" : "xmark")
        if var configuration = leftButton.configuration {
            configuration.image = navigationIcon
            leftButton.configuration = configuration
        } else {
            leftButton.setImage(navigationIcon, for: .normal)
        }
        leftButton.accessibilityLabel = isChat ? "Conversations" : "Close chat"
        newButton.isEnabled = ready && !busy
        newButton.isHidden = isChat
        let showsComposer = isChat && realtimeState == nil
        composer.isHidden = !showsComposer
        composer.accessibilityElementsHidden = !showsComposer
        bottomRule.isHidden = !isChat || usesLiquidGlass
        composerHeight.isActive = !showsComposer
        realtimeDockHeight.isActive = realtimeState == nil
        realtimeDock.configure(realtimeState)
        updateMenu()
        updateField()
    }

    private func updateMenu() {
        guard menuFeatures != features || menuReasoning != thinking || plus.menu == nil else { return }
        menuFeatures = features
        menuReasoning = thinking
        let items = ChatAction.all.filter { features[$0.id] == true }
        plus.menu = items.isEmpty ? nil : UIMenu(title: "", children: items.map { item in
            UIAction(title: item.label, image: UIImage(systemName: item.symbol),
                     state: item.id == "reasoning" && thinking ? .on : .off) { [weak self] _ in
                self?.bridge("action", item.id)
            }
        })
    }

    private func updateField() {
        placeholder.isHidden = !field.text.isEmpty
        let eligible = !field.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || hasAttachment
        let canCompose = ready && !busy && realtimeState == nil
        let showsRealtime = features["realtime"] == true && !recording
        send.isEnabled = canCompose && (eligible || recording)
        send.isHidden = showsRealtime && !eligible
        send.accessibilityLabel = recording ? "Send voice message" : "Send message"
        if !usesLiquidGlass {
            send.backgroundColor = send.isEnabled ? palette.accent : palette.secondary
            send.alpha = send.isEnabled ? 1 : 0.56
        }
        plus.isEnabled = canCompose
        plus.isHidden = recording || plus.menu == nil
        realtime.isEnabled = canCompose && !live
        realtime.isHidden = !showsRealtime
        microphone.isEnabled = canRecordVoice
        microphone.isHidden = recording || features["voice"] != true
        discardVoice.isHidden = !recording
    }

    private func fitComposer() {
        guard field.bounds.width > 0 else { return }
        if recording {
            let content = recordingElapsed.font.lineHeight + 20
            fieldHeight.constant = ceil(max(48, content))
            return
        }
        let content = field.sizeThatFits(CGSize(width: field.bounds.width, height: .greatestFiniteMagnitude))
        let insets = field.textContainerInset.top + field.textContainerInset.bottom
        let minimum = max(48, (field.font?.lineHeight ?? 21) + insets)
        let maximum = max(116, minimum)
        let target = ceil(min(maximum, max(minimum, content.height)))
        if fieldHeight.constant != target { fieldHeight.constant = target }
        field.isScrollEnabled = content.height > maximum
    }

    private func connect() {
        capture?.cancelRecording()
        guard let origin else {
            reportLoadingError("Enter a valid HTTPS service URL or a local simulator URL.", retry: false)
            return
        }
        guard appKey.hasPrefix("tp_pk_"), appKey.utf8.count <= 128 else {
            reportLoadingError("Enter the publishable app key from the Topics console.", retry: false)
            return
        }
        started = false
        ready = false
        waitingForIdentity = false
        busy = true
        live = false
        realtimeState = nil
        web.alpha = 0
        overlay.isHidden = false
        spinner.isHidden = false
        spinner.startAnimating()
        errorLabel.text = "Connecting to chat…"
        retryButton.isHidden = true
        _ = web.load(URLRequest(url: origin.embedURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15))
        updateControls()
    }

    private func reportLoadingError(_ message: String, retry: Bool = true) {
        spinner.stopAnimating()
        spinner.isHidden = true
        errorLabel.text = message
        overlay.isHidden = false
        retryButton.isHidden = !retry
    }

    private func begin() {
        guard !started, let origin else { return }
        do {
            let installation = try InstallationKey.get(origin: origin.origin, appKey: appKey)
            started = true
            var configuration: [String: Any] = [
                "appKey": appKey, "platform": platform, "installationKey": installation, "native": true,
                "destination": destination, "requiresIdentity": requiresIdentity, "nativeRealtime": true,
            ]
            configuration.merge(preferences) { _, preference in preference }
            if let identity {
                configuration["identityToken"] = identity
                self.identity = nil
            }
            bridge("start", configuration)
        } catch { reportLoadingError(error.localizedDescription) }
    }

    private func bridge(_ method: String, _ argument: Any = NSNull(), completion: ((Bool) -> Void)? = nil) {
        guard let web, let origin, origin.allows(web.url),
              let arguments = try? JSONSerialization.data(withJSONObject: [method, argument]) else {
            completion?(false)
            return
        }
        // Keep the bridge compatible with OS versions that do not ship the Swift WebKit overlay.
        // JSON encodes bridge arguments as a single safe JavaScript literal.
        let literal = String(decoding: arguments, as: UTF8.self)
            .replacingOccurrences(of: "\u{2028}", with: "\\u2028")
            .replacingOccurrences(of: "\u{2029}", with: "\\u2029")
        let script = """
        (() => {
            const [method, argument] = \(literal);
            const chat = window.TopicsChat;
            if (!chat || typeof chat[method] !== 'function') { return false; }
            chat[method](argument);
            return true;
        })()
        """
        web.evaluateJavaScript(script) { [weak self] value, error in
            let accepted = error == nil && (value as? Bool) == true
            if !accepted && method == "start" { self?.reportLoadingError("Could not start chat. Try again.") }
            completion?(accepted)
        }
    }

    func handle(_ message: WKScriptMessage) {
        guard message.name == "topics", message.webView === web, message.frameInfo.isMainFrame,
              let origin, origin.allows(message.frameInfo.request.url), origin.allows(web.url),
              let content = message.body as? [String: Any], let type = content["type"] as? String else { return }
        switch type {
        case "ready":
            begin()
        case "state":
            receiveState(content)
        case "conversationOpened":
            if let id = content["id"] as? String {
                if currentConversationID != nil && currentConversationID != id {
                    capture?.cancelRecording()
                    view.endEditing(true)
                    resetDraft()
                }
                currentConversationID = id
                destination = ["screen": "conversation", "conversationId": id]
                conversationOpenedHandler?(id)
            }
        case "pick":
            guard let kind = content["kind"] as? String, features[kind] == true else { return }
            capture?.pick(kind)
        case "identityNeeded":
            waitingForIdentity = true
            if let identity {
                self.identity = nil
                setIdentityToken(identity)
            } else if let identityRefreshHandler {
                identityRefreshHandler()
            } else if !ready {
                reportLoadingError("Sign in to your app again to open this chat.", retry: false)
            } else {
                showNotice("Sign in to your app again to reconnect.")
            }
        case "error":
            if let text = content["message"] as? String {
                if ready { showNotice(text) } else { reportLoadingError(text) }
            }
        default:
            break
        }
    }

    private func receiveState(_ state: [String: Any]) {
        guard let nextScreen = state["screen"] as? String, ["list", "chat"].contains(nextScreen) else { return }
        if screen == "chat" && nextScreen == "list" {
            capture?.cancelRecording()
            view.endEditing(true)
            resetDraft()
        }
        if nextScreen == "list" {
            currentConversationID = nil
            destination = ["screen": "conversations"]
        }
        screen = nextScreen
        ready = true
        busy = state["busy"] as? Bool ?? false
        hasAttachment = state["hasAttachment"] as? Bool ?? false
        thinking = state["thinking"] as? Bool ?? false
        live = state["live"] as? Bool ?? false
        features = state["features"] as? [String: Bool] ?? [:]
        let wasRealtime = realtimeState != nil
        realtimeState = nextScreen == "chat" ? ChatRealtimeState(payload: state["realtime"]) : nil
        if !wasRealtime && realtimeState != nil { view.endEditing(true) }
        if !canRecordVoice && recording { capture?.cancelRecording() }
        titleLabel.text = nextScreen == "list" ? "Conversations" : (state["title"] as? String ?? "New chat")
        let name = state["name"] as? String ?? ""
        let mode = state["mode"] as? String
        detailLabel.text = mode == "sandbox" ? (name.isEmpty ? "Sandbox" : name + " · Sandbox") : name
        let theme = state["theme"] as? String ?? "mint"
        overlay.isHidden = true
        spinner.stopAnimating()
        web.alpha = 1
        if themeName != theme {
            themeName = theme
            palette = ChatPalette.named(theme)
            applyPalette()
        } else {
            updateControls()
        }
        if view.window != nil, nextScreen == "chat", wasRealtime != (realtimeState != nil) {
            UIAccessibility.post(notification: .layoutChanged, argument: wasRealtime ? realtime : realtimeDock.status)
        }
        if let target = queuedDestination {
            queuedDestination = nil
            bridge("navigate", target)
        }
    }

    func showNotice(_ message: String) {
        notice.text = String(message.prefix(220))
        noticeHeight.isActive = message.isEmpty
        notice.isHidden = message.isEmpty
        if !message.isEmpty { UIAccessibility.post(notification: .announcement, argument: notice.text) }
    }

    func attach(_ assets: [[String: String]]) {
        guard let first = assets.first else { return }
        showNotice("")
        if assets.count == 1 { bridge("addAsset", first) }
        else {
            bridge("addAssets", assets) { [weak self] accepted in
                if !accepted { self?.bridge("addAsset", first) }
            }
        }
    }

    func updateRecording(elapsed: TimeInterval?) {
        if let elapsed {
            let seconds = Int(elapsed)
            let text = String(format: "%d:%02d", seconds / 60, seconds % 60)
            recordingElapsed.text = text
            recordingIndicator.accessibilityValue = text
        }
        let active = elapsed != nil
        guard recording != active else { return }
        recording = active
        if active {
            view.endEditing(true)
            showNotice("")
            UIAccessibility.post(notification: .announcement, argument: recordingIndicator.accessibilityLabel)
        }
        field.isHidden = active
        recordingIndicator.isHidden = !active
        fitComposer()
        updateField()
    }

    @objc private func recordVoice() { capture?.startRecording() }

    @objc private func startRealtime() {
        guard realtime.isEnabled, !realtime.isHidden, screen == "chat" else { return }
        bridge("action", "realtime")
    }

    @objc private func cancelVoiceRecording() { capture?.cancelRecording() }

    @objc private func interruptRecording() {
        if capture?.hasActiveRecording == true { capture?.cancelRecording() }
    }

    func sendVoice(_ asset: [String: String]) {
        guard canRecordVoice else { return }
        submitDraft(voice: asset)
    }

    private func resetDraft() {
        field.text = ""
        fitComposer()
        showNotice("")
        updateField()
    }

    @objc private func sendMessage() {
        guard send.isEnabled else { return }
        if recording { capture?.finishRecording(send: true) }
        else { submitDraft() }
    }

    private func submitDraft(voice: [String: String]? = nil) {
        let message = field.text ?? ""
        resetDraft()
        busy = true
        updateControls()
        let payload: Any
        let method: String
        if let voice {
            method = "sendVoice"
            payload = ["asset": voice, "text": message] as [String: Any]
        } else {
            method = "send"
            payload = message
        }
        bridge(method, payload) { [weak self] accepted in
            guard let self, !accepted else { return }
            self.busy = false
            if self.field.text.isEmpty { self.field.text = message }
            self.updateField()
            self.showNotice("Could not send this message. Try again.")
        }
    }

    @objc private func reloadChat() { connect() }

    @objc private func navigateBack() {
        if screen == "chat" {
            capture?.cancelRecording()
            resetDraft()
            view.endEditing(true)
            bridge("back")
        } else if let closeHandler {
            closeHandler()
        } else if navigationController?.topViewController === self, navigationController?.viewControllers.count ?? 0 > 1 {
            navigationController?.popViewController(animated: true)
        } else {
            dismiss(animated: true)
        }
    }

    @objc private func newConversation() {
        showNotice("")
        bridge("newChat")
    }
}

/// The chat controller to present or embed in the host app.
@objc(ChatViewController)
public final class ChatViewController: TopicsChatViewController {}

extension TopicsChatViewController: UITextViewDelegate {
    public func textViewDidChange(_ textView: UITextView) {
        fitComposer()
        updateField()
    }

    public func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText replacement: String) -> Bool {
        guard let characters = Range(range, in: textView.text ?? "") else { return false }
        let draft = (textView.text ?? "").replacingCharacters(in: characters, with: replacement)
        return draft.utf16.count <= 6000
    }
}

extension TopicsChatViewController: WKNavigationDelegate, WKUIDelegate {
    public func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let permitted = navigationAction.targetFrame?.isMainFrame == true && origin?.allows(navigationAction.request.url) == true
        decisionHandler(permitted ? .allow : .cancel)
    }

    public func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                        decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        let permitted = navigationResponse.isForMainFrame && origin?.allows(navigationResponse.response.url) == true
        decisionHandler(permitted ? .allow : .cancel)
    }

    public func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
        guard (error as NSError).code != NSURLErrorCancelled else { return }
        reportLoadingError("Could not connect to your Topics service.")
    }

    public func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
        reportLoadingError("The chat screen could not load.")
    }

    public func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        if live {
            live = false
            ready = false
            realtimeState = nil
            updateControls()
        }
        reportLoadingError("Chat paused. Reconnect to continue.")
    }

    public func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                        initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
                        decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        let allowed = type == .microphone && frame.isMainFrame && self.origin?.allows(frame.request.url) == true
            && features["realtime"] == true && Bundle.main.object(forInfoDictionaryKey: "NSMicrophoneUsageDescription") != nil
        decisionHandler(allowed ? .prompt : .deny)
    }
}

@MainActor
private final class TopicsChatBridge: NSObject, WKScriptMessageHandler {
    weak var controller: TopicsChatViewController?

    init(controller: TopicsChatViewController) { self.controller = controller }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        controller?.handle(message)
    }
}
