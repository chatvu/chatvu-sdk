import XCTest
import UIKit

final class ChatFlowTests: XCTestCase {
    let reply = "Start with three outcomes"
    let prompt = "Help me plan my week"
    private let swiftId = "ai.topics.b2b.demo.swift"
    private var showcase: Bool { ProcessInfo.processInfo.environment["TOPICS_TEST_SHOWCASE"] == "1" }
    private var checkSupport: Bool { ProcessInfo.processInfo.environment["TOPICS_TEST_SUPPORT"] == "1" }

    func test01SwiftNativeChat() throws {
        try exercise(bundleId: swiftId, captureName: "Swift chat", checkSnapshot: true)
    }

    func test02ObjectiveCNativeChat() throws {
        try exercise(bundleId: "ai.topics.b2b.demo.objc", captureName: "Objective-C chat", checkSnapshot: false)
    }

    func test03SwiftSavedConversation() throws {
        try openSavedConversation(bundleId: swiftId, tokenVariable: "TOPICS_TEST_SWIFT_IDENTITY")
    }

    func test04ObjectiveCSavedConversation() throws {
        try openSavedConversation(bundleId: "ai.topics.b2b.demo.objc", tokenVariable: "TOPICS_TEST_OBJC_IDENTITY")
    }

    func test05SwiftUserContext() throws {
        try exerciseUserContext(bundleId: swiftId, tokenVariable: "TOPICS_TEST_SWIFT_IDENTITY")
    }

    func test06ObjectiveCUserContext() throws {
        try exerciseUserContext(bundleId: "ai.topics.b2b.demo.objc", tokenVariable: "TOPICS_TEST_OBJC_IDENTITY")
    }

    private func exerciseUserContext(bundleId: String, tokenVariable: String) throws {
        let env = ProcessInfo.processInfo.environment
        try XCTSkipUnless(env["TOPICS_TEST_USER_CONTEXT"] == "1", "Run the local user context fixture.")
        continueAfterFailure = false
        let app = try launch(bundleId, configuration: ["TOPICS_DEMO_IDENTITY_TOKEN": try XCTUnwrap(env[tokenVariable])])
        let create = app.buttons["topics.new"]
        let canTap = NSPredicate(format: "exists == true AND enabled == true")
        expectation(for: canTap, evaluatedWith: create)
        waitForExpectations(timeout: 20)
        create.tap()

        let composer = app.textViews["topics.message"]
        XCTAssertTrue(composer.waitForExistence(timeout: 12))
        XCTAssertTrue(answer(containing: "How can I help?", in: app).waitForExistence(timeout: 10))
        let question = "What does my plan cost, and what add-on is available?"
        composer.tap()
        composer.typeText(question)
        app.buttons["topics.send"].tap()

        XCTAssertTrue(answer(containing: question, in: app).waitForExistence(timeout: 12))
        XCTAssertTrue(answer(containing: "$30 per month", in: app).waitForExistence(timeout: 20))
        XCTAssertTrue(answer(containing: "Priority Support", in: app).waitForExistence(timeout: 12))
        XCTAssertFalse(answer(containing: "QA-PLAN-63759", in: app).exists)
        XCTAssertFalse(answer(containing: "Private offers.txt", in: app).exists)
    }

