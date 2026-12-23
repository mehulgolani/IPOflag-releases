package app.ipoflag;

import android.Manifest;
import android.content.ClipData;
import android.content.ClipDescription;
import android.content.ClipboardManager;
import android.content.Intent;
import android.graphics.Color;
import android.graphics.drawable.ColorDrawable;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.PersistableBundle;
import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import java.io.File;
import java.util.List;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** The Flutter app, and the things only Android itself can do for it. lib/app/phone.dart is the other end. */
public class MainActivity extends FlutterActivity {
    private MethodChannel line;
    private Cloud cloud;
    private final ExecutorService slow = Executors.newSingleThreadExecutor();
    private final Handler main = new Handler(Looper.getMainLooper());
    private String place;

    @Override
    protected void onCreate(Bundle state) {
        // Not again when Android only brings the app back
        if (state == null && (getIntent().getFlags() & Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) == 0) place = place(getIntent());
        super.onCreate(state);
        paint(Reminder.store(this).getBoolean("dark", false));
        Reminder.schedule(this);
    }

    /** The colour before the first picture is drawn, also the next time the app starts. */
    private void paint(boolean dark) {
        getWindow().setBackgroundDrawable(new ColorDrawable(dark ? Color.rgb(28, 31, 34) : Color.WHITE));
        if (Build.VERSION.SDK_INT >= 31) getSplashScreen().setSplashScreenTheme(dark ? R.style.LaunchDark : R.style.Launch);
    }

    /** What a tapped reminder is about, like #/ipo/2374. */
    private static String place(Intent i) {
        String to = i.getDataString();
        return to != null && to.startsWith(Reminder.SITE) ? to.substring(Reminder.SITE.length()) : null;
    }

    @Override
    protected void onNewIntent(Intent i) {
        super.onNewIntent(i);
        String to = place(i);
        if (to != null && line != null) line.invokeMethod("go", to);
    }

    @Override
    public void configureFlutterEngine(FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        cloud = new Cloud(this);
        line = new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), "app.ipoflag/phone");
        line.setMethodCallHandler(this::on);
    }

    private void on(MethodCall c, MethodChannel.Result r) {
        switch (c.method) {
            case "opened" -> {
                r.success(place);
                place = null;
            }
            case "old" -> r.success(Reminder.store(this).contains("mine"));
            case "remind" -> {
                Reminder.store(this).edit().putString("mine", (String) c.arguments).apply();
                r.success(null);
            }
            case "mayRemind" -> {
                if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != 0) {
                    requestPermissions(new String[] {Manifest.permission.POST_NOTIFICATIONS}, 1);
                }
                r.success(null);
            }
            case "look" -> {
                boolean dark = Boolean.TRUE.equals(c.arguments);
                Reminder.store(this).edit().putBoolean("dark", dark).apply();
                paint(dark);
                r.success(null);
            }
            case "copy" -> {
                copy((String) c.arguments);
                r.success(null);
            }
            case "cloud" -> cloud.run(c.argument("act"), c.argument("text"), Boolean.TRUE.equals(c.argument("ask")), (word, text) -> r.success(List.of(word, text)));
            case "key" -> work(r, () -> Lock.key(c.argument("word"), c.argument("salt")));
            case "lock" -> work(r, () -> List.of(Lock.close(c.argument("key"), c.argument("text"))));
            case "unlock" -> work(r, () -> Lock.open(c.argument("key"), c.argument("iv"), c.argument("data")));
            case "version" -> r.success(Installer.version(this));
            case "install" -> {
                String why = Installer.run(this, new File((String) c.arguments));
                if (why == null) r.success(null);
                else r.error(why, null, null);
            }
            default -> r.notImplemented();
        }
    }

    private interface Work { Object run() throws Exception; }

    /** The password lock is slow on purpose, so it must not hold up the screen. */
    private void work(MethodChannel.Result r, Work w) {
        slow.execute(() -> {
            try {
                Object done = w.run();
                main.post(() -> r.success(done));
            } catch (Exception e) {
                main.post(() -> r.error("wrong", null, null));
            }
        });
    }

    /** Android then neither shows the PAN when it is copied nor lets keyboards keep it. */
    private void copy(String pan) {
        ClipData c = ClipData.newPlainText("PAN", pan);
        PersistableBundle b = new PersistableBundle();
        b.putBoolean(Build.VERSION.SDK_INT >= 33 ? ClipDescription.EXTRA_IS_SENSITIVE : "android.content.extra.IS_SENSITIVE", true);
        c.getDescription().setExtras(b);
        getSystemService(ClipboardManager.class).setPrimaryClip(c);
    }

    @Override
    protected void onActivityResult(int request, int result, Intent data) {
        super.onActivityResult(request, result, data);
        if (request == Cloud.SIGN_IN) cloud.back(result, data);
    }

    @Override
    protected void onDestroy() {
        slow.shutdown();
        cloud.close();
        line.setMethodCallHandler(null);
        super.onDestroy();
    }
}
