import UIKit

struct ChatRealtimeState: Equatable {
    enum Phase: String {
        case connecting, listening, switching
    }

    let phase: Phase
    let voice: String
    let voices: [String]
    let muted: Bool

    init?(payload: Any?) {
        guard let values = payload as? [String: Any],
              let voice = values["voice"] as? String else { return nil }
        self.voice = voice
        voices = values["voices"] as? [String] ?? [voice]
        phase = Phase(rawValue: values["phase"] as? String ?? "") ?? .connecting
        muted = values["muted"] as? Bool ?? false
    }

    var status: String {
        switch phase {
        case .connecting: return "Connecting"
        case .switching: return "Changing voice"
        case .listening: return muted ? "Microphone muted" : "Listening"
        }
    }
}

final class ChatRealtimeDock: UIView {
    var onVoice: ((String) -> Void)?
    var onMute: (() -> Void)?
    var onEnd: (() -> Void)?

    let status = UILabel()
    private let voiceButton = UIButton(type: .system)
    private let muteButton = UIButton(type: .system)
    private let endButton = UIButton(type: .system)
    private let orb = UIVisualEffectView()
    private let wash = CAGradientLayer()
    private let waveform = UIImageView()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private var state: ChatRealtimeState?
    private let pulseKey = "voiceWaveform"

    override init(frame: CGRect) {
        super.init(frame: frame)
        isHidden = true
        accessibilityElementsHidden = true
        construct()
        NotificationCenter.default.addObserver(self, selector: #selector(updatePulse),
                                               name: UIAccessibility.reduceMotionStatusDidChangeNotification, object: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Use init(frame:)") }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        wash.frame = orb.contentView.bounds
        wash.cornerRadius = wash.bounds.height / 2
        CATransaction.commit()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        updatePulse()
    }

    private func construct() {
        status.font = .preferredFont(forTextStyle: .footnote)
        status.adjustsFontForContentSizeCategory = true
        status.numberOfLines = 0
        status.textAlignment = .center
        status.accessibilityIdentifier = "topics.realtime.status"

        voiceButton.accessibilityIdentifier = "topics.realtime.voice"
        voiceButton.accessibilityLabel = "Response voice"
        voiceButton.showsMenuAsPrimaryAction = true
        muteButton.accessibilityIdentifier = "topics.realtime.mute"
        muteButton.addTarget(self, action: #selector(toggleMute), for: .touchUpInside)
        endButton.accessibilityIdentifier = "topics.realtime.end"
        endButton.accessibilityLabel = "End real-time"
        endButton.addTarget(self, action: #selector(end), for: .touchUpInside)

        var picker = buttonStyle(symbol: "chevron.down", size: 10)
        picker.imagePlacement = .trailing
        picker.imagePadding = 6
        picker.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 12, bottom: 0, trailing: 12)
        picker.titleLineBreakMode = .byTruncatingTail
        voiceButton.configuration = picker
        muteButton.configuration = buttonStyle(symbol: "mic", size: 17)
        endButton.configuration = buttonStyle(symbol: "xmark", size: 17)

        configureOrbMaterial()
        wash.type = .radial
        wash.startPoint = CGPoint(x: 0.30, y: 0.22)
        wash.endPoint = CGPoint(x: 0.92, y: 0.92)
        orb.contentView.layer.addSublayer(wash)
        orb.contentView.addSubview(waveform)
        orb.contentView.addSubview(spinner)
        orb.accessibilityElementsHidden = true
        waveform.contentMode = .scaleAspectFit
        spinner.hidesWhenStopped = true

        let trailing = UIStackView(arrangedSubviews: [muteButton, endButton])
        trailing.spacing = 6
        let controls = UIView()
        [voiceButton, orb, trailing].forEach(controls.addSubview)
        let content = UIStackView(arrangedSubviews: [status, controls])
        content.axis = .vertical
        content.spacing = 6
        addSubview(content)
        [content, orb, waveform, spinner, voiceButton, trailing].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
        }

        // Keep the footer collapsible while retaining the dock's own layout and controls.
        let dockBottom = content.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8)
        dockBottom.priority = .defaultHigh
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            content.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            content.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            dockBottom,
            orb.topAnchor.constraint(equalTo: controls.topAnchor),
            orb.bottomAnchor.constraint(equalTo: controls.bottomAnchor),
            orb.centerXAnchor.constraint(equalTo: controls.centerXAnchor),
            orb.widthAnchor.constraint(equalToConstant: 70),
            orb.heightAnchor.constraint(equalTo: orb.widthAnchor),
            waveform.centerXAnchor.constraint(equalTo: orb.contentView.centerXAnchor),
            waveform.centerYAnchor.constraint(equalTo: orb.contentView.centerYAnchor),
            spinner.centerXAnchor.constraint(equalTo: orb.contentView.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: orb.contentView.centerYAnchor),
            voiceButton.trailingAnchor.constraint(equalTo: orb.leadingAnchor, constant: -12),
            voiceButton.leadingAnchor.constraint(greaterThanOrEqualTo: controls.leadingAnchor),
            voiceButton.centerYAnchor.constraint(equalTo: orb.centerYAnchor),
            voiceButton.heightAnchor.constraint(equalToConstant: 44),
            trailing.leadingAnchor.constraint(equalTo: orb.trailingAnchor, constant: 12),
            trailing.centerYAnchor.constraint(equalTo: orb.centerYAnchor),
            muteButton.widthAnchor.constraint(equalToConstant: 44),
            muteButton.heightAnchor.constraint(equalTo: muteButton.widthAnchor),
            endButton.widthAnchor.constraint(equalTo: muteButton.widthAnchor),
            endButton.heightAnchor.constraint(equalTo: muteButton.heightAnchor),
        ])
        accessibilityElements = [status, voiceButton, muteButton, endButton]
    }

    private func buttonStyle(symbol: String, size: CGFloat) -> UIButton.Configuration {
        var configuration = UIButton.Configuration.filled()
#if compiler(>=6.2)
        if #available(iOS 26.0, *) { configuration = .glass() }
#endif
        configuration.image = UIImage(systemName: symbol)
        configuration.preferredSymbolConfigurationForImage = .init(pointSize: size, weight: .semibold)
        configuration.cornerStyle = .capsule
        configuration.contentInsets = .zero
        return configuration
    }

    private func configureOrbMaterial() {
#if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            orb.cornerConfiguration = .capsule()
            orb.effect = UIGlassEffect(style: .regular)
            return
        }
