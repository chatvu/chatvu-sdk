package ai.topics.chat;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.ContentResolver;
import android.content.Context;
import android.content.Intent;
import android.database.Cursor;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.media.MediaMetadataRetriever;
import android.media.MediaRecorder;
import android.net.Uri;
import android.os.Build;
import android.provider.OpenableColumns;
import android.util.Base64;
import android.view.View;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

final class ChatAssets {
    private static final int ATTACHMENT_LIMIT = 4 * 1024 * 1024;
    private static final int CLIP_LIMIT = 12 * 1024 * 1024;
    private final TopicsChatView view;
    private final ExecutorService worker = Executors.newSingleThreadExecutor();
    private MediaRecorder recorder;
    private AlertDialog recordingDialog;
    private File recording;
    private int generation;

    ChatAssets(TopicsChatView view) {
        this.view = view;
    }

    void choose(String kind, TopicsChatView.Host host) {
        if (host == null) {
            view.showError("The host application could not open this attachment.");
            return;
        }
        switch (kind) {
            case "voice":
                host.requestMicrophone(granted -> {
                    if (granted && view.isAvailable(kind)) beginRecording();
                    else if (!granted) view.showError("Allow microphone access to record a voice note.");
                });
                break;
            case "screen":
                new AlertDialog.Builder(view.getContext())
                    .setTitle("Attach a chat screenshot?")
                    .setMessage("A snapshot of the visible chat will be added to your next message.")
                    .setNegativeButton("Cancel", null)
                    .setPositiveButton("Attach", (dialog, selection) -> view.post(this::snapshot))
                    .show();
                break;
            case "documents":
                openDocument(kind, host, "*/*", new String[] { "application/pdf", "text/plain" });
                break;
            case "photos":
                openDocument(kind, host, "image/*", new String[] { "image/jpeg", "image/png", "image/webp" });
                break;
            case "video":
                openDocument(kind, host, "video/*", null);
                break;
            default:
                break;
        }
    }

    private void openDocument(String kind, TopicsChatView.Host host, String type, String[] types) {
        Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        intent.setType(type);
        if (types != null) intent.putExtra(Intent.EXTRA_MIME_TYPES, types);
        final int pickedGeneration = generation;
        host.openDocument(intent, (result, data) -> {
            if (result != Activity.RESULT_OK || data == null || data.getData() == null
                || pickedGeneration != generation || !view.isAvailable(kind)) return;
            Uri uri = data.getData();
            if (!"content".equals(uri.getScheme())) return;
            worker.execute(() -> importAsset(kind, uri, pickedGeneration));
        });
    }

    private void importAsset(String kind, Uri uri, int pickedGeneration) {
        try {
            ContentResolver resolver = view.getContext().getContentResolver();
            String mime = resolver.getType(uri);
            if (mime == null || !allowed(kind, mime)) throw new IOException("This file type is unavailable.");
            String name = kind.equals("video") ? "Clip" : "Attachment";
            try (Cursor metadata = resolver.query(uri, new String[] { OpenableColumns.DISPLAY_NAME }, null, null, null)) {
                if (metadata != null && metadata.moveToFirst() && !metadata.isNull(0)) name = metadata.getString(0);
            }
            try (InputStream input = resolver.openInputStream(uri)) {
                if (input == null) throw new IOException("Could not open this attachment.");
                if ("video".equals(kind)) videoFrames(name, read(input, CLIP_LIMIT), pickedGeneration);
                else deliver(kind, mime, name, read(input, ATTACHMENT_LIMIT), pickedGeneration);
            }
        } catch (IOException | JSONException | RuntimeException error) {
            notifyError("The attachment could not be opened or exceeded its size limit.", pickedGeneration);
        }
    }

