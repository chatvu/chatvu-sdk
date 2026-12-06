package ai.topics.chat.react;

import android.Manifest;
import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.widget.FrameLayout;
import ai.topics.chat.ChatOptions;
import ai.topics.chat.ChatView;
import ai.topics.chat.TopicsChatView;
import com.facebook.react.bridge.Arguments;
import com.facebook.react.bridge.BaseActivityEventListener;
import com.facebook.react.bridge.LifecycleEventListener;
import com.facebook.react.bridge.ReadableArray;
import com.facebook.react.bridge.ReadableMap;
import com.facebook.react.bridge.WritableMap;
import com.facebook.react.modules.core.PermissionAwareActivity;
import com.facebook.react.uimanager.SimpleViewManager;
import com.facebook.react.uimanager.ThemedReactContext;
import com.facebook.react.uimanager.UIManagerHelper;
import com.facebook.react.uimanager.annotations.ReactProp;
import com.facebook.react.uimanager.events.Event;
import com.facebook.react.uimanager.events.EventDispatcher;
import java.util.Collections;
import java.util.HashMap;
import java.util.Map;
import java.util.concurrent.atomic.AtomicInteger;

public final class TopicsChatManager extends SimpleViewManager<TopicsChatManager.ChatHost> {
    private static final String NAME = "TopicsChatNative";
    private static final String IDENTITY_EVENT = "topIdentityRequired";
    private static final String CONVERSATION_EVENT = "topConversationOpened";
    private static final AtomicInteger REQUESTS = new AtomicInteger(47300);

    @Override
    public String getName() { return NAME; }

    @Override
    protected ChatHost createViewInstance(ThemedReactContext context) { return new ChatHost(context); }

    @ReactProp(name = "baseURL")
    public void baseURL(ChatHost host, String value) { host.baseURL = value; }

    @ReactProp(name = "publishableKey")
    public void publishableKey(ChatHost host, String value) { host.key = value; }

    @ReactProp(name = "identityToken")
    public void identityToken(ChatHost host, String value) { host.token = value; }

    @ReactProp(name = "initialDestination")
    public void initialDestination(ChatHost host, ReadableMap value) {
        String screen = value == null ? null : value.getString("screen");
        if ("new".equals(screen)) host.destination = ChatOptions.newConversation();
        else if ("conversation".equals(screen)) host.destination = ChatOptions.conversation(value.getString("conversationId"));
        else host.destination = ChatOptions.conversations();
    }

    @ReactProp(name = "theme")
    public void theme(ChatHost host, String value) { host.theme = value; }

    @ReactProp(name = "hiddenFeatures")
    public void hiddenFeatures(ChatHost host, ReadableArray value) {
        host.hidden = new String[value == null ? 0 : value.size()];
        for (int i = 0; i < host.hidden.length; i++) host.hidden[i] = value.getString(i);
    }

    @Override
    protected void onAfterUpdateTransaction(ChatHost host) {
        super.onAfterUpdateTransaction(host);
        if (host.baseURL != null && host.key != null) {
            host.chat.configure(host.baseURL, host.key, "react-native", host.token,
                host.destination.theme(host.theme).hideFeatures(host.hidden));
            host.chat.setPreferences(host.theme, host.hidden);
        }
    }

    @Override
    public Map<String, Object> getExportedCustomDirectEventTypeConstants() {
        Map<String, Object> events = new HashMap<>();
        events.put(IDENTITY_EVENT, Collections.singletonMap("registrationName", "onIdentityRequired"));
        events.put(CONVERSATION_EVENT, Collections.singletonMap("registrationName", "onConversationOpened"));
        return events;
    }

    @Override
    public void onDropViewInstance(ChatHost host) {
        host.destroy();
        super.onDropViewInstance(host);
    }

