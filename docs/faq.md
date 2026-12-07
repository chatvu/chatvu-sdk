# ChatVu FAQ

Explore how to add AI chat to your mobile storefront, help customers make decisions, and measure the results with your existing data.

[Business use cases](#business-use-cases) · [Analytics and data](#analytics-and-data) · [Integration](#integration)

## Business use cases

### Can I add ChatVu to a Shopify mobile app?

Yes. Add the ChatVu SDK to your existing Shopify-powered iOS, Android or React Native storefront. Add catalog details and store policies to the app’s knowledge base. For order questions, your backend can retrieve the signed-in shopper’s order through your Shopify integration and pass the relevant facts to ChatVu.

[Shopify mobile storefronts](https://shopify.dev/docs/storefronts/mobile) · [Pass verified order context](https://chatvu.dev/docs/chat/user-context)

### Can in-app AI chat help increase product sales?

Chat can help shoppers compare products, find compatible accessories and get answers about sizing or returns before checkout. Try it on a product discovery screen and use your own add-to-cart and purchase events to compare conversion between comparable groups with and without chat.

[See ChatVu in a mobile storefront](https://chatvu.dev/screenshots) · [Add product knowledge](https://chatvu.dev/docs/chat/knowledge)

### How can I use AI chat for customer support, bookings or delivery?

Open a chat from the screen where customers already need help. A marketplace can explain a return policy, a booking app can explain change options for an existing reservation, and a delivery app can answer questions about an order’s current status. Your backend supplies the verified details for the signed-in customer.

[Open chat from an app screen](https://chatvu.dev/docs/chat/conversations) · [Use customer and order data](https://chatvu.dev/docs/chat/user-context)

### Can chat answer using my own catalog, policies and help articles?

Yes. Add product information, help articles or policies as text, PDFs or selected Google Drive files. ChatVu retrieves relevant excerpts from that app’s knowledge base for Live replies. Use your authenticated backend to supply private account or order facts for the current customer.

[Set up a knowledge base](https://chatvu.dev/docs/chat/knowledge)

## Analytics and data

### What AI chat analytics can I see for my app?

The ChatVu console reports conversations, messages, completed replies, active users and recent activity by application. Review the last 7 or 30 days and see the average, response count and distribution for submitted purchase ratings. Usage reporting uses event metadata.

[See the analytics dashboard](https://chatvu.dev/analytics) · [Read the analytics guide](https://chatvu.dev/docs/operations/analytics)

### Can I collect product ratings after a purchase?

Yes. After verifying a completed purchase on your backend, request an optional five-star rating in chat for that order item. ChatVu saves the response, shows aggregate ratings in the console and lets your backend retrieve the saved score by purchase-item ID.

[Collect buyer feedback in chat](https://chatvu.dev/docs/chat/product-ratings)

### Can I use ChatVu data in Power BI, Looker or Tableau?

You can bring purchase feedback into your existing BI pipeline. Your backend reads submitted ratings for known purchase-item IDs from the ChatVu API, then joins them with order, product or revenue data in your warehouse. Use the ChatVu console for per-app usage reports.

[Read ratings from your backend](https://chatvu.dev/docs/chat/product-ratings) · [See ratings API fields](https://chatvu.dev/docs/reference/api#product-ratings)

### Can I export conversation or usage data?

The Chat API returns JSON for the current user’s conversation list and recent messages in a conversation, using that user’s SDK session. The server API also returns saved ratings for a known purchase item. App-wide usage is available in the console. For a workspace-wide or scheduled export, share your data requirements with ChatVu for review.

[See conversation and rating endpoints](https://chatvu.dev/docs/reference/api) · [Ask about a workspace export](mailto:info@topicsai.app)

## Integration

### Can I embed AI chat in the mobile app I already have?

Yes. Embed ChatVu in an existing Swift, Objective-C, Kotlin, Java or React Native app. The SDK provides chat screens and conversation history. ChatVu hosts the Chat API, streams replies and supports Markdown for formatted answers. Connect your existing sign-in through short-lived identity tokens.

[Choose your SDK](https://chatvu.dev/docs/getting-started/quickstart) · [Connect your app’s user accounts](https://chatvu.dev/docs/chat/identity)

### Can I try the SDK before connecting an AI model?

Yes. Create a workspace and an app, then use the app’s publishable key to try free Sandbox replies. Sandbox streams sample responses without an AI provider key. For Live replies, connect your provider and issue identity tokens for your app’s signed-in users.

[Start in Sandbox](https://chatvu.dev/register) · [Set up a Live model](https://chatvu.dev/docs/getting-started/model-provider)

[Read the FAQ on chatvu.dev](https://chatvu.dev/faq)
