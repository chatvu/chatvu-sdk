import SwiftUI
import TopicsChat
import UIKit

@MainActor
enum WorkspaceTabsDemo {
    private enum Stage: String { case before, after }

    static func makeController() -> UITabBarController? {
        let env = ProcessInfo.processInfo.environment
        guard let stage = Stage(rawValue: env["TOPICS_DEMO_WORKSPACE_TABS"] ?? "") else { return nil }
        let controller = WorkspaceTabsController()
        var tabs = env["TOPICS_DEMO_SHOP_TABS"] == "1" ? shopTabs() : workspaceTabs()
        if stage == .after {
            guard let origin = URL(string: env["TOPICS_DEMO_ORIGIN"] ?? "http://127.0.0.1:4370"),
                  let key = env["TOPICS_DEMO_APP_KEY"], key.hasPrefix("tp_pk_") else { return nil }
            let chat = ChatViewController(baseURL: origin, publishableKey: key)
            chat.themeOverride = "cobalt"
            chat.hiddenFeatures = ["screen", "video"]
            if let identity = env["TOPICS_DEMO_IDENTITY_TOKEN"] { chat.setIdentityToken(identity) }
            chat.startNewConversation()
            chat.modalPresentationStyle = .fullScreen
            let entry = UIViewController()
            entry.tabBarItem = tabItem(title: "Chat", symbol: "bubble.left.and.bubble.right", id: "chat")
            controller.chatEntry = entry
            controller.chat = chat
            controller.delegate = controller
            tabs.append(entry)
        }

        controller.overrideUserInterfaceStyle = .light
        controller.viewControllers = tabs
        controller.tabBar.tintColor = .systemBlue
        return controller
    }

    private static func shopTabs() -> [UIViewController] {
        let home = UIHostingController(rootView: TrailSupplyHome())
        home.title = "Trail Supply"
        let orders = WorkspaceList(title: "Orders", sections: [
            .init(title: "Delivered", rows: [
                .init(title: "Order #1042", detail: "Daypack 18", symbol: "shippingbox"),
            ]),
        ])
        let account = WorkspaceList(title: "Account", sections: [
            .init(title: "Trail Supply", rows: [
                .init(title: "Profile", detail: "Trail Supply member", symbol: "person.crop.circle"),
            ]),
        ])
        return [
            tab(home, title: "Home", symbol: "house", id: "home"),
            tab(orders, title: "Orders", symbol: "shippingbox", id: "orders"),
            tab(account, title: "Account", symbol: "person.crop.circle", id: "account"),
        ]
    }

    private static func workspaceTabs() -> [UIViewController] {
        let home = WorkspaceList(title: "Workspace", sections: [
            .init(title: "Today", rows: [
                .init(title: "Review project notes", detail: "Project brief", symbol: "doc.text"),
                .init(title: "Send weekly update", detail: "Team check-in", symbol: "paperplane"),
                .init(title: "Pick a meeting time", detail: "Planning", symbol: "calendar"),
            ]),
            .init(title: "Recent files", rows: [
                .init(title: "Launch checklist", detail: "Updated yesterday", symbol: "checklist"),
                .init(title: "Team handbook", detail: "Shared with the team", symbol: "book.closed"),
            ]),
        ])
        let files = WorkspaceList(title: "Files", sections: [
            .init(title: "Saved", rows: [
                .init(title: "Launch checklist", detail: "Document", symbol: "checklist"),
                .init(title: "Team handbook", detail: "Document", symbol: "book.closed"),
            ]),
        ])
        let account = WorkspaceList(title: "Account", sections: [
            .init(title: "Workspace", rows: [
                .init(title: "Membership", detail: "Workspace member", symbol: "person.crop.circle"),
            ]),
        ])

        return [
            tab(home, title: "Home", symbol: "house", id: "home"),
            tab(files, title: "Files", symbol: "folder", id: "files"),
            tab(account, title: "Account", symbol: "person.crop.circle", id: "account"),
        ]
    }

