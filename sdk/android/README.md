# ChatVu for Android

The SDK requires Android 6 or later and an up-to-date Android System WebView. Use a tagged version of the SDK and add it as a local library module in `settings.gradle`.

```sh
git clone --branch v0.2.0 https://github.com/chatvu/chatvu-sdk.git chatvu-sdk
```

```groovy
include ':topics-chat'
project(':topics-chat').projectDir = file('/path/to/chatvu-sdk/sdk/android')
```

In your app module add `implementation project(':topics-chat')` to `dependencies`. Copy the `tp_pk_…` key from **Applications → your app → Quickstart → Copy publishable key**.

```kotlin
import ai.topics.chat.ChatActivity

startActivity(
    ChatActivity.intent(this, chatBaseURL, publishableKey, identityToken)
)
```

This opens the signed-in user's conversation list. Pass `ChatOptions.conversation(id)` to open a saved conversation or `ChatOptions.newConversation()` to start a new one. Use `theme` and `hideFeatures` on `ChatOptions` to set local presentation preferences.

For embedding and automatic renewal, create a `ChatView`, implement its `Host` callbacks for Android's document picker and microphone permission, and use `setIdentityRequiredHandler` to fetch and supply a fresh token. `setConversationOpenedHandler` returns the chat ID. Call `destroy()` when removing the view.

The SDK uses HTTPS. A debuggable app may allow a loopback host in its debug network security config. Use an emulator with `adb reverse tcp:4370 tcp:4370` and `http://127.0.0.1:4370` for the supplied example. The example uses its debug manifest to allow local traffic.

Release builds can produce `topics-chat-release.aar` using Gradle's `:topics-chat:assembleRelease`.

To upgrade, review the [release notes](https://github.com/chatvu/chatvu-sdk/releases), check out the new tag in the SDK directory, sync Gradle, and rebuild the app. The [SDK Evaluation License](https://chatvu.dev/legal/sdk-license) covers testing the package in your own app.
