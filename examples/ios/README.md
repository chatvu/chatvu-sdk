# Swift and Objective-C examples

Open `TopicsChatDemos.xcodeproj` in Xcode and run the `SwiftDemo` or `ObjCDemo` scheme on an iOS simulator. The targets use the local Swift package in this checkout.

1. Create a Sandbox application in the [ChatVu console](https://chatvu.dev/console).
2. Enter `https://chatvu.dev` and your `tp_pk_…` key in the demo.
3. Open chat, send a message, then return to history and reopen the conversation.

To set the values in your Xcode scheme, use `TOPICS_DEMO_ORIGIN` and `TOPICS_DEMO_APP_KEY`. To run the grouped simulator test, enable **Reasoning** and **Screen snapshot** for the test application and keep **Live voice** off.

```sh
TOPICS_TEST_ORIGIN=https://chatvu.dev TOPICS_TEST_APP_KEY=tp_pk_example \
  ./test-simulator.sh <simulator-udid>
```

[Swift guide](https://chatvu.dev/docs/sdk/swift) · [Objective-C guide](https://chatvu.dev/docs/sdk/objective-c)
