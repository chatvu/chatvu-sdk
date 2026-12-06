package ai.topics.chat;

import android.content.Context;
import android.content.Intent;

/** A full-screen chat activity. Use ChatOptions to choose the first screen. */
public final class ChatActivity extends TopicsChatActivity {
    public static Intent intent(Context context, String baseURL, String publishableKey) {
        return intent(context, baseURL, publishableKey, null);
    }

    public static Intent intent(Context context, String baseURL, String publishableKey, String identityToken) {
        return intent(context, baseURL, publishableKey, identityToken, ChatOptions.conversations());
    }

    public static Intent intent(Context context, String baseURL, String publishableKey, String identityToken, ChatOptions options) {
        return launchIntent(context, ChatActivity.class, baseURL, publishableKey, identityToken, options);
    }
}
