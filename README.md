<p align="center">
  <a href="https://chatvu.dev"><img src="docs/images/chatvu-mark.png" width="72" height="72" alt="ChatVu logo"></a>
</p>

<h1 align="center">ChatVu · Native AI Chat SDK</h1>

<p align="center">
  Add an AI chat tab to your iOS, Android or React Native app.
</p>

<p align="center">
  <a href="#quickstart">Quickstart</a> ·
  <a href="https://chatvu.dev/docs">Documentation</a> ·
  <a href="docs/screenshots.md">Screenshots</a> ·
  <a href="https://github.com/chatvu/chatvu-sdk/releases">Releases</a>
</p>

<p align="center">
  <a href="docs/screenshots.md"><img src="docs/images/chatvu-showcase.webp" alt="Trail Supply with Chat in its tab bar and a backpack recommendation in the native ChatVu view" width="1200"></a>
</p>

## Quickstart

1. [Create a ChatVu workspace](https://chatvu.dev/register) and add a Sandbox application.
2. Copy the publishable app key (`tp_pk_…`) from **Quickstart**. Sandbox returns sample replies, so you can test the integration before connecting a model.
3. Install the SDK for your app's platform.

| Platform | Install |
| --- | --- |
| iOS 16+ | [Swift Package Manager or CocoaPods](#swift-and-objective-c) |
| Android 6+ (API 23) | [Gradle library module](#android) |
| React Native 0.76+ | [npm or release archive](#react-native) |

### Swift and Objective-C

In Xcode, choose **File → Add Package Dependencies**, enter `https://github.com/chatvu/chatvu-sdk.git`, and add the `TopicsChat` product.

With CocoaPods, add this line to your app target and run `pod install`.

```ruby
pod 'ChatVu', :git => 'https://github.com/chatvu/chatvu-sdk.git', :tag => 'v0.1.0'
```

```swift
import UIKit
import TopicsChat

let chat = ChatViewController(
    baseURL: URL(string: "https://chatvu.dev")!,
    publishableKey: appKey
)
chat.showConversations()
present(chat, animated: true)
```

[Swift guide](https://chatvu.dev/docs/sdk/swift) · [Objective-C guide](https://chatvu.dev/docs/sdk/objective-c) · [Xcode examples](examples/ios/)

### React Native

```sh
npm install @chatvu/react-native@0.1.0
```

Use iOS 16+ or Android 7+. On iOS, set your app and Podfile deployment targets to iOS 16 or later and run `pod install` in the `ios` directory. Rebuild the app to load the native module.

```tsx
import { ChatView } from '@chatvu/react-native';

<ChatView baseURL="https://chatvu.dev" publishableKey={appKey} />;
```

[React Native guide](https://chatvu.dev/docs/sdk/react-native) · [Release archive](https://github.com/chatvu/chatvu-sdk/releases/latest)

### Android

Follow the [Gradle setup](https://chatvu.dev/docs/sdk/android) to add `sdk/android` and open `ChatActivity` from your app. There is also a runnable [Android Studio example](examples/android/).

## Run chat in your app

- Open the conversation list, start a chat, or resume a conversation using its ID. [Conversation navigation](https://chatvu.dev/docs/chat/conversations)
- Configure the tools each app offers, including reasoning, documents and photos. The native composer reflects those settings. [Chat features](https://chatvu.dev/docs/chat/features)
- Connect a model for live replies and issue identity tokens from your backend for signed-in users. [Model setup](https://chatvu.dev/docs/getting-started/model-provider) · [Identity guide](https://chatvu.dev/docs/chat/identity)
- See conversation counts, messages and replies by application. [Usage analytics](https://chatvu.dev/docs/operations/analytics)

Follow SDK releases via **Watch → Custom → Releases** or the [Atom feed](https://github.com/chatvu/chatvu-sdk/releases.atom). Installation and update steps are in the [version guide](https://chatvu.dev/docs/reference/versions).

The [SDK Evaluation License](LICENSE) covers Sandbox testing. Commercial use is governed by a signed agreement.
