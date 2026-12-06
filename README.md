# ChatVu SDK

Embed AI chat in your iOS, Android or React Native app. ChatVu provides conversation history, a native composer, and an app-specific set of tools. Use the workspace to configure chat, connect a model and view usage.

[Create a workspace](https://chatvu.dev/register) · [Quickstart](https://chatvu.dev/docs/getting-started/quickstart) · [Screenshots](docs/screenshots.md) · [Release notes](https://github.com/chatvu/sdk/releases)

![ChatVu embedded in a Swift app on iOS](docs/images/integration-chat-full.webp)

## Get your app key

Sign in to [ChatVu](https://chatvu.dev/console), add an app in Sandbox mode, and copy its `tp_pk_…` key from **Quickstart**. The SDK uses `https://chatvu.dev` as the service URL. Sandbox replies let you check the integration before connecting a model.

## Swift and Objective-C

In Xcode, choose **File → Add Package Dependencies**, enter `https://github.com/chatvu/sdk.git`, and add the `TopicsChat` product. Use release `0.1.0` or later. For CocoaPods, add the following line to your Podfile and run `pod install`.

```ruby
pod 'ChatVu', :git => 'https://github.com/chatvu/sdk.git', :tag => 'v0.1.0'
```

```swift
import TopicsChat

let chat = ChatViewController(
    baseURL: URL(string: "https://chatvu.dev")!,
    publishableKey: appKey
)
chat.showConversations()
present(chat, animated: true)
```

Use iOS 16 or newer. Builds made with Xcode 26 or newer use system Liquid Glass controls on iOS 26 or newer. Both installation methods expose `TopicsChat`. [Swift guide](https://chatvu.dev/docs/sdk/swift) · [Objective-C guide](https://chatvu.dev/docs/sdk/objective-c) · [Xcode sample apps](examples/ios/)

## React Native

Install the package from npm or use the versioned npm tarball attached to the GitHub Release.

```sh
npm install @chatvu/react-native
# On iOS, set the deployment target to iOS 16 or newer, then run:
cd ios && pod install
```

```tsx
import { ChatView } from '@chatvu/react-native';

<ChatView baseURL="https://chatvu.dev" publishableKey={appKey} />;
```

The package requires React Native 0.76 or newer and is autolinked on both platforms. Rebuild the app after installing. [React Native integration](https://chatvu.dev/docs/sdk/react-native) · [GitHub download](https://github.com/chatvu/sdk/releases/latest)

## Android

Add the tagged `sdk/android` directory as a Gradle library and open `ChatActivity` or embed `ChatView`. [Android guide](https://chatvu.dev/docs/sdk/android) · [Android Studio example](examples/android/)

## Signed-in users and upgrades

For Live chat, have your backend issue a one-time identity token for the current host-app user. Pass that token and the publishable key to the SDK. Keep the ChatVu server key on your backend. [Identity guide](https://chatvu.dev/docs/chat/identity)

To receive releases, open **Watch → Custom → Releases** in this repository. Read the notes, update with your package manager and rebuild the host app. [Update guide](https://chatvu.dev/docs/reference/versions) · [Release feed](https://github.com/chatvu/sdk/releases.atom)

The [SDK Evaluation License](LICENSE) covers Sandbox testing. Commercial use is governed by a signed agreement.
