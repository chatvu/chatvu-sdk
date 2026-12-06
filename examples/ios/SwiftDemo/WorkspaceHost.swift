import SwiftUI
import TopicsChat

struct WorkspaceHostConfiguration {
    let origin: URL
    let appKey: String
    let identityToken: String?

    static func fromEnvironment() -> Self? {
        let env = ProcessInfo.processInfo.environment
        guard env["TOPICS_DEMO_WORKSPACE_HOST"] == "1",
              let origin = URL(string: env["TOPICS_DEMO_ORIGIN"] ?? "http://127.0.0.1:4370"),
              let key = env["TOPICS_DEMO_APP_KEY"], key.hasPrefix("tp_pk_") else { return nil }
        return Self(origin: origin, appKey: key, identityToken: env["TOPICS_DEMO_IDENTITY_TOKEN"])
    }

    @MainActor func makeController() -> UIViewController {
        UIHostingController(rootView: WorkspaceHost(configuration: self))
    }
}

private struct WorkspaceHost: View {
    let configuration: WorkspaceHostConfiguration
    @State private var chat: ChatViewController?
    @State private var showsChat = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Workspace")
                        .font(.title2.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button("Chat") { openChat(history: true) }
                        .font(.body.weight(.medium))
                        .frame(minWidth: 48, minHeight: 44)
                        .accessibilityIdentifier("workspace.chat")
                }

                ZStack(alignment: .topLeading) {
                    Button("Start a chat") { openChat(history: false) }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("workspace.start")
                        .opacity(showsChat ? 0 : 1)
                        .accessibilityHidden(showsChat)
                        .allowsHitTesting(!showsChat)
                    if let chat {
                        EmbeddedWorkspaceChat(controller: chat)
                            .frame(height: 467)
                            .clipShape(RoundedRectangle(cornerRadius: 19))
                            .overlay {
                                RoundedRectangle(cornerRadius: 19)
                                    .strokeBorder(Color(uiColor: .separator).opacity(0.42))
                                    .allowsHitTesting(false)
                            }
                            .opacity(showsChat ? 1 : 0)
                            .accessibilityHidden(!showsChat)
                            .allowsHitTesting(showsChat)
                    }
                }
            }
            .padding(.horizontal, 17)
            .padding(.top, 8)
            .padding(.bottom, 18)
            .frame(maxWidth: 540)
            .frame(maxWidth: .infinity)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .preferredColorScheme(.light)
    }

    private func openChat(history: Bool) {
        let controller = chat ?? ChatViewController(baseURL: configuration.origin, publishableKey: configuration.appKey)
        if chat == nil {
            controller.themeOverride = "cobalt"
            controller.hiddenFeatures = ["screen", "video"]
            if let identity = configuration.identityToken { controller.setIdentityToken(identity) }
            controller.closeHandler = { [presentation = $showsChat] in presentation.wrappedValue = false }
        }
        if history { controller.showConversations() }
        else { controller.startNewConversation() }
        chat = controller
        showsChat = true
    }
}

private struct EmbeddedWorkspaceChat: UIViewControllerRepresentable {
    let controller: ChatViewController

    func makeUIViewController(context: Context) -> ChatViewController { controller }
    func updateUIViewController(_ controller: ChatViewController, context: Context) {}
}