#endif
        orb.effect = UIBlurEffect(style: .systemThinMaterial)
        orb.layer.cornerRadius = 35
        orb.clipsToBounds = true
    }

    func apply(_ palette: ChatPalette) {
        status.textColor = palette.secondary
        waveform.tintColor = palette.accent
        spinner.color = palette.accent
        wash.colors = [palette.fill.cgColor, palette.accent.withAlphaComponent(0.13).cgColor, UIColor.clear.cgColor]
        for button in [voiceButton, muteButton, endButton] {
            guard var configuration = button.configuration else { continue }
            configuration.baseBackgroundColor = palette.fill
            configuration.baseForegroundColor = palette.ink
            button.configuration = configuration
        }
    }

    func configure(_ next: ChatRealtimeState?) {
        guard next != state else { return }
        let previous = state
        state = next
        isHidden = next == nil
        accessibilityElementsHidden = isHidden
        guard let next else {
            spinner.stopAnimating()
            updatePulse()
            return
        }

        status.text = next.status
        let listening = next.phase == .listening
        voiceButton.isEnabled = listening && next.voices.count > 1
        muteButton.accessibilityLabel = next.muted ? "Unmute microphone" : "Mute microphone"
        let microphoneSymbol = next.muted ? "mic.slash" : "mic"
        muteButton.configuration?.image = UIImage(systemName: microphoneSymbol)
        waveform.image = UIImage(systemName: next.muted ? microphoneSymbol : "waveform",
                                 withConfiguration: UIImage.SymbolConfiguration(pointSize: 24, weight: .medium))
        waveform.isHidden = !listening
        if listening { spinner.stopAnimating() }
        else { spinner.startAnimating() }

        if previous?.voice != next.voice || previous?.voices != next.voices {
            voiceButton.accessibilityValue = next.voice.capitalized
            voiceButton.configuration?.title = next.voice.capitalized
            voiceButton.menu = UIMenu(children: next.voices.map { voice in
                UIAction(title: voice.capitalized, state: voice == next.voice ? .on : .off) { [weak self] _ in
                    guard voice != self?.state?.voice else { return }
                    self?.onVoice?(voice)
                }
            })
        }
        updatePulse()
    }

    @objc private func updatePulse() {
        guard window != nil, state?.phase == .listening, state?.muted == false, !UIAccessibility.isReduceMotionEnabled else {
            waveform.layer.removeAnimation(forKey: pulseKey)
            return
        }
        guard waveform.layer.animation(forKey: pulseKey) == nil else { return }
        let pulse = CAKeyframeAnimation(keyPath: "transform.scale.y")
        pulse.values = [1, 1.24, 0.90, 1.12, 1]
        pulse.duration = 1.8
        pulse.calculationMode = .cubic
        pulse.repeatCount = .infinity
        waveform.layer.add(pulse, forKey: pulseKey)
    }

    @objc private func toggleMute() { onMute?() }
    @objc private func end() { onEnd?() }
}
