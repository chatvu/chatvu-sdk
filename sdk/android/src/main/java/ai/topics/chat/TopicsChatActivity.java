package ai.topics.chat;

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.graphics.Insets;
import android.os.Build;
import android.os.Bundle;
import android.view.View;
import android.view.WindowInsets;

public class TopicsChatActivity extends Activity implements TopicsChatView.Host {
    private static final String BASE_URL = "ai.topics.chat.BASE_URL";
    private static final String APP_KEY = "ai.topics.chat.APP_KEY";
    private static final String IDENTITY = "ai.topics.chat.IDENTITY";
    private static final String SIGNED_IN = "ai.topics.chat.SIGNED_IN";
    private static final String OPTIONS = "ai.topics.chat.OPTIONS";
    private static final String RESTORE = "ai.topics.chat.DESTINATION";
    private static final int PICK_DOCUMENT = 54109;
    private static final int RECORD_AUDIO = 54110;
    private TopicsChatView chat;
    private TopicsChatView.DocumentResult picker;
    private TopicsChatView.MicrophoneResult microphone;

    public static Intent intent(Context context, String baseURL, String publishableKey) {
        return intent(context, baseURL, publishableKey, null);
    }

    public static Intent intent(Context context, String baseURL, String publishableKey, String identityToken) {
        return launchIntent(context, TopicsChatActivity.class, baseURL, publishableKey, identityToken, null);
    }

    static Intent launchIntent(Context context, Class<? extends TopicsChatActivity> screen, String baseURL,
                               String publishableKey, String identityToken, ChatOptions options) {
        Intent intent = new Intent(context, screen)
            .putExtra(BASE_URL, baseURL).putExtra(APP_KEY, publishableKey);
        if (identityToken != null) intent.putExtra(IDENTITY, identityToken).putExtra(SIGNED_IN, true);
        if (options != null) intent.putExtra(OPTIONS, options.toBundle());
        return intent;
    }

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        String baseURL = getIntent().getStringExtra(BASE_URL);
        String key = getIntent().getStringExtra(APP_KEY);
        String token = getIntent().getStringExtra(IDENTITY);
        chat = new ChatView(this);
        chat.setHost(this);
        chat.setCloseHandler(this::finish);
        setContentView(chat);
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && getApplicationInfo().targetSdkVersion >= 35) {
            getWindow().setDecorFitsSystemWindows(false);
            chat.setOnApplyWindowInsetsListener((view, insets) -> {
                Insets safe = insets.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout() | WindowInsets.Type.ime());
                view.setPadding(safe.left, safe.top, safe.right, safe.bottom);
                return WindowInsets.CONSUMED;
            });
            chat.requestApplyInsets();
        }
        Bundle options = state == null ? getIntent().getBundleExtra(OPTIONS) : state.getBundle(RESTORE);
        chat.configure(baseURL == null ? "" : baseURL, key == null ? "" : key, "android", token,
            ChatOptions.fromBundle(options), getIntent().getBooleanExtra(SIGNED_IN, false));
        getIntent().removeExtra(IDENTITY);
    }

    @Override
    protected void onSaveInstanceState(Bundle state) {
        super.onSaveInstanceState(state);
        state.putBundle(RESTORE, chat.savedOptions());
    }

    @Override
    public void onBackPressed() {
        if (!chat.goBack()) super.onBackPressed();
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (chat != null) chat.refresh();
    }

    @Override
    protected void onPause() {
        if (chat != null) chat.onHostPause();
        super.onPause();
    }

    @Override
    public void openDocument(Intent intent, TopicsChatView.DocumentResult result) {
        if (picker != null) {
            result.complete(RESULT_CANCELED, null);
            return;
        }
        picker = result;
        try {
            startActivityForResult(intent, PICK_DOCUMENT);
        } catch (android.content.ActivityNotFoundException ex) {
            picker = null;
            result.complete(RESULT_CANCELED, null);
            chat.showError("There is no document picker installed.");
        }
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode == PICK_DOCUMENT && picker != null) {
            TopicsChatView.DocumentResult result = picker;
            picker = null;
            result.complete(resultCode, data);
        }
    }

    @Override
    public void requestMicrophone(TopicsChatView.MicrophoneResult result) {
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
            result.complete(true);
        } else if (microphone != null) {
            result.complete(false);
        } else {
            microphone = result;
            requestPermissions(new String[] { Manifest.permission.RECORD_AUDIO }, RECORD_AUDIO);
        }
    }

    @Override
    public void onRequestPermissionsResult(int requestCode, String[] permissions, int[] results) {
        super.onRequestPermissionsResult(requestCode, permissions, results);
        if (requestCode == RECORD_AUDIO && microphone != null) {
            TopicsChatView.MicrophoneResult result = microphone;
            microphone = null;
            result.complete(results.length > 0 && results[0] == PackageManager.PERMISSION_GRANTED);
        }
    }

    @Override
    protected void onDestroy() {
        if (chat != null) chat.destroy();
        picker = null;
        microphone = null;
        super.onDestroy();
    }
}
