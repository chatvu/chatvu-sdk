import TopicsChat
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = DemoSceneDelegate.self
        return configuration
    }
}

final class DemoSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        window.rootViewController = initialController()
        window.makeKeyAndVisible()
        self.window = window
    }

    private func initialController() -> UIViewController {
        if let tabs = WorkspaceTabsDemo.makeController() { return tabs }
        if let shop = shopChatFromEnvironment() { return shop }
        return WorkspaceHostConfiguration.fromEnvironment()?.makeController() ?? IntegrationViewController()
    }

    private func shopChatFromEnvironment() -> ChatViewController? {
        let env = ProcessInfo.processInfo.environment
        guard env["TOPICS_DEMO_SHOP_HERO"] == "1",
              let origin = URL(string: env["TOPICS_DEMO_ORIGIN"] ?? "http://127.0.0.1:4370"),
              let key = env["TOPICS_DEMO_APP_KEY"], key.hasPrefix("tp_pk_") else { return nil }
        let chat = ChatViewController(baseURL: origin, publishableKey: key)
        chat.themeOverride = "cobalt"
        chat.showsCloseButton = false
        if let identity = env["TOPICS_DEMO_IDENTITY_TOKEN"] { chat.setIdentityToken(identity) }
        chat.startNewConversation()
        return chat
    }
}

final class IntegrationViewController: UIViewController {
    private let origin = UITextField()
    private let key = UITextField()
    private let hint = UILabel()
    private var started = false

    override func viewDidLoad() {
        super.viewDidLoad()
        if ProcessInfo.processInfo.environment["TOPICS_DEMO_SHOWCASE"] == "1" {
            prepareShowcaseDocument()
        }
        overrideUserInterfaceStyle = .light
        view.backgroundColor = UIColor(red: 0.95, green: 0.97, blue: 0.94, alpha: 1)
        let label = UILabel()
        label.text = "AI Chat SDK for Swift"
        label.font = UIFont.preferredFont(forTextStyle: .largeTitle)
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        label.accessibilityTraits.insert(.header)
        let description = UILabel()
        description.text = "Copy the publishable key from Applications → Quickstart to open the SDK."
        description.font = UIFont.preferredFont(forTextStyle: .body)
        description.numberOfLines = 0
        description.textColor = .secondaryLabel

        origin.text = ProcessInfo.processInfo.environment["TOPICS_DEMO_ORIGIN"] ?? "http://127.0.0.1:4370"
        origin.placeholder = "Service URL"
        origin.accessibilityIdentifier = "demo.url"
        key.text = ProcessInfo.processInfo.environment["TOPICS_DEMO_APP_KEY"]
        key.placeholder = "tp_pk_…"
        key.accessibilityIdentifier = "demo.key"
        [origin, key].forEach { field in
            field.autocapitalizationType = .none
            field.autocorrectionType = .no
            field.smartQuotesType = .no
            field.borderStyle = .roundedRect
            field.clearButtonMode = .whileEditing
            field.heightAnchor.constraint(greaterThanOrEqualToConstant: 46).isActive = true
        }
        var config = UIButton.Configuration.filled()
        config.title = "Open chat"
        config.buttonSize = .large
        config.baseBackgroundColor = UIColor(red: 0.13, green: 0.33, blue: 0.23, alpha: 1)
        let open = UIButton(configuration: config)
        open.accessibilityIdentifier = "demo.open"
        open.addAction(UIAction { [weak self] _ in self?.launch() }, for: .touchUpInside)
        hint.textColor = .systemRed
        hint.numberOfLines = 0
        let box = UIStackView(arrangedSubviews: [label, description, origin, key, open, hint])
        box.translatesAutoresizingMaskIntoConstraints = false
        box.axis = .vertical
        box.spacing = 13
        view.addSubview(box)
        NSLayoutConstraint.activate([
            box.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 48),
            box.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 22),
            box.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -22),
        ])
    }

    private func prepareShowcaseDocument() {
        guard let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let url = directory.appendingPathComponent("Project brief.txt")
        guard !FileManager.default.fileExists(atPath: url.path) else { return }
        let contents = "Studio redesign\n\nGoal: simplify onboarding.\nScope: account setup, first project, and the empty state.\nReview: Friday."
        try? contents.write(to: url, atomically: true, encoding: .utf8)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if !started && ProcessInfo.processInfo.environment["TOPICS_DEMO_AUTOSTART"] == "1" {
            started = true
            launch()
        }
    }

    private func launch() {
        let rawURL = origin.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let appKey = key.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard let url = URL(string: rawURL), appKey.hasPrefix("tp_pk_") else {
            hint.text = "Enter the service URL and a publishable app key."
            return
        }
        hint.text = nil
        view.endEditing(true)
        let environment = ProcessInfo.processInfo.environment
        let chat = ChatViewController(baseURL: url, publishableKey: appKey)
        if let identity = environment["TOPICS_DEMO_IDENTITY_TOKEN"] {
            chat.setIdentityToken(identity)
        }
        if let id = environment["TOPICS_DEMO_CONVERSATION_ID"] { chat.openConversation(id: id) }
        else { chat.showConversations() }
        if let hidden = environment["TOPICS_DEMO_HIDDEN_FEATURES"] { chat.hiddenFeatures = hidden.components(separatedBy: ",") }
        present(chat, animated: true)
    }
}