    private void videoFrames(String name, byte[] bytes, int pickedGeneration) throws IOException, JSONException {
        File clip = File.createTempFile("topics-video-", ".clip", view.getContext().getCacheDir());
        MediaMetadataRetriever video = new MediaMetadataRetriever();
        try {
            try (FileOutputStream stream = new FileOutputStream(clip)) { stream.write(bytes); }
            video.setDataSource(clip.getAbsolutePath());
            String runtime = video.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION);
            long duration = runtime == null ? 0 : Long.parseLong(runtime);
            if (duration <= 0 || duration > 45_000) {
                notifyError("Select a clip that is 45 seconds or shorter.", pickedGeneration);
                return;
            }
            JSONArray frames = new JSONArray();
            for (int index = 0; index < 3; index++) {
                long time = duration * (1 + index * 4) * 100;
                Bitmap original;
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                    original = video.getScaledFrameAtTime(time, MediaMetadataRetriever.OPTION_CLOSEST, 768, 768);
                } else {
                    original = video.getFrameAtTime(time, MediaMetadataRetriever.OPTION_CLOSEST_SYNC);
                }
                if (original == null) continue;
                try {
                    float scale = Math.min(1f, 768f / Math.max(original.getWidth(), original.getHeight()));
                    Bitmap frame = scale < 1f
                        ? Bitmap.createScaledBitmap(original, Math.max(1, (int) (original.getWidth() * scale)),
                            Math.max(1, (int) (original.getHeight() * scale)), true)
                        : original;
                    try {
                        ByteArrayOutputStream jpeg = new ByteArrayOutputStream();
                        if (frame.compress(Bitmap.CompressFormat.JPEG, 82, jpeg)) {
                            String filename = name.substring(0, Math.min(100, name.length())) + " frame " + (index + 1) + ".jpg";
                            frames.put(payload("video", "image/jpeg", filename, jpeg.toByteArray()));
                        }
                    } finally {
                        if (frame != original) frame.recycle();
                    }
                } finally {
                    original.recycle();
                }
            }
            if (frames.length() == 0) {
                notifyError("This device could not read frames from the clip.", pickedGeneration);
                return;
            }
            view.post(() -> {
                if (generation == pickedGeneration && view.isAvailable("video")) view.addAssets(frames);
            });
        } finally {
            try { video.release(); }
            finally { clip.delete(); }
        }
    }

    private static boolean allowed(String kind, String mime) {
        switch (kind) {
            case "documents": return "application/pdf".equals(mime) || "text/plain".equals(mime);
            case "photos": return "image/jpeg".equals(mime) || "image/png".equals(mime) || "image/webp".equals(mime);
            case "video": return mime.startsWith("video/");
            default: return false;
        }
    }

    private static byte[] read(InputStream input, int limit) throws IOException {
        ByteArrayOutputStream output = new ByteArrayOutputStream();
        byte[] buffer = new byte[8192];
        int received;
        while ((received = input.read(buffer)) != -1) {
            if (output.size() + received > limit) throw new IOException("Attachment too large.");
            output.write(buffer, 0, received);
        }
        return output.toByteArray();
    }

    private void snapshot() {
        if (!view.isAvailable("screen")) return;
        View chat = view.transcript();
        if (chat == null || chat.getWidth() == 0 || chat.getHeight() == 0) return;
        final int pickedGeneration = generation;
        float scale = Math.min(1f, 1152f / Math.max(chat.getWidth(), chat.getHeight()));
        Bitmap image = Bitmap.createBitmap(Math.max(1, (int) (chat.getWidth() * scale)),
            Math.max(1, (int) (chat.getHeight() * scale)), Bitmap.Config.ARGB_8888);
        Canvas canvas = new Canvas(image);
        canvas.drawColor(0xfff4f7ef);
        canvas.scale(scale, scale);
        chat.draw(canvas);
        worker.execute(() -> {
            ByteArrayOutputStream encoded = new ByteArrayOutputStream();
            try {
                if (!image.compress(Bitmap.CompressFormat.JPEG, 85, encoded)) throw new IllegalStateException();
                deliver("screen", "image/jpeg", "Chat screenshot.jpg", encoded.toByteArray(), pickedGeneration);
            } catch (RuntimeException error) {
                notifyError("Could not capture this chat.", pickedGeneration);
            } finally {
                image.recycle();
            }
        });
    }

    private void beginRecording() {
        if (recorder != null) return;
        Context context = view.getContext();
        try {
            recording = File.createTempFile("topics-voice-", ".m4a", context.getCacheDir());
            recorder = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S ? new MediaRecorder(context) : new MediaRecorder();
            recorder.setAudioSource(MediaRecorder.AudioSource.MIC);
            recorder.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4);
            recorder.setAudioEncoder(MediaRecorder.AudioEncoder.AAC);
            recorder.setAudioEncodingBitRate(96000);
            recorder.setMaxDuration(60_000);
            recorder.setOutputFile(recording.getAbsolutePath());
            recorder.setOnInfoListener((active, what, extra) -> {
                if (what == MediaRecorder.MEDIA_RECORDER_INFO_MAX_DURATION_REACHED && recorder == active) {
                    finishRecording(true);
                }
            });
            recorder.prepare();
            recorder.start();
            recordingDialog = new AlertDialog.Builder(context)
                .setTitle("Recording voice note")
                .setMessage("Record up to one minute of audio.")
                .setNegativeButton("Discard", (dialog, choice) -> finishRecording(false))
                .setPositiveButton("Use recording", (dialog, choice) -> finishRecording(true))
                .setOnCancelListener(dialog -> finishRecording(false))
                .show();
        } catch (IOException | RuntimeException error) {
            finishRecording(false);
            view.showError("Could not start recording.");
        }
    }

    private void finishRecording(boolean keep) {
        if (recordingDialog != null) recordingDialog.dismiss();
        recordingDialog = null;
        boolean stopped = false;
        if (recorder != null) {
            try {
                recorder.stop();
                stopped = true;
            } catch (RuntimeException ignored) {
                // Very short or interrupted recordings may not contain any frames.
            } finally {
                recorder.release();
                recorder = null;
            }
        }
        File file = recording;
        recording = null;
        if (keep && stopped && file != null) {
            final int pickedGeneration = generation;
            worker.execute(() -> {
                try (InputStream input = new java.io.FileInputStream(file)) {
                    deliver("voice", "audio/mp4", "Voice note.m4a", read(input, ATTACHMENT_LIMIT), pickedGeneration);
                } catch (IOException error) {
                    notifyError("Could not read the voice note.", pickedGeneration);
                } finally {
                    file.delete();
                }
            });
        } else {
            if (file != null) file.delete();
            if (keep) view.showError("The recording was too short. Try again.");
        }
    }

    private void deliver(String kind, String mime, String name, byte[] bytes, int pickedGeneration) {
        if (bytes.length == 0) {
            notifyError("The selected file is empty.", pickedGeneration);
            return;
        }
        try {
            JSONObject asset = payload(kind, mime, name, bytes);
            view.post(() -> {
                if (generation == pickedGeneration && view.isAvailable(kind)) view.addAsset(asset);
            });
        } catch (JSONException error) {
            notifyError("Could not prepare the attachment.", pickedGeneration);
        }
    }

    private static JSONObject payload(String kind, String mime, String name, byte[] bytes) throws JSONException {
        String cleanName = name.trim();
        if (cleanName.isEmpty()) cleanName = "Attachment";
        cleanName = cleanName.substring(0, Math.min(cleanName.length(), 126));
        return new JSONObject().put("kind", kind).put("mime", mime)
            .put("name", cleanName).put("data", Base64.encodeToString(bytes, Base64.NO_WRAP));
    }

    private void notifyError(String message, int pickedGeneration) {
        view.post(() -> {
            if (generation == pickedGeneration) view.showError(message);
        });
    }

    void stopRecording() {
        finishRecording(false);
    }

    void reset() {
        generation++;
        stopRecording();
    }

    void close() {
        reset();
        worker.shutdownNow();
    }
}
