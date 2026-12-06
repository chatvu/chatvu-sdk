# ChatVu for React Native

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

## Upgrade

Install the version listed in the [release notes](https://github.com/chatvu/sdk/releases). On iOS, update the native pod. Then rebuild the host app.

```sh
npm install @chatvu/react-native@0.1.0
cd ios && pod update TopicsChatNative --no-repo-update
```

For source checkouts, run `npm pack --pack-destination /tmp` in `sdk/react-native`. Install the resulting `/tmp/chatvu-react-native-0.1.0.tgz` or the tarball from the release using `npm install /path/to/chatvu-react-native-0.1.0.tgz`.

The [SDK Evaluation License](https://chatvu.dev/legal/sdk-license) covers testing the package in your own app.
