package ai.topics.chat;

import android.content.Context;
import android.content.Intent;
import android.content.res.ColorStateList;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.RippleDrawable;
import android.os.Bundle;
import android.os.SystemClock;
import android.text.Editable;
import android.text.InputFilter;
import android.text.TextUtils;
import android.text.TextWatcher;
import android.view.Gravity;
import android.view.View;
import android.view.inputmethod.InputMethodManager;
import android.webkit.PermissionRequest;
import android.widget.Button;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.ImageButton;
import android.widget.LinearLayout;
import android.widget.PopupMenu;
import android.widget.TextView;
import java.util.Arrays;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Objects;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

/**
 * An embeddable Topics Chat screen. Configure and destroy it on the Android main thread.
 */
public class TopicsChatView extends LinearLayout {
    public interface DocumentResult { void complete(int resultCode, Intent data); }
    public interface MicrophoneResult { void complete(boolean granted); }
    public interface ConversationOpened { void onOpened(String conversationId); }
    public interface Host {
        void openDocument(Intent intent, DocumentResult result);
        void requestMicrophone(MicrophoneResult result);
    }

    private static final Map<String, String> ACTIONS = new LinkedHashMap<>();
    static {
        ACTIONS.put("photos", "Photo");
        ACTIONS.put("documents", "Document");
        ACTIONS.put("voice", "Voice note");
        ACTIONS.put("screen", "Screen snapshot");
        ACTIONS.put("video", "Video frames");
        ACTIONS.put("reasoning", "Reasoning");
    }

    private static final int PAPER = 0xfff9fbf7;
    private static final int INK = 0xff14261e;
    private static final int MUTED = 0xff4e6559;
    private static final int LINE = 0xffdce7dc;
    private final FrameLayout transcript;
    private final TextView label;
    private final TextView subtitle;
    private final TextView error;
    private final Button back;
    private final Button close;
    private final Button create;
    private final Button more;
    private final ImageButton realtime;
    private final Button send;
    private final LinearLayout composer;
    private final EditText input;
    private final ChatAssets assets;
    private ChatPage page;
    private Host host;
    private Runnable onClose;
    private Runnable onIdentityRequired;
    private ConversationOpened onConversationOpened;
    private JSONObject features = new JSONObject();
    private PermissionRequest pendingMicrophone;
    private long audioUntil;
    private long pickUntil;
    private String pendingPick;
    private String origin;
    private String key;
    private String platform;
    private String installationKey;
    private String identity;
    private String previousIdentity;
    private boolean requiresIdentity;
    private ChatOptions destination = ChatOptions.conversations();
    private ChatOptions queuedDestination;
    private String currentConversationId;
    private String themeOverride;
    private String[] hiddenFeatures = new String[0];
    private boolean started;
    private boolean ready;
    private boolean inChat;
    private boolean realtimeActive;
    private boolean busy;
    private boolean attached;
    private boolean disposed;
    private String theme = "mint";
    private int accent = 0xff226548;
    private int wash = 0xffeaf3e7;
    private int highlight = 0xffbdff8b;

