package app.ipoflag;

import android.accounts.Account;
import android.app.Activity;
import android.content.Intent;
import android.os.Handler;
import android.os.Looper;
import com.google.android.gms.auth.api.identity.AuthorizationRequest;
import com.google.android.gms.auth.api.identity.AuthorizationResult;
import com.google.android.gms.auth.api.identity.ClearTokenRequest;
import com.google.android.gms.auth.api.identity.Identity;
import com.google.android.gms.common.api.ApiException;
import com.google.android.gms.common.api.CommonStatusCodes;
import com.google.android.gms.common.api.Scope;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

/**
 * Keeps one backup file in the hidden app folder of the person's own Google Drive. The pass for that folder never leaves this
 * class. The owner of the app has a second one, which can only tell the e-mail address, to show our server who is asking.
 */
class Cloud {
    interface Heard { void on(String word, String text); }

    static final int SIGN_IN = 7;
    private static final Scope FOLDER = new Scope("https://www.googleapis.com/auth/drive.appdata"); // only this app's own hidden folder
    private static final Scope EMAIL = new Scope("https://www.googleapis.com/auth/userinfo.email");
    private static final int MOST = 500_000;
    static String host = "https://www.googleapis.com/";

    private final Activity screen;
    private final ExecutorService line = Executors.newSingleThreadExecutor();
    private final Handler main = new Handler(Looper.getMainLooper());
    private Runnable cancelled;
    private Waiting waiting;
    private Account who; // whose Drive it is

    interface Waiting { void go(String pass); }

    Cloud(Activity screen) {
        this.screen = screen;
    }

    /**
     * act is load, save or drop. who answers with the print of the account's address. pass answers with the pass for the address;
     * text can be an earlier one that is no longer good. Only ask = true may show Google's sign-in screen. Answers: ok, empty, login, cancel,
     * setup, offline or fail.
     */
    void run(String act, String text, boolean ask, Heard heard) {
        if (waiting != null) { // an earlier sign-in was never finished
            cancelled.run();
        }
        boolean pass = act.equals("pass");
        AuthorizationRequest.Builder want = AuthorizationRequest.builder().setRequestedScopes(List.of(pass ? EMAIL : FOLDER));
        if (pass && who != null) want.setAccount(who); // the same account as the backup
        Waiting then = pass ? p -> heard.on("ok", p) : p -> line.execute(() -> work(act, text, p, heard));
        if (pass && !text.isEmpty()) {
            Identity.getAuthorizationClient(screen).clearToken(ClearTokenRequest.builder().setToken(text).build()).addOnCompleteListener(done -> enter(want.build(), ask, then, heard));
        } else {
            enter(want.build(), ask, then, heard);
        }
    }

    private void enter(AuthorizationRequest want, boolean ask, Waiting then, Heard heard) {
        Identity.getAuthorizationClient(screen).authorize(want).addOnSuccessListener(r -> {
            if (!r.hasResolution()) {
                then.go(r.getAccessToken());
            } else if (!ask || r.getPendingIntent() == null) {
                heard.on("login", "");
            } else {
                waiting = then;
                cancelled = () -> {
                    waiting = null;
                    heard.on("cancel", "");
                };
                try {
                    screen.startIntentSenderForResult(r.getPendingIntent().getIntentSender(), SIGN_IN, null, 0, 0, 0);
                } catch (Exception e) {
                    waiting = null;
                    heard.on("fail", "");
                }
            }
        }).addOnFailureListener(e -> heard.on(word(e), ""));
    }

    private static String word(Exception e) {
        int code = e instanceof ApiException a ? a.getStatusCode() : 0;
        return switch (code) {
            case CommonStatusCodes.DEVELOPER_ERROR -> "setup"; // the app isn't registered with Google
            case CommonStatusCodes.NETWORK_ERROR -> "offline";
            case CommonStatusCodes.CANCELED -> "cancel";
            default -> "fail";
        };
    }

    /** The answer of Google's sign-in screen. */
    void back(int result, Intent data) {
        if (waiting == null) return;
        Waiting then = waiting;
        if (result != Activity.RESULT_OK) {
            cancelled.run();
            return;
        }
        waiting = null;
        try {
            AuthorizationResult r = Identity.getAuthorizationClient(screen).getAuthorizationResultFromIntent(data);
            then.go(r.getAccessToken());
        } catch (ApiException e) {
            waiting = then;
            cancelled.run();
        }
    }