    static final class ChatHost extends FrameLayout implements TopicsChatView.Host, LifecycleEventListener {
        private final ThemedReactContext context;
        private final ChatView chat;
        private final int requestCode = REQUESTS.getAndUpdate(value -> value == 59000 ? 47300 : value + 1);
        private final BaseActivityEventListener activityListener;
        private TopicsChatView.DocumentResult picker;
        private String baseURL;
        private String key;
        private String token;
        private String theme;
        private ChatOptions destination = ChatOptions.conversations();
        private String[] hidden = new String[0];
        private boolean destroyed;
        private final Runnable remeasure = () -> {
            if (destroyed || !isAttachedToWindow() || getWidth() == 0 || getHeight() == 0) return;
            measure(MeasureSpec.makeMeasureSpec(getWidth(), MeasureSpec.EXACTLY),
                MeasureSpec.makeMeasureSpec(getHeight(), MeasureSpec.EXACTLY));
            layout(getLeft(), getTop(), getRight(), getBottom());
        };

        ChatHost(ThemedReactContext context) {
            super(context);
            this.context = context;
            chat = new ChatView(context);
            chat.setHost(this);
            chat.setIdentityRequiredHandler(() -> dispatch(IDENTITY_EVENT, null));
            chat.setConversationOpenedHandler(id -> dispatch(CONVERSATION_EVENT, id));
            addView(chat, new FrameLayout.LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT));
            activityListener = new BaseActivityEventListener() {
                @Override
                public void onActivityResult(Activity activity, int incoming, int resultCode, Intent data) {
                    if (incoming != requestCode || picker == null) return;
                    TopicsChatView.DocumentResult callback = picker;
                    picker = null;
                    callback.complete(resultCode, data);
                }
            };
            context.addActivityEventListener(activityListener);
            context.addLifecycleEventListener(this);
        }

        @Override
        public void requestLayout() {
            super.requestLayout();
            // The React renderer owns the outer bounds. Measure the internal native controls again when visibility changes.
            if (isAttachedToWindow() && !destroyed) {
                removeCallbacks(remeasure);
                post(remeasure);
            }
        }

        private void dispatch(String name, String id) {
            if (destroyed || getId() == NO_ID) return;
            EventDispatcher dispatcher = UIManagerHelper.getEventDispatcherForReactTag(context, getId());
            if (dispatcher != null) dispatcher.dispatchEvent(new ChatEvent(UIManagerHelper.getSurfaceId(this), getId(), name, id));
        }

        @Override
        public void openDocument(Intent intent, TopicsChatView.DocumentResult result) {
            Activity activity = context.getCurrentActivity();
            if (activity == null || picker != null) {
                result.complete(Activity.RESULT_CANCELED, null);
                return;
            }
            picker = result;
            try {
                activity.startActivityForResult(intent, requestCode);
            } catch (android.content.ActivityNotFoundException ex) {
                picker = null;
                result.complete(Activity.RESULT_CANCELED, null);
            }
        }

        @Override
        public void requestMicrophone(TopicsChatView.MicrophoneResult result) {
            Activity activity = context.getCurrentActivity();
            if (activity == null || destroyed) {
                result.complete(false);
            } else if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
                result.complete(true);
            } else if (activity instanceof PermissionAwareActivity) {
                ((PermissionAwareActivity) activity).requestPermissions(new String[] { Manifest.permission.RECORD_AUDIO },
                    requestCode, (incoming, permissions, grants) -> {
                        if (incoming != requestCode) return false;
                        result.complete(!destroyed && grants.length > 0 && grants[0] == PackageManager.PERMISSION_GRANTED);
                        return true;
                    });
            } else {
                result.complete(false);
            }
        }

        @Override public void onHostResume() { if (!destroyed) chat.refresh(); }
        @Override public void onHostPause() { if (!destroyed) chat.onHostPause(); }
        @Override public void onHostDestroy() { destroy(); }

        void destroy() {
            if (destroyed) return;
            destroyed = true;
            removeCallbacks(remeasure);
            picker = null;
            context.removeActivityEventListener(activityListener);
            context.removeLifecycleEventListener(this);
            chat.destroy();
        }
    }

    private static final class ChatEvent extends Event<ChatEvent> {
        private final String name;
        private final String id;

        ChatEvent(int surface, int target, String name, String id) {
            super(surface, target);
            this.name = name;
            this.id = id;
        }

        @Override public String getEventName() { return name; }
        @Override public boolean canCoalesce() { return false; }
        @Override protected WritableMap getEventData() {
            WritableMap data = Arguments.createMap();
            if (id != null) data.putString("id", id);
            return data;
        }
    }
}