    private func openSavedConversation(bundleId: String, tokenVariable: String) throws {
        let environment = ProcessInfo.processInfo.environment
        try XCTSkipUnless(environment["TOPICS_TEST_CONVERSATION_ID"] != nil, "Supply a seeded conversation to check deep links.")
        let app = try launch(bundleId, configuration: [
            "TOPICS_DEMO_CONVERSATION_ID": try XCTUnwrap(environment["TOPICS_TEST_CONVERSATION_ID"]),
            "TOPICS_DEMO_IDENTITY_TOKEN": try XCTUnwrap(environment[tokenVariable]),
            "TOPICS_DEMO_HIDDEN_FEATURES": "screen,reasoning",
        ])
        XCTAssertTrue(app.textViews["topics.message"].waitForExistence(timeout: 20))
        XCTAssertTrue(answer(containing: reply, in: app).waitForExistence(timeout: 12))
        XCTAssertFalse(app.buttons["topics.more"].exists, "Local preferences hide the otherwise enabled tools.")
        app.buttons["topics.navigation"].tap()
        let row = app.webViews.buttons.containing(NSPredicate(format: "label CONTAINS %@", prompt)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 12))
    }

    private func exercise(bundleId: String, captureName: String, checkSnapshot: Bool) throws {
        continueAfterFailure = false
        let app = try launch(bundleId)
        let create = app.buttons["topics.new"]
        let start = NSPredicate(format: "exists == true AND enabled == true")
        expectation(for: start, evaluatedWith: create)
        waitForExpectations(timeout: 25)
        let titleLabel = app.staticTexts["topics.title"]
        let navigation = app.buttons["topics.navigation"]
        XCTAssertTrue(titleLabel.exists)
        XCTAssertGreaterThanOrEqual(navigation.frame.width, 44)
        XCTAssertGreaterThanOrEqual(titleLabel.frame.minX - navigation.frame.maxX, 10)
        XCTAssertGreaterThanOrEqual(create.frame.minX - titleLabel.frame.maxX, 10)
        XCTAssertGreaterThanOrEqual(navigation.frame.minX - app.frame.minX, 16)
        if showcase && checkSnapshot {
            captureRegion("ios-header-proof", in: app, around: navigation.frame.union(create.frame).union(titleLabel.frame))
        }
        create.tap()

        let composer = app.textViews["topics.message"]
        XCTAssertTrue(composer.waitForExistence(timeout: 12))
        XCTAssertFalse(app.buttons["topics.realtime"].exists, "Sandbox should hide the Real-time entry.")
        let more = app.buttons["topics.more"]
        XCTAssertTrue(more.waitForExistence(timeout: 10), "Enabled app tools should make the plus menu visible.")
        more.tap()
        let reasoning = app.buttons["Reasoning"]
        XCTAssertTrue(reasoning.waitForExistence(timeout: 7))
        if checkSnapshot {
            app.staticTexts["topics.title"].tap()
        } else {
            reasoning.tap()
        }

        composer.tap()
        composer.typeText(prompt)
        let keyboard = app.keyboards.firstMatch
        if keyboard.waitForExistence(timeout: 3) {
            XCTAssertLessThanOrEqual(composer.frame.maxY, keyboard.frame.minY + 1, "The native composer stays above the keyboard.")
            if checkSnapshot { capture("Studio keyboard", in: app) }
        }
        let send = app.buttons["topics.send"]
        XCTAssertTrue(send.isEnabled)
        if showcase && checkSnapshot {
            let microphone = app.buttons["topics.microphone"].frame
            captureRegion("ios-v2-composer", in: app, around: composer.frame.union(more.frame).union(microphone).union(send.frame), padding: 8)
        }
        send.tap()
        let transcript = app.webViews
        let assistant = transcript.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", reply)).firstMatch
        XCTAssertTrue(assistant.waitForExistence(timeout: 25), "The WKWebView should show the streamed answer.")
        if checkSupport {
            let share = transcript.buttons["Share with support"].firstMatch
            expectation(for: start, evaluatedWith: share)
            waitForExpectations(timeout: 12)
            share.tap()
            let confirm = transcript.buttons["Send to support"].firstMatch
            XCTAssertTrue(confirm.waitForExistence(timeout: 7))
            confirm.tap()
            let stopSharing = transcript.buttons["Stop sharing"].firstMatch
            XCTAssertTrue(stopSharing.waitForExistence(timeout: 8))
            capture("\(captureName) shared with support", in: app)
        }
        let back = app.buttons["topics.navigation"]
        back.tap()
        XCTAssertTrue(create.waitForExistence(timeout: 10))
        if checkSnapshot {
            create.tap()
            XCTAssertTrue(composer.waitForExistence(timeout: 12))
            let checklist = "Give me a quick meeting checklist"
            composer.tap()
            composer.typeText(checklist)
            send.tap()
            expectation(for: start, evaluatedWith: more)
            waitForExpectations(timeout: 15)
            back.tap()
            XCTAssertTrue(create.waitForExistence(timeout: 10))
            let checklistRow = transcript.buttons.containing(NSPredicate(format: "label CONTAINS %@", checklist)).firstMatch
            XCTAssertTrue(checklistRow.waitForExistence(timeout: 10))
            capture("Studio conversations", in: app)
            if showcase {
                let previousRow = transcript.buttons.containing(NSPredicate(format: "label CONTAINS %@", prompt)).firstMatch
                XCTAssertTrue(previousRow.exists)
                captureBand("ios-v2-history", in: app, around: checklistRow.frame.union(previousRow.frame), padding: 8)
            }
        }
        let title = transcript.buttons.containing(NSPredicate(format: "label CONTAINS %@", prompt)).firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 12), "Chat history should retain the conversation.")
        title.tap()
        XCTAssertTrue(assistant.waitForExistence(timeout: 12), "The previous assistant response should reload.")
        capture(captureName, in: app)
        if checkSnapshot {
            if showcase {
                let sent = transcript.staticTexts[prompt].firstMatch
                XCTAssertTrue(sent.exists)
                XCTAssertFalse(transcript.staticTexts["Assistant"].firstMatch.exists)
                captureBand("ios-v2-reply", in: app, around: sent.frame.union(assistant.frame), padding: 14)
            }
            more.tap()
            if showcase {
                let menuItems = ["Photo library", "Document", "Reasoning"].map { app.buttons[$0] }
                for item in menuItems { XCTAssertTrue(item.waitForExistence(timeout: 7)) }
                XCTAssertFalse(app.buttons["Screen snapshot"].exists)
                XCTAssertFalse(app.buttons["Video frames"].exists)
                XCTAssertFalse(app.buttons["Voice note"].exists)
                let menu = menuItems.map(\.frame).reduce(more.frame) { $0.union($1) }
                captureBand("ios-v2-menu", in: app, around: menu, padding: 10)
                return
            }
            let snapshot = app.buttons["Screen snapshot"]
            XCTAssertTrue(snapshot.waitForExistence(timeout: 7))
            capture("Studio actions", in: app)
            snapshot.tap()
            let attach = app.alerts.buttons["Attach snapshot"]
            XCTAssertTrue(attach.waitForExistence(timeout: 7))
            attach.tap()
            let pending = transcript.buttons.containing(NSPredicate(format: "label CONTAINS %@", "Screen snapshot.jpg")).firstMatch
            XCTAssertTrue(pending.waitForExistence(timeout: 15))
            XCTAssertTrue(send.isEnabled, "An attachment should be sendable without a text message.")
            send.tap()
            let received = transcript.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "I received Screen snapshot.jpg")).firstMatch
            XCTAssertTrue(received.waitForExistence(timeout: 18), "The sandbox should confirm that the snapshot reached the backend.")
        }
    }

    func test10ReasoningShowcase() throws {
        let app = try showcaseChat()
        try action("Reasoning", in: app)
        let label = app.webViews.staticTexts["Reasoning on"].firstMatch
        XCTAssertTrue(label.waitForExistence(timeout: 8))
        let remove = pending("Reasoning", in: app)
        XCTAssertTrue(remove.exists)
        captureComposer("ios-v2-reasoning", pending: label.frame.union(remove.frame), in: app)
        remove.tap()
        XCTAssertFalse(label.exists)
    }

    func test11RecordVoiceNoteShowcase() throws {
        let app = try showcaseChat()
        let microphone = app.buttons["topics.microphone"]
        XCTAssertTrue(microphone.waitForExistence(timeout: 8))
        captureComposer("ios-v2-voice-start", pending: microphone.frame, in: app)
        microphone.tap()
        let authorization = app.alerts.buttons["Allow"].firstMatch
        if authorization.waitForExistence(timeout: 2) { authorization.tap() }
        let recorder = app.descendants(matching: .any)["topics.recording"].firstMatch
        XCTAssertTrue(recorder.waitForExistence(timeout: 9))
        XCTAssertFalse(app.alerts.firstMatch.exists, "Recording should stay in the composer.")
        let discard = app.buttons["topics.discardVoice"]
        let send = app.buttons["topics.send"]
        XCTAssertTrue(discard.exists && send.isHittable)
        expectation(for: NSPredicate(format: "value != %@", "0:00"), evaluatedWith: recorder)
        waitForExpectations(timeout: 8)
        captureBand("ios-v2-voice-recording", in: app, around: recorder.frame.union(discard.frame).union(send.frame), padding: 8)
        discard.tap()
        XCTAssertTrue(app.textViews["topics.message"].waitForExistence(timeout: 5))
        XCTAssertFalse(pending("Voice note", in: app).exists)
        XCTAssertFalse(send.isEnabled, "Discarding a recording must not add an attachment.")

        microphone.tap()
        XCTAssertTrue(recorder.waitForExistence(timeout: 6))
        expectation(for: NSPredicate(format: "value != %@", "0:00"), evaluatedWith: recorder)
        waitForExpectations(timeout: 8)
        send.tap()
        let reply = answer(containing: "I received Voice note.m4a", in: app)
        XCTAssertTrue(reply.waitForExistence(timeout: 15), "The explicit Send action uploads the recording.")
    }

    func test12DocumentShowcase() throws {
        let app = try showcaseChat()
        try action("Document", in: app)
        let browse = app.buttons["Browse"].firstMatch
        if browse.waitForExistence(timeout: 4) { browse.tap() }
        let file = app.cells.matching(NSPredicate(format: "label BEGINSWITH %@", "Project brief")).firstMatch
        if !file.exists {
            let search = app.searchFields.firstMatch
            XCTAssertTrue(search.waitForExistence(timeout: 7))
            search.tap()
            search.typeText("Project brief")
        }
        XCTAssertTrue(file.waitForExistence(timeout: 12), String(app.debugDescription.suffix(9000)))
        file.tap()
        let fileName = app.webViews.staticTexts["Project brief.txt"].firstMatch
        XCTAssertTrue(fileName.waitForExistence(timeout: 12))
        let remove = pending("Project brief.txt", in: app)
        XCTAssertTrue(remove.exists)
        captureComposer("ios-v2-document", pending: fileName.frame.union(remove.frame), in: app)
        app.buttons["topics.send"].tap()
        XCTAssertTrue(answer(containing: "I received Project brief.txt", in: app).waitForExistence(timeout: 12))
    }

    func test13PhotoShowcase() throws {
        let app = try showcaseChat()
        try action("Photo library", in: app)
        let photo = pickerAsset("Photo", in: app)
        XCTAssertTrue(photo.waitForExistence(timeout: 10), String(app.debugDescription.prefix(7000)))
        let privacy = app.staticTexts["Private Access to Photos"].firstMatch
        if privacy.exists {
            let close = app.coordinate(withNormalizedOffset: .zero).withOffset(
                CGVector(dx: app.frame.width - 37, dy: privacy.frame.midY - app.frame.minY))
            close.tap()
            XCTAssertTrue(privacy.waitForNonExistence(timeout: 5))
        }
        capture("Studio system photo picker", in: app)
        photo.tap()
        let label = answer(containing: ".jpg", in: app)
        XCTAssertTrue(label.waitForExistence(timeout: 14))
        let remove = pending(".jpg", in: app)
        XCTAssertTrue(remove.exists)
        captureComposer("ios-v2-photo", pending: label.frame.union(remove.frame), in: app)
        app.buttons["topics.send"].tap()
        XCTAssertTrue(answer(containing: "Your attachment reached the chat", in: app).waitForExistence(timeout: 12))
    }

    func test20WorkspaceHero() throws {
        let env = ProcessInfo.processInfo.environment
        try XCTSkipUnless(env["TOPICS_TEST_WORKSPACE_HERO"] == "1", "Use the local workspace chat capture fixture.")
        continueAfterFailure = false
        let app = try launch(swiftId, configuration: [
            "TOPICS_DEMO_WORKSPACE_HOST": "1",
            "TOPICS_DEMO_IDENTITY_TOKEN": try XCTUnwrap(env["TOPICS_TEST_WORKSPACE_IDENTITY"]),
        ])

        let entry = app.buttons["workspace.start"]
        XCTAssertTrue(entry.waitForExistence(timeout: 10))
        entry.tap()
        let composer = app.textViews["topics.message"]
        XCTAssertTrue(composer.waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["workspace.chat"].exists)
        XCTAssertTrue(app.staticTexts["Workspace"].exists)
        XCTAssertTrue(answer(containing: "How can I help?", in: app).waitForExistence(timeout: 10))
        capture("hero-chat-ready", in: app)

        let prompt = "Can I change my email?"
        let row = app.webViews.buttons.containing(NSPredicate(format: "label CONTAINS %@", prompt)).firstMatch
        let first = answer(containing: "select Change email", in: app)
        let followUp = answer(containing: "use it to sign in", in: app)
        let send = app.buttons["topics.send"]
        let tools = app.buttons["topics.more"]
        func sendAndReopen(_ message: String, reply: XCUIElement) {
            composer.tap()
            composer.typeText(message)
            send.tap()
            XCTAssertTrue(reply.waitForExistence(timeout: 15))
            expectation(for: NSPredicate(format: "exists == true AND enabled == true"), evaluatedWith: tools)
            waitForExpectations(timeout: 8)
            app.buttons["topics.navigation"].tap()
            XCTAssertTrue(row.waitForExistence(timeout: 10))
            row.tap()
            XCTAssertTrue(reply.waitForExistence(timeout: 10))
            XCTAssertFalse(app.webViews.staticTexts["Assistant"].firstMatch.exists)
            XCTAssertEqual(app.webViews.switches.count, 0)
        }

        sendAndReopen(prompt, reply: first)
        capture("hero-chat-reply", in: app)
        sendAndReopen("Will I need to sign in again?", reply: followUp)
        capture("hero-chat-follow-up", in: app)

        app.buttons["workspace.chat"].tap()
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertTrue(app.webViews.buttons.containing(NSPredicate(format: "label CONTAINS %@", "Where are my saved files?")).firstMatch.exists)
        capture("hero-chat-history", in: app)
        row.tap()
        XCTAssertTrue(followUp.waitForExistence(timeout: 10), "The follow-up remains in the workspace conversation.")
    }

    func test21WorkspaceTabIntegration() throws {
        let env = ProcessInfo.processInfo.environment
        try XCTSkipUnless(env["TOPICS_TEST_WORKSPACE_INTEGRATION"] == "1", "Use the local Trail Supply integration fixture.")
        continueAfterFailure = false
        let storefrontLabels = ["Day hiking packs", "Daypack 18", "Trail Pack 24", "Recent order", "Order #1042", "Delivered"]

        func tab(_ title: String, in app: XCUIApplication) -> XCUIElement {
            app.tabBars.firstMatch.buttons.matching(NSPredicate(
                format: "identifier == %@ OR label == %@", "integration.tab." + title.lowercased(), title
            )).firstMatch
        }

        func home(_ app: XCUIApplication) -> [CGRect] {
            XCTAssertTrue(app.navigationBars["Trail Supply"].waitForExistence(timeout: 12))
            for title in ["Home", "Orders", "Account"] { XCTAssertTrue(tab(title, in: app).exists) }
            return storefrontLabels.map { title in
                let label = app.staticTexts[title].firstMatch
                XCTAssertTrue(label.exists)
                return label.frame
            }
        }

        let before = try launch(swiftId, configuration: [
            "TOPICS_DEMO_WORKSPACE_TABS": "before", "TOPICS_DEMO_SHOP_TABS": "1",
        ])
        let originalRows = home(before)
        XCTAssertFalse(tab("Chat", in: before).exists)
        capture("integration-before", in: before)
        before.terminate()

        let after = try launch(swiftId, configuration: [
            "TOPICS_DEMO_WORKSPACE_TABS": "after", "TOPICS_DEMO_SHOP_TABS": "1",
            "TOPICS_DEMO_APP_KEY": try XCTUnwrap(env["TOPICS_TEST_SHOP_APP_KEY"]),
            "TOPICS_DEMO_IDENTITY_TOKEN": try XCTUnwrap(env["TOPICS_TEST_SHOP_INTEGRATION_IDENTITY"]),
        ])
        XCTAssertEqual(home(after), originalRows, "Adding Chat keeps the same storefront layout.")
        let chat = tab("Chat", in: after)
        XCTAssertTrue(chat.exists && chat.isHittable)
        capture("integration-after", in: after)

        chat.tap()
        let composer = after.textViews["topics.message"]
        XCTAssertTrue(composer.waitForExistence(timeout: 15))
        let question = "Which pack suits a short hike?"
        let followUp = "What if I stay out all day in the rain?"
        let first = answer(containing: "Choose Daypack 18.", in: after)
        let second = answer(containing: "Add the Pack Cover to keep your gear dry.", in: after)
        let tools = after.buttons["topics.more"]
        func send(_ text: String, reply: XCUIElement) {
            composer.tap()
            composer.typeText(text)
            after.buttons["topics.send"].tap()
            XCTAssertTrue(reply.waitForExistence(timeout: 15))
            expectation(for: NSPredicate(format: "exists == true AND enabled == true"), evaluatedWith: tools)
            waitForExpectations(timeout: 8)
        }
        send(question, reply: first)
        send(followUp, reply: second)

        after.buttons["topics.navigation"].tap()
        let conversation = after.webViews.buttons.containing(NSPredicate(format: "label CONTAINS %@", question)).firstMatch
        XCTAssertTrue(conversation.waitForExistence(timeout: 10))
        conversation.tap()
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        XCTAssertTrue(second.waitForExistence(timeout: 10))
        XCTAssertTrue(answer(containing: question, in: after).exists)
        XCTAssertTrue(answer(containing: followUp, in: after).exists)
        XCTAssertFalse(after.tabBars.firstMatch.exists, "Chat is presented as its own screen.")
        XCTAssertTrue(composer.isHittable)
        XCTAssertFalse(after.webViews.staticTexts["Assistant"].firstMatch.exists)
        capture("integration-chat-full", in: after)

        after.buttons["topics.navigation"].tap()
        let close = after.buttons["Close chat"]
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        close.tap()
        XCTAssertEqual(home(after), originalRows)
        XCTAssertTrue(chat.isHittable)
    }

    func test22ShopHero() throws {
        let env = ProcessInfo.processInfo.environment
        try XCTSkipUnless(env["TOPICS_TEST_SHOP_HERO"] == "1", "Use the local Trail Supply fixture.")
        continueAfterFailure = false
        let app = try launch(swiftId, configuration: [
            "TOPICS_DEMO_SHOP_HERO": "1",
            "TOPICS_DEMO_APP_KEY": try XCTUnwrap(env["TOPICS_TEST_SHOP_APP_KEY"]),
            "TOPICS_DEMO_IDENTITY_TOKEN": try XCTUnwrap(env["TOPICS_TEST_SHOP_IDENTITY"]),
        ])
        let selection = env["TOPICS_TEST_SHOP_SCENE"] ?? ""
        if selection == "rating" {
            captureShopRating(in: app)
            return
        }
        let scenes = [
            ("delivery", "How long does delivery take?", ["Standard delivery takes 3–5 business days.", "Express delivery takes 1–2 business days."]),
            ("fit", "Will my bottle fit the Daypack 18?", ["A 500 ml bottle fits in the Daypack 18 side pocket."]),
            ("use", "When should I use the Pack Cover?", ["On your Trail Pack 24 in steady rain.", "When your pack sits outside in the rain."]),
            ("next", "What else should I bring for a day hike?", ["A 500 ml bottle and a light layer are useful additions."]),
        ].filter { selection.isEmpty || $0.0 == selection }
        XCTAssertFalse(scenes.isEmpty, "Choose delivery, fit, use, next, or rating.")
        let composer = app.textViews["topics.message"]
        let tools = app.buttons["topics.more"]
        let enabled = NSPredicate(format: "exists == true AND enabled == true")
        for (index, (name, question, expected)) in scenes.enumerated() {
            XCTAssertTrue(composer.waitForExistence(timeout: 15))
            XCTAssertTrue(app.staticTexts["Trail Supply"].exists)
            composer.tap()
            composer.typeText(question)
            app.buttons["topics.send"].tap()
            let replies = expected.map { answer(containing: $0, in: app) }
            for reply in replies { XCTAssertTrue(reply.waitForExistence(timeout: 15)) }
            expectation(for: enabled, evaluatedWith: tools)
            waitForExpectations(timeout: 8)

            let sent = app.webViews.staticTexts[question].firstMatch
            XCTAssertTrue(sent.exists)
            XCTAssertFalse(app.webViews.staticTexts["Assistant"].firstMatch.exists)
            XCTAssertEqual(app.webViews.switches.count, 0)
            XCTAssertFalse(app.tabBars.firstMatch.exists)
            var exchange = replies.reduce(sent.frame) { $0.union($1.frame) }
            exchange.size.height = max(exchange.height, 140)
            captureBand("hero-shop-" + name, in: app, around: exchange, padding: 16)

            if index < scenes.count - 1 {
                app.buttons["topics.navigation"].tap()
                let new = app.buttons["topics.new"]
                expectation(for: enabled, evaluatedWith: new)
                waitForExpectations(timeout: 10)
                new.tap()
            }
        }
    }

    private func captureShopRating(in app: XCUIApplication) {
        let question = answer(containing: "How was your purchase?", in: app)
        let product = answer(containing: "Daypack 18", in: app)
        let purchase = answer(containing: "Purchased", in: app)
        let stars = (1...5).map { ratingStar($0, in: app) }
        XCTAssertTrue(question.waitForExistence(timeout: 20))
        XCTAssertTrue(app.textViews["topics.message"].exists)
        XCTAssertTrue(product.exists && purchase.exists)
        XCTAssertTrue(stars.allSatisfy(\.exists))
        XCTAssertFalse(app.webViews.buttons["Submit rating"].exists)
        XCTAssertFalse(app.webViews.buttons["Skip"].exists)

        stars[2].tap()
        XCTAssertTrue(savedRating(3, in: app).waitForExistence(timeout: 10))
        stars[3].tap()
        let confirmation = savedRating(4, in: app)
        XCTAssertTrue(confirmation.waitForExistence(timeout: 10))
        let card = stars.reduce(question.frame.union(product.frame).union(purchase.frame).union(confirmation.frame)) {
            $0.union($1.frame)
        }
        captureBand("hero-shop-rating", in: app, around: card, padding: 14)
        capture("hero-shop-rating-source", in: app)
    }

    func test23SwiftAutomaticRating() throws {
        try exerciseAutomaticRating(bundleId: swiftId, tokenVariable: "TOPICS_TEST_SWIFT_IDENTITY", firstScore: 4, updatedScore: 5)
    }

    func test24ObjectiveCAutomaticRating() throws {
        try exerciseAutomaticRating(bundleId: "ai.topics.b2b.demo.objc", tokenVariable: "TOPICS_TEST_OBJC_IDENTITY", firstScore: 2, updatedScore: 3)
    }

    private func exerciseAutomaticRating(bundleId: String, tokenVariable: String, firstScore: Int, updatedScore: Int) throws {
        let env = ProcessInfo.processInfo.environment
        try XCTSkipUnless(env["TOPICS_TEST_PRODUCT_RATING_AUTOMATIC"] == "1", "Use the local automatic rating fixture.")
        continueAfterFailure = false
        let app = try launch(bundleId, configuration: ["TOPICS_DEMO_IDENTITY_TOKEN": try XCTUnwrap(env[tokenVariable])])
        let newChat = app.buttons["topics.new"]
        let enabled = NSPredicate(format: "exists == true AND enabled == true")
        expectation(for: enabled, evaluatedWith: newChat)
        waitForExpectations(timeout: 20)
        newChat.tap()

        let composer = app.textViews["topics.message"]
        XCTAssertTrue(composer.waitForExistence(timeout: 12))
        let question = answer(containing: "How was your purchase?", in: app)
        XCTAssertFalse(question.exists)
        func send(_ text: String) {
            composer.tap()
            composer.typeText(text)
            app.buttons["topics.send"].tap()
        }
        func reopen() {
            app.buttons["topics.navigation"].tap()
            let row = app.webViews.buttons.containing(NSPredicate(format: "label CONTAINS %@", prompt)).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 12))
            row.tap()
            XCTAssertTrue(composer.waitForExistence(timeout: 12))
        }

        send(prompt)
        let firstReply = answer(containing: "Leave Friday afternoon open for anything that slips.", in: app)
        XCTAssertTrue(firstReply.waitForExistence(timeout: 15))
        XCTAssertFalse(question.exists, "No rating card is shown after the first reply.")
        reopen()
        XCTAssertTrue(firstReply.waitForExistence(timeout: 10))
        XCTAssertFalse(question.exists, "Reopening after the first reply should still show no offer.")

        let followUp = "I used my Daypack 18 this week. Can I wash it?"
        send(followUp)
        XCTAssertTrue(question.waitForExistence(timeout: 20), "Show the offer in the open chat when the second reply completes.")
        let product = app.webViews.staticTexts["Daypack 18"].firstMatch
        XCTAssertTrue(product.exists)
        XCTAssertFalse(app.webViews.staticTexts["Trail Pack 24"].firstMatch.exists)
        reopen()
        XCTAssertTrue(question.waitForExistence(timeout: 10))
        XCTAssertTrue(product.exists)
        XCTAssertFalse(answer(containing: "Purchased ", in: app).exists)
        XCTAssertFalse(app.webViews.buttons["Submit rating"].exists)
        XCTAssertFalse(app.webViews.buttons["Skip"].exists)

        let initialReceipt = savedRating(firstScore, in: app)
        let currentReceipt = savedRating(updatedScore, in: app)
        XCTAssertFalse(initialReceipt.exists || currentReceipt.exists)
        let recordCapture = bundleId == swiftId && env["TOPICS_TEST_PRODUCT_RATING_CAPTURE"] == "1"
        let care = answer(containing: "Check the care label before washing.", in: app)
        let first = ratingStar(firstScore, in: app)
        XCTAssertTrue(first.exists)
        if recordCapture {
            XCTAssertTrue(care.waitForExistence(timeout: 10))
            capture("ios-automatic-rating-offer", in: app)
            captureBand("purchase-feedback-offer", in: app, around: care.frame.union(first.frame), padding: 14)
        }
        first.tap()
        XCTAssertTrue(initialReceipt.waitForExistence(timeout: 10))
        if recordCapture {
            captureBand("purchase-feedback-stars", in: app, around: care.frame.union(initialReceipt.frame), padding: 14)
        }

        let update = ratingStar(updatedScore, in: app)
        XCTAssertTrue(update.exists)
        update.tap()
        XCTAssertTrue(currentReceipt.waitForExistence(timeout: 10))

        reopen()
        XCTAssertTrue(answer(containing: followUp, in: app).waitForExistence(timeout: 10))
        XCTAssertTrue(currentReceipt.waitForExistence(timeout: 10))
        XCTAssertTrue(update.exists)
        if recordCapture { capture("ios-automatic-rating-saved", in: app) }
    }

    private func ratingStar(_ score: Int, in app: XCUIApplication) -> XCUIElement {
        let label = score == 1 ? "1 star" : "\(score) stars"
        return app.webViews.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
    }

    private func savedRating(_ score: Int, in app: XCUIApplication) -> XCUIElement {
        answer(containing: "\(score) of 5 stars", in: app)
    }

    private func pickerAsset(_ kind: String, in app: XCUIApplication) -> XCUIElement {
        let prefix = NSPredicate(format: "label BEGINSWITH[c] %@", kind + ",")
        return app.descendants(matching: .any).matching(prefix).firstMatch
    }

    private func launch(_ bundleId: String, configuration: [String: String] = [:]) throws -> XCUIApplication {
        let env = ProcessInfo.processInfo.environment
        let appKey = try XCTUnwrap(env["TOPICS_TEST_APP_KEY"], "Supply the registered sandbox app key.")
        let app = XCUIApplication(bundleIdentifier: bundleId)
        app.launchEnvironment = [
            "TOPICS_DEMO_ORIGIN": env["TOPICS_TEST_ORIGIN"] ?? "http://127.0.0.1:4370",
            "TOPICS_DEMO_APP_KEY": appKey,
            "TOPICS_DEMO_AUTOSTART": "1",
            "TOPICS_DEMO_SHOWCASE": showcase ? "1" : "0",
        ].merging(configuration) { _, override in override }
        app.launch()
        return app
    }

    private func showcaseChat() throws -> XCUIApplication {
        try XCTSkipUnless(showcase, "Set TOPICS_TEST_SHOWCASE=1 for the cropped media capture batch.")
        continueAfterFailure = false
        let app = try launch(swiftId)
        let create = app.buttons["topics.new"]
        expectation(for: NSPredicate(format: "exists == true AND enabled == true"), evaluatedWith: create)
        waitForExpectations(timeout: 25)
        create.tap()
        XCTAssertTrue(app.textViews["topics.message"].waitForExistence(timeout: 12))
        return app
    }

    private func action(_ label: String, in app: XCUIApplication) throws {
        let more = app.buttons["topics.more"]
        XCTAssertTrue(more.waitForExistence(timeout: 8))
        more.tap()
        let option = app.buttons[label]
        XCTAssertTrue(option.waitForExistence(timeout: 8))
        option.tap()
    }

    private func pending(_ label: String, in app: XCUIApplication) -> XCUIElement {
        app.webViews.buttons.containing(NSPredicate(format: "label CONTAINS %@", label)).firstMatch
    }

    private func answer(containing label: String, in app: XCUIApplication) -> XCUIElement {
        app.webViews.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", label)).firstMatch
    }

    private func captureComposer(_ name: String, pending: CGRect, in app: XCUIApplication) {
        let frame = pending.union(app.buttons["topics.more"].frame)
            .union(app.textViews["topics.message"].frame)
            .union(app.buttons["topics.microphone"].frame)
            .union(app.buttons["topics.send"].frame)
        captureBand(name, in: app, around: frame, padding: 8)
    }

    private func captureBand(_ name: String, in app: XCUIApplication, around frame: CGRect, padding: CGFloat) {
        let horizontalInset: CGFloat = 6
        let bounds = app.frame
        let band = CGRect(x: bounds.minX + horizontalInset, y: frame.minY,
                          width: bounds.width - 2 * horizontalInset, height: frame.height)
        captureRegion(name, in: app, around: band, paddingX: 0, paddingY: padding)
    }

    private func captureRegion(_ name: String, in app: XCUIApplication, around frame: CGRect, padding: CGFloat = 10) {
        captureRegion(name, in: app, around: frame, paddingX: padding, paddingY: padding)
    }

    private func captureRegion(_ name: String, in app: XCUIApplication, around frame: CGRect, paddingX: CGFloat, paddingY: CGFloat) {
        let bounds = app.frame
        let clip = frame.insetBy(dx: -paddingX, dy: -paddingY).intersection(bounds)
        XCTAssertGreaterThan(clip.width, 40)
        XCTAssertGreaterThan(clip.height, 25)
        guard clip.height < bounds.height * 0.76,
              let image = XCUIScreen.main.screenshot().image.cgImage else {
            XCTFail("Expected a feature crop, rather than a whole-screen asset.")
            return
        }
        let xScale = CGFloat(image.width) / bounds.width
        let yScale = CGFloat(image.height) / bounds.height
        let pixels = CGRect(x: (clip.minX - bounds.minX) * xScale, y: (clip.minY - bounds.minY) * yScale,
                            width: clip.width * xScale, height: clip.height * yScale).integral
        guard let cropped = image.cropping(to: pixels) else {
            XCTFail("Could not crop the capture to the feature bounds.")
            return
        }
        let screenshot = XCTAttachment(image: UIImage(cgImage: cropped))
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    private func capture(_ name: String, in app: XCUIApplication) {
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }
}