    private void work(String act, String text, String pass, Heard heard) {
        String word = "ok", answer = "";
        try {
            answer = act.equals("who") ? whose(pass) : drive(act, text, pass);
            if (answer == null) {
                word = "empty";
                answer = "";
            }
        } catch (Refused e) {
            word = e.code == 401 ? "login" : e.code == 403 && e.getMessage().contains("accessNotConfigured") ? "setup" : "fail";
            if (e.code == 401) Identity.getAuthorizationClient(screen).clearToken(ClearTokenRequest.builder().setToken(pass).build()); // so the next try gets a fresh one
        } catch (IOException e) {
            word = "offline";
        } catch (JSONException e) {
            word = "fail";
        }
        String w = word, a = answer;
        main.post(() -> heard.on(w, a));
    }

    /** The address itself stays here. The app only compares its print with the owner's. */
    private String whose(String pass) throws IOException, JSONException {
        String mail = new JSONObject(call("GET", "drive/v3/about?fields=user(emailAddress)", pass, null, null)).getJSONObject("user").getString("emailAddress");
        who = new Account(mail, "com.google");
        return printOf(mail);
    }

    static String printOf(String mail) throws IOException {
        try {
            StringBuilder s = new StringBuilder();
            for (byte b : MessageDigest.getInstance("SHA-256").digest(("ipoflag owner " + mail.trim().toLowerCase(Locale.ROOT)).getBytes(StandardCharsets.UTF_8))) s.append(String.format(Locale.ROOT, "%02x", b));
            return s.toString();
        } catch (NoSuchAlgorithmException e) {
            throw new IOException(e);
        }
    }

    static class Refused extends IOException {
        final int code;

        Refused(int code, String why) {
            super(why);
            this.code = code;
        }
    }

    /** Returns the saved text for load (null when there is none), and "" for the others. */
    static String drive(String act, String text, String pass) throws IOException, JSONException {
        JSONArray files = new JSONObject(call("GET", "drive/v3/files?spaces=appDataFolder&orderBy=modifiedTime%20desc&fields=files(id)&q="
                + URLEncoder.encode("name='ipoflag.json'", "UTF-8"), pass, null, null)).getJSONArray("files");
        String id = files.length() > 0 ? files.getJSONObject(0).getString("id") : null;
        switch (act) {
            case "load":
                return id == null ? null : call("GET", "drive/v3/files/" + id + "?alt=media", pass, null, null);
            case "save":
                if (id != null) {
                    call("PATCH", "upload/drive/v3/files/" + id + "?uploadType=media", pass, "application/json", text);
                } else {
                    String cut = "ipoflag-part-7d1c";
                    call("POST", "upload/drive/v3/files?uploadType=multipart", pass, "multipart/related; boundary=" + cut,
                            "--" + cut + "\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n{\"name\":\"ipoflag.json\",\"parents\":[\"appDataFolder\"]}\r\n--" + cut
                                    + "\r\nContent-Type: application/json\r\n\r\n" + text + "\r\n--" + cut + "--");
                }
                return "";
            case "drop":
                for (int i = 0; i < files.length(); i++) call("DELETE", "drive/v3/files/" + files.getJSONObject(i).getString("id"), pass, null, null);
                return "";
            default:
                throw new JSONException(act);
        }
    }

    private static String call(String how, String path, String pass, String type, String body) throws IOException {
        HttpURLConnection h = (HttpURLConnection) new URL(host + path).openConnection();
        try {
            h.setConnectTimeout(15_000);
            h.setReadTimeout(20_000);
            h.setRequestMethod(how.equals("PATCH") ? "POST" : how);
            if (how.equals("PATCH")) h.setRequestProperty("X-HTTP-Method-Override", "PATCH");
            h.setRequestProperty("Authorization", "Bearer " + pass);
            if (body != null) {
                h.setDoOutput(true);
                h.setRequestProperty("Content-Type", type);
                try (OutputStream o = h.getOutputStream()) {
                    o.write(body.getBytes(StandardCharsets.UTF_8));
                }
            }
            int code = h.getResponseCode();
            String said = read(code < 400 ? h.getInputStream() : h.getErrorStream());
            if (code >= 300) throw new Refused(code, said);
            return said;
        } finally {
            h.disconnect();
        }
    }

    private static String read(InputStream in) throws IOException {
        if (in == null) return "";
        ByteArrayOutputStream all = new ByteArrayOutputStream();
        byte[] b = new byte[8192];
        for (int n; (n = in.read(b)) > 0; ) {
            all.write(b, 0, n);
            if (all.size() > MOST) throw new IOException("too big");
        }
        return all.toString("UTF-8");
    }

    void close() {
        line.shutdown();
    }
}
