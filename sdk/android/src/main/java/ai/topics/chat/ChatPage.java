package ai.topics.chat;

import android.content.Context;
import android.content.pm.ApplicationInfo;
import android.graphics.Color;
import android.net.Uri;
import android.os.Build;
import android.security.NetworkSecurityPolicy;
import android.util.AtomicFile;
import android.util.Base64;
import android.webkit.PermissionRequest;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.WebChromeClient;
import android.webkit.WebMessage;
import android.webkit.WebMessagePort;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import java.io.File;
import java.io.FileNotFoundException;
import java.io.FileOutputStream;
import java.io.IOException;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.util.Locale;
import org.json.JSONException;
import org.json.JSONObject;

final class ChatPage {
    interface Listener {
        void message(JSONObject message);
        void error(String message);
        void microphone(PermissionRequest request);
        void microphoneCancelled(PermissionRequest request);
    }

    private static final String HANDOFF = "topics-native-port-v1";
    private static final String INSTALL_BRIDGE =
        "(() => {"
        + "window.addEventListener('message',function attach(event){"
        + " if (event.data!=='" + HANDOFF + "' || event.ports.length!==1) return;"
        + " window.removeEventListener('message',attach);"
        + " const port=event.ports[0];"
        + " window.TopicsNative=Object.freeze({postMessage(value){port.postMessage(value)}});"
        + " port.postMessage('{\"type\":\"ready\"}');"
        + "});"
        + "return typeof window.TopicsChat==='object';"
        + "})()";

    final WebView view;
    private final String origin;
    private final String embed;
    private final Listener listener;
    private WebMessagePort port;
    private boolean closed;
    private int navigation;

    static String origin(Context context, String input) {
        URI uri;
        try {
            uri = URI.create(input);
        } catch (IllegalArgumentException ex) {
            throw new IllegalArgumentException("Enter a valid chat base URL.");
        }
        String host = uri.getHost();
        String scheme = uri.getScheme() == null ? "" : uri.getScheme().toLowerCase(Locale.ROOT);
        String path = uri.getRawPath();
        int port = uri.getPort();
        if (host == null || uri.getRawUserInfo() != null || uri.getRawQuery() != null
            || uri.getRawFragment() != null || !(path == null || path.isEmpty() || "/".equals(path))
            || port == 0 || port > 65535) {
            throw new IllegalArgumentException("Enter the base URL without a path, query or login.");
        }
        host = host.toLowerCase(Locale.ROOT);
        if (!"https".equals(scheme)) {
            boolean debug = (context.getApplicationInfo().flags & ApplicationInfo.FLAG_DEBUGGABLE) != 0;
            boolean local = "127.0.0.1".equals(host) || "localhost".equals(host)
                || "10.0.2.2".equals(host) || "[::1]".equals(host);
            if (!debug || !local || !"http".equals(scheme)) {
                throw new IllegalArgumentException("Use an HTTPS chat base URL.");
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N
                && !NetworkSecurityPolicy.getInstance().isCleartextTrafficPermitted(host)) {
                throw new IllegalArgumentException("Allow this loopback address in the debug network security config.");
            }
        }
        boolean defaultPort = ("https".equals(scheme) && port == 443) || ("http".equals(scheme) && port == 80);
        return scheme + "://" + host + (port == -1 || defaultPort ? "" : ":" + port);
    }

    static synchronized String installationKey(Context context, String origin, String key) {
        String name;
        try {
            byte[] fingerprint = MessageDigest.getInstance("SHA-256")
                .digest((origin + "\n" + key).getBytes(StandardCharsets.UTF_8));
            name = Base64.encodeToString(fingerprint, Base64.NO_PADDING | Base64.NO_WRAP | Base64.URL_SAFE);
        } catch (NoSuchAlgorithmException ex) {
            throw new IllegalStateException("SHA-256 is required.", ex);
        }
        AtomicFile file = new AtomicFile(new File(context.getNoBackupFilesDir(), "topics-chat-v1-" + name));
        try {
            String saved = new String(file.readFully(), StandardCharsets.US_ASCII);
            if (saved.matches("[A-Za-z0-9_-]{43}")) return saved;
        } catch (FileNotFoundException ignored) {
            // The first chat session creates the installation credential.
        } catch (IOException ex) {
            throw new IllegalStateException("Could not read the chat installation.", ex);
        }
        byte[] bytes = new byte[32];
        new SecureRandom().nextBytes(bytes);
        String value = Base64.encodeToString(bytes, Base64.NO_PADDING | Base64.NO_WRAP | Base64.URL_SAFE);
        FileOutputStream output = null;
        try {
            output = file.startWrite();
            output.write(value.getBytes(StandardCharsets.US_ASCII));
            file.finishWrite(output);
        } catch (IOException ex) {
            if (output != null) file.failWrite(output);
            throw new IllegalStateException("Could not save the chat installation.", ex);
        }
        return value;
    }

