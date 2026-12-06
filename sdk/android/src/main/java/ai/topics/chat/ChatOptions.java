package ai.topics.chat;

import android.os.Bundle;

/** Initial destination and local preferences for a chat activity. */
public final class ChatOptions {
    final String screen;
    final String conversationId;
    String theme;
    String[] hiddenFeatures = new String[0];

    private ChatOptions(String screen, String conversationId) {
        this.screen = screen;
        this.conversationId = conversationId;
    }

    public static ChatOptions conversations() { return new ChatOptions("conversations", null); }
    public static ChatOptions conversation(String id) { return new ChatOptions("conversation", id); }
    public static ChatOptions newConversation() { return new ChatOptions("new", null); }

    /** Choose mint, cobalt or rose. With null, the view uses the console theme. */
    public ChatOptions theme(String theme) {
        this.theme = theme;
        return this;
    }

    public ChatOptions hideFeatures(String... features) {
        hiddenFeatures = features == null ? new String[0] : features.clone();
        return this;
    }

    Bundle toBundle() {
        Bundle bundle = new Bundle();
        bundle.putString("screen", screen);
        bundle.putString("conversationId", conversationId);
        bundle.putString("theme", theme);
        bundle.putStringArray("hiddenFeatures", hiddenFeatures);
        return bundle;
    }

    static ChatOptions fromBundle(Bundle bundle) {
        if (bundle == null) return conversations();
        return new ChatOptions(bundle.getString("screen", "conversations"), bundle.getString("conversationId"))
            .theme(bundle.getString("theme")).hideFeatures(bundle.getStringArray("hiddenFeatures"));
    }
}
