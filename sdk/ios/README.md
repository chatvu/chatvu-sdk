# ChatVu for iOS

The same UIKit view controller is available from Swift and Objective-C on iOS 16 or newer. Builds made with Xcode 26 or newer use system Liquid Glass controls on iOS 26 or newer. Get your `tp_pk_…` key in **Applications → your app → Quickstart → Copy publishable key**.

## Install

In Xcode, choose **File → Add Package Dependencies**, enter `https://github.com/chatvu/chatvu-sdk.git`, choose **Up to Next Minor Version** from `0.2.0`, and add the `TopicsChat` product to your target. To integrate from a source checkout, use this directory as a local Swift package.

For CocoaPods, set the app's deployment target and Podfile platform to iOS 16.0 or later. Add `ChatVu` to your app target in the Podfile, run `pod install`, and open the generated workspace.

```ruby
pod 'ChatVu', :git => 'https://github.com/chatvu/chatvu-sdk.git', :tag => 'v0.2.0'
```

Both install methods expose the `TopicsChat` module.

## Swift

```swift
import TopicsChat

let serviceURL = URL(string: "https://chatvu.dev")!
let chat = ChatViewController(baseURL: serviceURL, publishableKey: appKey)
chat.showConversations()
present(chat, animated: true)
```

## Objective-C

```objc
@import TopicsChat;

ChatViewController *chat = [[ChatViewController alloc]
    initWithBaseURL:serviceURL
    publishableKey:appKey];
chat.platform = @"objc";
[chat showConversations];
[self presentViewController:chat animated:YES completion:nil];
```

## Open and configure a conversation

Call `startNewConversation()` to create a conversation or `openConversation(id:)` to reopen a saved one. In Objective-C these methods are `startNewConversation` and `openConversationWithID:`. Get the ID through `conversationOpenedHandler`. Use `themeOverride` and `hiddenFeatures` for local presentation preferences.

## Identify the user

After authenticating a user in your app, use your own backend to issue a fresh one-time identity token for that user. Call `setIdentityToken` before presenting the controller. Set `identityRefreshHandler` to fetch another token from your backend and pass it to the same controller when the session expires. When your app switches accounts, discard the controller and create a fresh one. An anonymous sandbox stores a random per-app installation key in Keychain.

The SDK uses HTTPS. Simulator development also accepts HTTP on loopback. The demo targets include simulator-only signing for Keychain access. Keep the server API key on your backend.

## Native tools

The chat exposes a native composer and a plus menu that reflects the server’s current feature settings. When voice messages are enabled, tap the microphone in the composer, speak, then send or discard the recording from the same row. For microphone features, include `NSMicrophoneUsageDescription` in your host app’s Info.plist.

Photo and video pickers use the system selection UI. Screen snapshots default to the chat surface. Swift hosts can supply a still image via `screenSnapshotProvider` when they want to share a different app surface. The SDK asks the user before requesting a snapshot.

## Run the demos

Open [TopicsChatDemos.xcodeproj](../../examples/ios/TopicsChatDemos.xcodeproj) and choose SwiftDemo or ObjCDemo. Enter `https://chatvu.dev` or your self-hosted service URL, then paste the publishable key from the same workspace console. See the [demo instructions](../../examples/ios/README.md) for a grouped simulator test.

## Upgrade

Review the [release notes](https://github.com/chatvu/chatvu-sdk/releases) before updating. For Swift Package Manager, use **File → Packages → Update to Latest Package Versions** in Xcode. For CocoaPods, change the tag in your Podfile and run `pod update ChatVu`. Rebuild the app after the update.

The [SDK Evaluation License](https://chatvu.dev/legal/sdk-license) covers testing the package in your own app.
