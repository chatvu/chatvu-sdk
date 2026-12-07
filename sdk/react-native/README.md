# ChatVu · AI Chat SDK for React Native

Embed a native chat screen in your existing iOS or Android app. ChatVu provides a hosted chat API, streaming replies, Markdown and conversation history for mobile commerce and in-app customer support.

Use React Native 0.76 or later on iOS 16 or later or Android 7 or later. The npm package bundles the Swift and Android sources used by the standalone SDKs.

On iOS, set the app's deployment target to at least 16.0 and set `platform :ios, '16.0'` in the Podfile if the existing target is lower.

```sh
npm install @chatvu/react-native
# iOS
cd ios && pod install
```

Rebuild the host app after installing the dependency. Copy the `tp_pk_…` value from **Applications → your app → Quickstart → Copy publishable key**.

```tsx
import { ChatView } from '@chatvu/react-native';

<ChatView baseURL="https://chatvu.dev" publishableKey={appKey} identityToken={identityToken} />;
```

For authenticated chat, fetch an identity token from your backend before mounting the view. Handle `onIdentityRequired` by fetching a new token and updating `identityToken`. Remount the chat when the host user changes. Keep the ChatVu server key in your backend.

The list opens by default. Pass `initialDestination={{ screen: 'conversation', conversationId }}` to reopen a saved conversation, or `{ screen: 'new' }` to create one. `onConversationOpened` returns the ID to your app. Use `theme` and `hiddenFeatures` to apply local preferences.

Place the chat inside a full-height area that respects your navigation and safe-area layout. Set `NSMicrophoneUsageDescription` in the iOS host app for voice features. Android requests microphone permission when needed.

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

## Upgrade

Install the version listed in the [release notes](https://github.com/chatvu/chatvu-sdk/releases). On iOS, update the native pod. Then rebuild the host app.

```sh
npm install @chatvu/react-native@latest
cd ios && pod update TopicsChatNative --no-repo-update
```

For source checkouts, run `npm pack --pack-destination /tmp` in `sdk/react-native`. You can also download the npm archive from the [matching GitHub release](https://github.com/chatvu/chatvu-sdk/releases) and install it with `npm install /path/to/chatvu-react-native-0.1.1.tgz`.

The [SDK Evaluation License](https://chatvu.dev/legal/sdk-license) covers testing the package in your own app.
