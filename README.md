<p align="center">
  <a href="https://chatvu.dev"><img src="docs/images/chatvu-mark.png" width="72" height="72" alt="ChatVu logo"></a>
</p>

<h1 align="center">ChatVu · Native AI Chat SDK</h1>

<p align="center">
  Embed native AI chat in an existing iOS, Android or React Native app. ChatVu provides the hosted chat API, streaming replies, Markdown and conversation history.
</p>

<p align="center">
  <a href="#quickstart">Quickstart</a> ·
  <a href="#use-cases-for-in-app-ai-chat">Use cases</a> ·
  <a href="docs/faq.md">FAQ</a> ·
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
pod 'ChatVu', :git => 'https://github.com/chatvu/chatvu-sdk.git', :tag => 'v0.1.1'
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
npm install @chatvu/react-native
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

## Use cases for in-app AI chat

Give each application its own knowledge base. For Live chat that uses account data, your backend identifies the signed-in user and supplies the relevant context.

| Your app | What users can do in chat | What you connect |
| --- | --- | --- |
| **Shopify mobile storefront** | Compare products, get AI product recommendations and ask about an order. | Catalog details and store policies from your Shopify storefront. For order support, your backend passes order details for the signed-in shopper. |
| **Ride-hailing or delivery app** | Ask where to meet a driver or check pickup and delivery instructions. | Ride or delivery details from your backend. |
| **Marketplace or booking app** | Ask about an existing booking, cancellation rules or check-in instructions. | Booking details for the signed-in customer and your current policies. |
| **SaaS mobile app** | Get in-app customer support for onboarding, billing and account questions. | Help center articles and the user's verified plan or account status. |
| **Learning or reference app** | Ask questions about your content and read answers with code snippets, lists and tables. | Approved course notes, manuals or FAQs for knowledge-base Q&A. |
| **Retail or service app** | Leave optional product feedback after a purchase. | Verified purchase details from your backend and the app's feedback settings. |

In the Trail Supply demo, a shopper who likes lightweight gear gets recommendations based on that preference. [See the shopping example](https://chatvu.dev/#customer-preferences)

[Add app knowledge](https://chatvu.dev/docs/chat/knowledge) · [Pass signed-in user context](https://chatvu.dev/docs/chat/user-context) · [Collect purchase feedback](https://chatvu.dev/docs/chat/product-ratings)

Follow SDK releases via **Watch → Custom → Releases** or the [Atom feed](https://github.com/chatvu/chatvu-sdk/releases.atom). Installation and update steps are in the [version guide](https://chatvu.dev/docs/reference/versions).

The [SDK Evaluation License](LICENSE) covers Sandbox testing. Commercial use is governed by a signed agreement.
