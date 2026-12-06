package ai.topics.chat.demo;

import ai.topics.chat.TopicsChatActivity;
import android.app.Activity;
import android.graphics.Typeface;
import android.os.Bundle;
import android.text.InputType;
import android.view.Gravity;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

public final class MainActivity extends Activity {
    private static final String LOOPBACK = "http://127.0.0.1:4370";

    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        String base = getIntent().getStringExtra("topics_base_url");
        String appKey = getIntent().getStringExtra("topics_publishable_key");
        String identity = getIntent().getStringExtra("topics_identity_token");
        getIntent().removeExtra("topics_identity_token");

        ScrollView scroll = new ScrollView(this);
        scroll.setFillViewport(true);
        scroll.setBackgroundColor(0xffeef6ea);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(dp(25), dp(28), dp(25), dp(30));
        root.setGravity(Gravity.CENTER_VERTICAL);
        TextView eyebrow = text("TOPICS CHAT SDK", 13, 0xff276348);
        eyebrow.setTypeface(Typeface.DEFAULT_BOLD);
        root.addView(eyebrow);
        TextView heading = text("Ride assistant", 37, 0xff14261e);
        heading.setTypeface(Typeface.create("sans-serif-medium", Typeface.NORMAL));
        root.addView(heading);
        TextView note = text("Use the app key from your Topics workspace to open the support chat.", 16, 0xff4e6559);
        note.setPadding(0, dp(7), 0, dp(21));
        root.addView(note);

        EditText url = field("Chat base URL", base == null ? LOOPBACK : base);
        EditText key = field("Publishable app key", appKey == null ? "" : appKey);
        url.setInputType(InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_URI);
        root.addView(url);
        root.addView(key);
        Button run = new Button(this);
        run.setText("Open chat");
        run.setOnClickListener(view -> startActivity(TopicsChatActivity.intent(this,
            url.getText().toString(), key.getText().toString(), identity)));
        root.addView(run);
        scroll.addView(root);
        setContentView(scroll);

        if (appKey != null && saved == null) run.performClick();
    }

    private EditText field(String hint, String value) {
        EditText field = new EditText(this);
        field.setTextSize(15);
        field.setSingleLine(true);
        field.setHint(hint);
        field.setText(value);
        return field;
    }

    private TextView text(String value, int size, int color) {
        TextView field = new TextView(this);
        field.setText(value);
        field.setTextSize(size);
        field.setTextColor(color);
        return field;
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }
}
