import React
import UIKit

@objc(TopicsChatNativeManager)
final class TopicsChatNativeManager: RCTViewManager {
    override class func requiresMainQueueSetup() -> Bool { true }

    override func view() -> UIView! { TopicsChatNativeHost() }
}

@objcMembers
private final class TopicsChatNativeHost: UIView {
    var baseURL: String? { didSet { setNeedsLayout() } }
    var publishableKey: String? { didSet { setNeedsLayout() } }
    var identityToken: String? { didSet { setNeedsLayout() } }
    var initialDestination: [String: String]?
    var theme: String? { didSet { if theme != oldValue { chat?.themeOverride = theme } } }
    var hiddenFeatures: [String]? { didSet { if hiddenFeatures != oldValue { chat?.hiddenFeatures = hiddenFeatures ?? [] } } }
    var onIdentityRequired: RCTDirectEventBlock?
    var onConversationOpened: RCTDirectEventBlock?
    private var chat: ChatViewController?
    private var activeURL: URL?
    private var activeKey: String?
    private var deliveredToken: String?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { unmount() }
        else { setNeedsLayout() }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard window != nil,
              let baseURL, let url = URL(string: baseURL),
              let publishableKey, !publishableKey.isEmpty,
              let parent = hostViewController() else { return }
        if activeURL != url || activeKey != publishableKey || chat?.parent !== parent {
            unmount()
            let controller = ChatViewController(baseURL: url, publishableKey: publishableKey)
            controller.platform = "react-native"
            controller.showsCloseButton = false
            controller.themeOverride = theme
            controller.hiddenFeatures = hiddenFeatures ?? []
            controller.identityRefreshHandler = { [weak self] in self?.onIdentityRequired?([:]) }
            controller.conversationOpenedHandler = { [weak self] id in self?.onConversationOpened?(["id": id]) }
            switch initialDestination?["screen"] {
            case "new": controller.startNewConversation()
            case "conversation": controller.openConversation(id: initialDestination?["conversationId"] ?? "")
            default: break
            }
            if let identityToken {
                controller.setIdentityToken(identityToken)
                deliveredToken = identityToken
            }
            parent.addChild(controller)
            controller.view.frame = bounds
            controller.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            addSubview(controller.view)
            controller.didMove(toParent: parent)
            activeURL = url
            activeKey = publishableKey
            chat = controller
        } else if let identityToken, identityToken != deliveredToken {
            chat?.setIdentityToken(identityToken)
            deliveredToken = identityToken
        }
        chat?.view.frame = bounds
    }

    private func hostViewController() -> UIViewController? {
        var responder: UIResponder? = next
        while let current = responder {
            if let controller = current as? UIViewController { return controller }
            responder = current.next
        }
        return nil
    }

    private func unmount() {
        if let chat {
            chat.willMove(toParent: nil)
            chat.view.removeFromSuperview()
            chat.removeFromParent()
        }
        chat = nil
        activeURL = nil
        activeKey = nil
        deliveredToken = nil
    }
}