    public TopicsChatView(Context context) {
        super(context);
        setOrientation(VERTICAL);
        setBackgroundColor(PAPER);
        setFocusableInTouchMode(true);

        LinearLayout header = new LinearLayout(context);
        header.setGravity(Gravity.CENTER_VERTICAL);
        header.setPadding(px(12), px(7), px(10), px(7));
        header.setMinimumHeight(px(64));
        header.setBackgroundColor(PAPER);
        back = icon("‹", "Conversations", R.id.topics_chat_back);
        back.setOnClickListener(v -> goBack());
        header.addView(back, square(46));
        close = icon("×", "Close chat", View.NO_ID);
        close.setOnClickListener(v -> { if (onClose != null) onClose.run(); });
        header.addView(close, square(46));

        LinearLayout titles = new LinearLayout(context);
        titles.setOrientation(VERTICAL);
        titles.setPadding(px(8), 0, px(8), 0);
        label = text("Conversations", 19, INK);
        label.setId(R.id.topics_chat_title);
        label.setTypeface(Typeface.create("sans-serif-medium", Typeface.NORMAL));
        label.setSingleLine(true);
        label.setEllipsize(TextUtils.TruncateAt.END);
        subtitle = text("AI chat", 12, MUTED);
        subtitle.setSingleLine(true);
        subtitle.setEllipsize(TextUtils.TruncateAt.END);
        titles.addView(label);
        titles.addView(subtitle);
        header.addView(titles, new LinearLayout.LayoutParams(0, LayoutParams.WRAP_CONTENT, 1));
        create = icon("+", "New conversation", R.id.topics_chat_new);
        create.setOnClickListener(v -> call("newChat", ""));
        header.addView(create, square(46));
        addView(header, new LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT));
        addDivider();