    private static func tab(_ controller: UIViewController, title: String, symbol: String, id: String) -> UIViewController {
        let navigation = UINavigationController(rootViewController: controller)
        navigation.navigationBar.prefersLargeTitles = true
        navigation.tabBarItem = tabItem(title: title, symbol: symbol, id: id)
        return navigation
    }

    private static func tabItem(title: String, symbol: String, id: String) -> UITabBarItem {
        let item = UITabBarItem(title: title, image: UIImage(systemName: symbol), selectedImage: UIImage(systemName: symbol + ".fill"))
        item.accessibilityIdentifier = "integration.tab." + id
        return item
    }
}

private struct TrailSupplyHome: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Day hiking packs").font(.title2.bold()).accessibilityAddTraits(.isHeader)
                    HStack(spacing: 12) {
                        pack("Daypack 18", detail: "18 L · Short hikes", image: "TrailDaypack",
                             background: Color(red: 0.88, green: 0.91, blue: 0.97))
                        pack("Trail Pack 24", detail: "24 L · Full days", image: "TrailPack",
                             background: Color(red: 0.95, green: 0.89, blue: 0.94))
                    }
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text("Recent order").font(.title2.bold()).accessibilityAddTraits(.isHeader)
                    HStack(spacing: 13) {
                        Image(systemName: "shippingbox").font(.title3).foregroundStyle(Color.accentColor)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Order #1042").font(.headline)
                            Text("Daypack 18").font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("Delivered").font(.footnote.weight(.semibold))
                            .padding(.horizontal, 9).padding(.vertical, 6)
                            .background(Color(red: 0.92, green: 0.93, blue: 0.98), in: Capsule())
                    }
                    .padding(14)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                }
            }
            .padding(.horizontal, 19)
            .padding(.vertical, 16)
        }
        .background(Color(uiColor: .systemGroupedBackground))
    }

    private func pack(_ name: String, detail: String, image: String, background: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(image)
                .resizable().scaledToFit()
                .frame(height: 116)
                .frame(maxWidth: .infinity)
                .background(background, in: RoundedRectangle(cornerRadius: 13))
                .accessibilityHidden(true)
            Text(name).font(.headline)
            Text(detail).font(.footnote).foregroundStyle(.secondary)
        }
        .padding(10)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 17))
    }
}

private final class WorkspaceTabsController: UITabBarController, UITabBarControllerDelegate {
    var chatEntry: UIViewController?
    var chat: ChatViewController?

    func tabBarController(_ tabBarController: UITabBarController, shouldSelect viewController: UIViewController) -> Bool {
        guard viewController === chatEntry, let chat else { return true }
        if presentedViewController == nil { present(chat, animated: true) }
        return false
    }
}

private final class WorkspaceList: UITableViewController {
    struct Row {
        let title: String
        let detail: String
        let symbol: String
    }

    struct Section {
        let title: String
        let rows: [Row]
    }

    private let sections: [Section]

    init(title: String, sections: [Section]) {
        self.sections = sections
        super.init(style: .insetGrouped)
        self.title = title
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Initialize with a title and sections.") }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.allowsSelection = false
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "row")
    }

    override func numberOfSections(in tableView: UITableView) -> Int { sections.count }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { sections[section].rows.count }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? { sections[section].title }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let row = sections[indexPath.section].rows[indexPath.row]
        let cell = tableView.dequeueReusableCell(withIdentifier: "row", for: indexPath)
        var content = UIListContentConfiguration.subtitleCell()
        content.text = row.title
        content.secondaryText = row.detail
        content.image = UIImage(systemName: row.symbol)
        content.imageProperties.tintColor = .systemBlue
        content.imageProperties.reservedLayoutSize = CGSize(width: 23, height: 23)
        cell.contentConfiguration = content
        return cell
    }
}