    ChatPage(Context context, String origin, Listener listener) {
        this.origin = origin;
        this.listener = listener;
        embed = origin + "/embed/?sdk=1";
        view = new WebView(context);
        view.setBackgroundColor(Color.TRANSPARENT);

        WebSettings settings = view.getSettings();
        settings.setJavaScriptEnabled(true);
        settings.setAllowFileAccess(false);
        settings.setAllowContentAccess(false);
        settings.setAllowFileAccessFromFileURLs(false);
        settings.setAllowUniversalAccessFromFileURLs(false);
        settings.setDomStorageEnabled(false);
        settings.setGeolocationEnabled(false);
        settings.setJavaScriptCanOpenWindowsAutomatically(false);
        settings.setSupportMultipleWindows(true);
        settings.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) settings.setSafeBrowsingEnabled(true);

        view.setWebViewClient(new WebViewClient() {
            @Override
            public boolean shouldOverrideUrlLoading(WebView web, WebResourceRequest request) {
                return !request.isForMainFrame() || !isEmbed(request.getUrl().toString());
            }

            @Override
            public boolean shouldOverrideUrlLoading(WebView web, String url) {
                return !isEmbed(url);
            }

            @Override
            public void onPageStarted(WebView web, String url, android.graphics.Bitmap icon) {
                navigation++;
                closePort();
                if (!isEmbed(url)) {
                    web.stopLoading();
                    listener.error("Chat navigation was blocked.");
                }
            }

            @Override
            public void onPageFinished(WebView web, String url) {
                if (!isEmbed(url) || port != null || closed) return;
                initializeBridge();
            }

            @Override
            public void onReceivedError(WebView web, WebResourceRequest request, WebResourceError error) {
                if (request.isForMainFrame()) listener.error("Could not load chat. Check the service URL and connection.");
            }

            @Override
            public void onReceivedHttpError(WebView web, WebResourceRequest request, WebResourceResponse error) {
                if (request.isForMainFrame()) listener.error("The chat service returned HTTP " + error.getStatusCode() + ".");
            }

            @Override
            public boolean onRenderProcessGone(WebView web, RenderProcessGoneDetail detail) {
                listener.error("The chat engine closed. Reopen chat to reconnect.");
                close();
                return true;
            }
        });
        view.setWebChromeClient(new WebChromeClient() {
            @Override
            public void onPermissionRequest(PermissionRequest request) {
                String[] resources = request.getResources();
                if (closed || !isEmbed(view.getUrl()) || !matchesOrigin(request.getOrigin())
                    || resources.length != 1 || !PermissionRequest.RESOURCE_AUDIO_CAPTURE.equals(resources[0])) {
                    request.deny();
                    return;
                }
                listener.microphone(request);
            }

            @Override
            public void onPermissionRequestCanceled(PermissionRequest request) {
                listener.microphoneCancelled(request);
            }
        });
    }

    void open() {
        view.loadUrl(embed);
    }

    private boolean isEmbed(String value) {
        return embed.equals(value);
    }

    private boolean matchesOrigin(Uri value) {
        return origin.equals(value.getScheme() + "://" + value.getEncodedAuthority());
    }

    private void initializeBridge() {
        final int generation = navigation;
        view.evaluateJavascript(INSTALL_BRIDGE, result -> {
            if (closed || navigation != generation || port != null || !isEmbed(view.getUrl())) return;
            if (!"true".equals(result)) {
                listener.error("This endpoint does not expose a compatible chat SDK.");
                return;
            }
            WebMessagePort[] channels = view.createWebMessageChannel();
            port = channels[0];
            port.setWebMessageCallback(new WebMessagePort.WebMessageCallback() {
                @Override
                public void onMessage(WebMessagePort sender, WebMessage message) {
                    if (closed || sender != port || navigation != generation || !isEmbed(view.getUrl())) return;
                    String raw = message.getData();
                    if (raw == null || raw.length() > 8192) return;
                    try {
                        listener.message(new JSONObject(raw));
                    } catch (JSONException ignored) {
                        // Ignore messages outside the native embed protocol.
                    }
                }
            });
            view.postWebMessage(new WebMessage(HANDOFF, new WebMessagePort[] { channels[1] }), Uri.parse(origin));
        });
    }

    boolean started() {
        return port != null && !closed && isEmbed(view.getUrl());
    }

    void call(String function, String jsonArguments) {
        if (!started()) return;
        String arguments = jsonArguments.replace("\u2028", "\\u2028").replace("\u2029", "\\u2029");
        view.evaluateJavascript("window.TopicsChat?." + function + "(" + arguments + ")", null);
    }

    private void closePort() {
        if (port != null) {
            port.close();
            port = null;
        }
    }

    void close() {
        if (closed) return;
        closed = true;
        closePort();
        if (view.getParent() instanceof android.view.ViewGroup) {
            ((android.view.ViewGroup) view.getParent()).removeView(view);
        }
        view.stopLoading();
        view.destroy();
    }
}