        transcript = new FrameLayout(context);
        addView(transcript, new LayoutParams(LayoutParams.MATCH_PARENT, 0, 1));
        error = text("", 14, 0xff8e2934);
        error.setPadding(px(15), px(9), px(15), px(9));
        error.setBackgroundColor(0xfffceef0);
        error.setAccessibilityLiveRegion(ACCESSIBILITY_LIVE_REGION_POLITE);
        addView(error, new LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT));
        error.setVisibility(GONE);

        composer = new LinearLayout(context);
        composer.setGravity(Gravity.CENTER_VERTICAL);
        composer.setPadding(px(10), px(8), px(10), px(9));
        more = icon("+", "Chat tools", R.id.topics_chat_more);
        more.setOnClickListener(v -> showTools());
        composer.addView(more, square(46));

        realtime = new ImageButton(context);
        realtime.setPadding(0, 0, 0, 0);
        realtime.setContentDescription("Real-time");
        realtime.setImageResource(R.drawable.topics_chat_realtime);
        realtime.setOnClickListener(v -> startRealtime());
        composer.addView(realtime, square(46));

        input = new EditText(context);
        input.setId(R.id.topics_chat_input);
        input.setTextColor(INK);
        input.setHintTextColor(MUTED);
        input.setHint("Ask a question");
        input.setTextSize(15);
        input.setMinHeight(px(45));
        input.setMaxLines(5);
        input.setPadding(px(13), px(9), px(13), px(9));
        input.setFilters(new InputFilter[] { new InputFilter.LengthFilter(6000) });
        input.setInputType(android.text.InputType.TYPE_CLASS_TEXT | android.text.InputType.TYPE_TEXT_FLAG_MULTI_LINE
            | android.text.InputType.TYPE_TEXT_FLAG_CAP_SENTENCES);
        input.setBackground(rounded(Color.WHITE, 20, LINE));
        input.addTextChangedListener(new TextWatcher() {
            @Override public void beforeTextChanged(CharSequence value, int start, int count, int after) {}
            @Override public void onTextChanged(CharSequence value, int start, int before, int count) { updateControls(); }
            @Override public void afterTextChanged(Editable value) {}
        });
        LinearLayout.LayoutParams inputLayout = new LinearLayout.LayoutParams(0, LayoutParams.WRAP_CONTENT, 1);
        inputLayout.setMarginStart(px(5));
        inputLayout.setMarginEnd(px(7));
        composer.addView(input, inputLayout);

        send = icon("↑", "Send message", R.id.topics_chat_send);
        send.setOnClickListener(v -> sendDraft());
        composer.addView(send, square(46));
        addView(composer, new LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.WRAP_CONTENT));
        assets = new ChatAssets(this);
        applyPalette(theme);
        updateControls();
    }

    public void setHost(Host host) { this.host = host; }

    public void setCloseHandler(Runnable onClose) {
        this.onClose = onClose;
        updateControls();
    }

    public void setIdentityRequiredHandler(Runnable onIdentityRequired) {
        this.onIdentityRequired = onIdentityRequired;
    }

    public void configure(String baseURL, String publishableKey, String analyticsPlatform, String identityToken) {
        configure(baseURL, publishableKey, analyticsPlatform, identityToken, null, identityToken != null);
    }

    public void configure(String baseURL, String publishableKey, String analyticsPlatform, String identityToken, ChatOptions options) {
        configure(baseURL, publishableKey, analyticsPlatform, identityToken, options, identityToken != null);
    }

    void configure(String baseURL, String publishableKey, String analyticsPlatform, String identityToken,
                   ChatOptions options, boolean requiresIdentity) {
        if (disposed) return;
        try {
            String newOrigin = ChatPage.origin(getContext(), baseURL);
            String newKey = publishableKey.trim();
            if (!newKey.matches("tp_pk_[A-Za-z0-9_-]{20,100}")) {
                throw new IllegalArgumentException("Enter the publishable app key from the Topics console.");
            }
            if (page != null && page.view.getParent() != null && newOrigin.equals(origin) && newKey.equals(key)
                && analyticsPlatform.equals(platform)) {
                if (identityToken != null) setIdentityToken(identityToken);
                return;
            }
            if (page != null) destination = ChatOptions.conversations();
            resetPage();
            if (options != null) {
                destination = options;
                setPreferences(options.theme, options.hiddenFeatures);
            }
            origin = newOrigin;
            key = newKey;
            platform = analyticsPlatform;
            identity = identityToken;
            previousIdentity = identityToken;
            this.requiresIdentity = requiresIdentity;
            installationKey = ChatPage.installationKey(getContext(), origin, key);
            error.setVisibility(GONE);
            label.setText("Conversations");
            subtitle.setText("Connecting…");
            page = new ChatPage(getContext(), origin, new ChatPage.Listener() {
                @Override public void message(JSONObject message) { receive(message); }
                @Override public void error(String message) { showError(message); }
                @Override public void microphone(PermissionRequest request) { allowMicrophone(request); }
                @Override public void microphoneCancelled(PermissionRequest request) {
                    if (pendingMicrophone == request) pendingMicrophone = null;
                }
            });
            transcript.addView(page.view, new FrameLayout.LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT));
            page.open();
        } catch (IllegalArgumentException ex) {
            resetPage();
            showError(ex.getMessage());
        } catch (IllegalStateException ex) {
            resetPage();
            showError("Could not start the chat installation.");
        }
    }

    /** Supply a newly issued identity token after the SDK requests one. */
    public void setIdentityToken(String token) {
        if (token == null || token.isEmpty() || token.equals(previousIdentity)) return;
        requiresIdentity = true;
        previousIdentity = token;
        if (started) call("provideIdentity", JSONObject.quote(token));
        else identity = token;
    }

    public void setConversationOpenedHandler(ConversationOpened handler) { onConversationOpened = handler; }
    public void showConversations() { navigate(ChatOptions.conversations()); }
    public void openConversation(String id) { navigate(ChatOptions.conversation(id)); }
    public void startNewConversation() { navigate(ChatOptions.newConversation()); }

    /** Choose local appearance and hide optional tools for this view. */
    public void setPreferences(String theme, String... features) {
        String[] nextFeatures = features == null ? new String[0] : features;
        if (Objects.equals(themeOverride, theme) && Arrays.equals(hiddenFeatures, nextFeatures)) return;
        themeOverride = theme;
        hiddenFeatures = nextFeatures.clone();
        if (started) {
            try { call("setPreferences", preferences().toString()); }
            catch (JSONException ex) { showError("Could not apply chat preferences."); }
        }
    }

    private JSONObject preferences() throws JSONException {
        return new JSONObject().put("theme", themeOverride == null ? JSONObject.NULL : themeOverride)
            .put("hiddenFeatures", new JSONArray(Arrays.asList(hiddenFeatures)));
    }

    private JSONObject route(ChatOptions options) throws JSONException {
        return new JSONObject().put("screen", options.screen).put("conversationId", options.conversationId);
    }

    private void navigate(ChatOptions target) {
        if (ready) {
            try { call("navigate", route(target).toString()); }
            catch (JSONException ex) { showError("Could not open this conversation."); }
        } else if (started) {
            queuedDestination = target;
        } else {
            destination = target;
        }
    }

    Bundle savedOptions() {
        Bundle bundle = destination.toBundle();
        bundle.putString("theme", themeOverride);
        bundle.putStringArray("hiddenFeatures", hiddenFeatures);
        return bundle;
    }

    public void refresh() {
        call("refresh", "");
    }

    /** Returns true when the current conversation was closed and the list is shown. */
    public boolean goBack() {
        if (!inChat) return false;
        if (realtimeActive) {
            call("endRealtime", "");
            return true;
        }
        hideKeyboard();
        input.setText("");
        call("back", "");
        return true;
    }

    private void hideKeyboard() {
        InputMethodManager keyboard = (InputMethodManager) getContext().getSystemService(Context.INPUT_METHOD_SERVICE);
        if (keyboard != null) keyboard.hideSoftInputFromWindow(input.getWindowToken(), 0);
        input.clearFocus();
    }

    private void receive(JSONObject message) {
        switch (message.optString("type")) {
            case "ready":
                if (!started) startSession();
                break;
            case "state":
                render(message);
                break;
            case "conversationOpened":
                String id = message.optString("id");
                if (!id.isEmpty()) {
                    if (currentConversationId != null && !currentConversationId.equals(id)) {
                        assets.reset();
                        input.setText("");
                    }
                    currentConversationId = id;
                    destination = ChatOptions.conversation(id);
                    error.setVisibility(GONE);
                    if (onConversationOpened != null) onConversationOpened.onOpened(id);
                }
                break;
            case "pick":
                String kind = message.optString("kind");
                if (kind.equals(pendingPick) && SystemClock.elapsedRealtime() <= pickUntil && isAvailable(kind)) {
                    pendingPick = null;
                    assets.choose(kind, host);
                }
                break;
            case "identityNeeded":
                if (onIdentityRequired != null) onIdentityRequired.run();
                else showError("Sign in again in the host app to reconnect chat.");
                break;
            case "error":
                String detail = message.optString("message", "The chat could not complete this action.");
                showError(detail.substring(0, Math.min(detail.length(), 300)));
                break;
            default:
                break;
        }
    }

    private void startSession() {
        try {
            JSONObject configuration = preferences();
            configuration.put("appKey", key);
            configuration.put("platform", platform);
            configuration.put("installationKey", installationKey);
            configuration.put("identityToken", identity);
            configuration.put("requiresIdentity", requiresIdentity);
            configuration.put("destination", route(destination));
            configuration.put("native", true);
            started = true;
            identity = null;
            call("start", configuration.toString());
        } catch (JSONException ex) {
            showError("Could not configure this chat.");
        }
    }

    private void render(JSONObject state) {
        boolean nextChat = "chat".equals(state.optString("screen"));
        if (inChat && !nextChat) assets.reset();
        if (!nextChat) {
            destination = ChatOptions.conversations();
            currentConversationId = null;
        }
        inChat = nextChat;
        boolean nextRealtime = inChat && state.optJSONObject("realtime") != null;
        if (nextRealtime && !realtimeActive) hideKeyboard();
        if (realtimeActive && !nextRealtime) cancelMicrophoneRequest();
        realtimeActive = nextRealtime;
        ready = true;
        busy = state.optBoolean("busy");
        attached = state.optBoolean("hasAttachment");
        JSONObject policy = state.optJSONObject("features");
        features = policy == null ? new JSONObject() : policy;
        String name = state.optString("name", "AI chat");
        label.setText(inChat ? state.optString("title", "Chat") : name);
        boolean sandbox = "sandbox".equals(state.optString("mode"));
        subtitle.setText(inChat ? name + (sandbox ? " · Sandbox" : "") : (sandbox ? "Sandbox" : "Chat"));
        String nextTheme = state.optString("theme", "mint");
        if (!nextTheme.equals(theme)) applyPalette(nextTheme);
        more.setContentDescription(state.optBoolean("thinking") ? "Chat tools, reasoning enabled" : "Chat tools");
        updateControls();
        if (queuedDestination != null) {
            ChatOptions target = queuedDestination;
            queuedDestination = null;
            navigate(target);
        }
    }

    private void updateControls() {
        back.setVisibility(inChat ? VISIBLE : GONE);
        close.setVisibility(!inChat && onClose != null ? VISIBLE : GONE);
        create.setVisibility(!inChat && started ? VISIBLE : GONE);
        composer.setVisibility(inChat && !realtimeActive ? VISIBLE : GONE);
        more.setVisibility(hasTools() ? VISIBLE : GONE);
        more.setEnabled(!busy);
        realtime.setVisibility(features.optBoolean("realtime") ? VISIBLE : GONE);
        realtime.setEnabled(!busy);
        realtime.setAlpha(realtime.isEnabled() ? 1f : .45f);
        send.setEnabled(!busy && (attached || !input.getText().toString().trim().isEmpty()));
        send.setAlpha(send.isEnabled() ? 1f : .45f);
    }

    private boolean hasTools() {
        for (String action : ACTIONS.keySet()) if (features.optBoolean(action)) return true;
        return false;
    }

    boolean isAvailable(String action) {
        return !disposed && inChat && !busy && features.optBoolean(action) && page != null && page.started();
    }

    private void showTools() {
        PopupMenu tools = new PopupMenu(getContext(), more);
        for (Map.Entry<String, String> action : ACTIONS.entrySet()) {
            if (!isAvailable(action.getKey())) continue;
            tools.getMenu().add(action.getValue()).setOnMenuItemClickListener(item -> {
                if (!isAvailable(action.getKey())) return true;
                if (!"reasoning".equals(action.getKey())) {
                    pickUntil = SystemClock.elapsedRealtime() + 15_000;
                    pendingPick = action.getKey();
                }
                call("action", JSONObject.quote(action.getKey()));
                return true;
            });
        }
        if (tools.getMenu().size() > 0) tools.show();
    }

    private void startRealtime() {
        if (realtimeActive || !isAvailable("realtime")) return;
        hideKeyboard();
        error.setVisibility(GONE);
        audioUntil = SystemClock.elapsedRealtime() + 30_000;
        call("action", JSONObject.quote("realtime"));
    }

    private void allowMicrophone(PermissionRequest request) {
        if (disposed || host == null || !inChat || !features.optBoolean("realtime")
            || SystemClock.elapsedRealtime() > audioUntil || pendingMicrophone != null) {
            request.deny();
            return;
        }
        audioUntil = 0;
        pendingMicrophone = request;
        host.requestMicrophone(granted -> {
            if (pendingMicrophone != request) return;
            pendingMicrophone = null;
            if (granted && inChat && !disposed && features.optBoolean("realtime")) {
                request.grant(new String[] { PermissionRequest.RESOURCE_AUDIO_CAPTURE });
            } else {
                request.deny();
            }
        });
    }

    private void sendDraft() {
        if (!send.isEnabled()) return;
        String message = input.getText().toString().trim();
        error.setVisibility(GONE);
        input.setText("");
        call("send", JSONObject.quote(message));
    }

    void addAsset(JSONObject value) {
        error.setVisibility(GONE);
        call("addAsset", value.toString());
    }

    void addAssets(JSONArray values) {
        error.setVisibility(GONE);
        call("addAssets", values.toString());
    }

    View transcript() { return page == null ? null : page.view; }

    void showError(String message) {
        if (disposed) return;
        error.setText(message);
        error.setVisibility(VISIBLE);
    }

    private void call(String function, String argument) {
        if (page != null) page.call(function, argument);
    }

    private void cancelMicrophoneRequest() {
        if (pendingMicrophone != null) pendingMicrophone.deny();
        pendingMicrophone = null;
        audioUntil = 0;
    }

    private void resetPage() {
        cancelMicrophoneRequest();
        pendingPick = null;
        pickUntil = 0;
        started = false;
        ready = false;
        queuedDestination = null;
        currentConversationId = null;
        attached = false;
        busy = false;
        inChat = false;
        realtimeActive = false;
        features = new JSONObject();
        assets.reset();
        input.setText("");
        if (page != null) page.close();
        page = null;
        updateControls();
    }

    /** Release the bridge, microphone, and native WebView when the host screen unmounts. */
    public void destroy() {
        if (disposed) return;
        resetPage();
        disposed = true;
        assets.close();
    }

    public void onHostPause() {
        assets.stopRecording();
    }

    private void applyPalette(String nextTheme) {
        theme = nextTheme;
        switch (theme) {
            case "cobalt":
                accent = 0xff304fb5;
                wash = 0xffeaf0fb;
                highlight = 0xffd6e2ff;
                break;
            case "rose":
                accent = 0xffa03157;
                wash = 0xfff9eaf0;
                highlight = 0xffffdbeb;
                break;
            default:
                accent = 0xff226548;
                wash = 0xffeaf3e7;
                highlight = 0xffbdff8b;
                break;
        }
        composer.setBackgroundColor(wash);
        styleIcon(back, wash, accent);
        styleIcon(close, wash, accent);
        styleIcon(more, PAPER, accent);
        realtime.setColorFilter(accent);
        realtime.setBackground(new RippleDrawable(ColorStateList.valueOf(0x22426653), rounded(PAPER, 24, 0), null));
        styleIcon(create, highlight, INK);
        styleIcon(send, accent, Color.WHITE);
    }

    private TextView text(String value, int size, int color) {
        TextView view = new TextView(getContext());
        view.setText(value);
        view.setTextColor(color);
        view.setTextSize(size);
        return view;
    }

    private Button icon(String icon, String name, int id) {
        Button button = new Button(getContext());
        button.setId(id);
        button.setAllCaps(false);
        button.setText(icon);
        button.setContentDescription(name);
        button.setTextSize(23);
        button.setIncludeFontPadding(false);
        button.setPadding(0, 0, 0, 0);
        button.setMinWidth(0);
        button.setMinimumWidth(0);
        button.setMinHeight(0);
        button.setMinimumHeight(0);
        button.setGravity(Gravity.CENTER);
        button.setStateListAnimator(null);
        return button;
    }

    private void styleIcon(Button button, int background, int foreground) {
        button.setTextColor(foreground);
        button.setBackground(new RippleDrawable(ColorStateList.valueOf(0x22426653),
            rounded(background, 24, 0), null));
    }

    private GradientDrawable rounded(int fill, int radius, int stroke) {
        GradientDrawable shape = new GradientDrawable();
        shape.setColor(fill);
        shape.setCornerRadius(px(radius));
        if (stroke != 0) shape.setStroke(px(1), stroke);
        return shape;
    }

    private void addDivider() {
        View divider = new View(getContext());
        divider.setBackgroundColor(LINE);
        addView(divider, new LayoutParams(LayoutParams.MATCH_PARENT, Math.max(px(1), 1)));
    }

    private LinearLayout.LayoutParams square(int size) {
        return new LayoutParams(px(size), px(size));
    }

    private int px(int dp) {
        return Math.round(dp * getResources().getDisplayMetrics().density);
    }
}
