package app.ipoflag;

import android.Manifest;
import android.content.BroadcastReceiver;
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
import org.json.JSONArray;

/** The Flutter app, and the things only Android itself can do for it. lib/app/phone.dart is the other end. */
public class MainActivity extends FlutterActivity {
    private MethodChannel line;
    private Cloud cloud;
    private final ExecutorService slow = Executors.newSingleThreadExecutor();
    private final Handler main = new Handler(Looper.getMainLooper());
    private String place;
    /** The app is up and has asked for the place. Until then it could not be told, and a tapped reminder would be lost. */
    private boolean asked;
    private static final int ALLOW = 71;
    /** Whoever waits for the switch in the phone's settings, and for the installation. */
    private MethodChannel.Result allowed, installed;
    private BroadcastReceiver news;

    @Override
    protected void onCreate(Bundle state) {
        // Not again when Android only brings the app back
        if (state == null && (getIntent().getFlags() & Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) == 0) place = place(getIntent());
        super.onCreate(state);
        paint(Reminder.store(this).getBoolean("dark", false));
        Reminder.schedule(this);
        News.schedule(this);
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
        if (to == null) return;
        if (asked) line.invokeMethod("go", to);
        else place = to;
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
                asked = true;
            }
            case "old" -> r.success(Reminder.store(this).contains("mine"));
            case "remind" -> {
                String mine = (String) c.arguments, was = Reminder.store(this).getString("mine", "{}");
                Reminder.store(this).edit().putString("mine", mine).apply();
                if (!Reminder.time(mine).equals(Reminder.time(was))) Reminder.schedule(this);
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
            case "announced" -> new Thread(() -> {
                String said = null;
                try {
                    JSONArray ipos = new JSONArray((String) c.arguments);
                    Announced.mark(getApplicationContext(), ipos, true);
                    said = ipos.toString();
                } catch (Exception e) {
                    // The figures say it later
                }
                String all = said;
                main.post(() -> r.success(all));
            }).start();
            case "copy" -> {
                copy((String) c.arguments);
                r.success(null);
            }
            case "cloud" -> cloud.run(c.argument("act"), c.argument("text"), Boolean.TRUE.equals(c.argument("ask")), (word, text) -> r.success(List.of(word, text)));
            case "key" -> work(r, () -> Lock.key(c.argument("word"), c.argument("salt")));
            case "lock" -> work(r, () -> List.of(Lock.close(c.argument("key"), c.argument("text"))));
            case "unlock" -> work(r, () -> Lock.open(c.argument("key"), c.argument("iv"), c.argument("data")));
            case "version" -> r.success(Installer.version(this));
            case "mayInstall" -> r.success(Installer.may(this));
            case "allowInstall" -> {
                answer(false);
                allowed = r;
                if (!Installer.ask(this, ALLOW)) answer(false);
            }
            case "install" -> install(new File((String) c.arguments), r);
            default -> r.notImplemented();
        }
    }

    private void install(File f, MethodChannel.Result r) {
        if (!Installer.newer(this, f)) {
            r.success("notOurs");
            return;
        }
        told("cancelled"); // an earlier question that was never answered
        installed = r;
        news = Installer.listen(this, f, this::told);
        giveUp(r, 180);
        Reminder.store(this).edit().putBoolean("updating", true).apply();
        slow.execute(() -> {
            try {
                Installer.hand(this, f);
            } catch (Exception e) {
                main.post(() -> told(Installer.open(this, f)));
            }
        });
    }

    /** A person can also leave Android's question without an answer. Then the button comes back after a while. */
    private void giveUp(MethodChannel.Result waiting, int seconds) {
        main.postDelayed(() -> {
            if (waiting != null && waiting == installed) told("cancelled");
        }, seconds * 1000L);
    }

    private void told(String word) {
        if (news != null) unregisterReceiver(news);
        news = null;
        if (installed != null) installed.success(word);
        installed = null;
    }

    private void answer(boolean may) {
        if (allowed != null) allowed.success(may);
        allowed = null;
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
        if (request == ALLOW) answer(Installer.may(this));
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (installed != null) giveUp(installed, 25);
    }

    @Override
    protected void onDestroy() {
        slow.shutdown();
        main.removeCallbacksAndMessages(null);
        if (news != null) unregisterReceiver(news);
        news = null;
        installed = null;
        cloud.close();
        line.setMethodCallHandler(null);
        super.onDestroy();
    }
}
