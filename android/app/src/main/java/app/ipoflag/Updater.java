package app.ipoflag;

import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageInstaller;
import android.content.pm.PackageManager;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.widget.Toast;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.concurrent.atomic.AtomicBoolean;

/** Downloads the newest app from our own site and hands it to Android, which asks the person before installing. */
public class Updater extends BroadcastReceiver {
    private static final AtomicBoolean BUSY = new AtomicBoolean();

    static int version(Context c) {
        try {
            return (int) c.getPackageManager().getPackageInfo(c.getPackageName(), 0).getLongVersionCode();
        } catch (PackageManager.NameNotFoundException | NoSuchMethodError e) {
            return BUILT;
        }
    }

    /** Same as versionCode in build.gradle, for Android 8.1, which cannot be asked the way above. */
    static final int BUILT = 4;

    static void start(Context context) {
        Context c = context.getApplicationContext();
        if (!BUSY.compareAndSet(false, true)) return;
        say(c, "Downloading the update…");
        new Thread(() -> {
            try {
                download(c, Reminder.SITE + "IPO-Flag.apk?t=" + System.currentTimeMillis());
            } catch (Exception e) {
                say(c, "Couldn’t download the update. Check your internet and try again.");
            } finally {
                BUSY.set(false);
            }
        }).start();
    }

    static void download(Context c, String from) throws IOException {
        HttpURLConnection h = (HttpURLConnection) new URL(from).openConnection();
        h.setConnectTimeout(10_000);
        h.setReadTimeout(20_000);
        PackageInstaller installer = c.getPackageManager().getPackageInstaller();
        PackageInstaller.SessionParams p = new PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL);
        p.setAppPackageName(c.getPackageName()); // Android refuses anything that is not this app, signed with the same key
        int id = -1;
        try (InputStream in = h.getInputStream()) {
            id = installer.createSession(p);
            try (PackageInstaller.Session s = installer.openSession(id)) {
                try (OutputStream out = s.openWrite("app", 0, -1)) {
                    byte[] part = new byte[16384];
                    for (int n; (n = in.read(part)) > 0; ) out.write(part, 0, n);
                    s.fsync(out);
                }
                int flags = PendingIntent.FLAG_UPDATE_CURRENT | (Build.VERSION.SDK_INT >= 31 ? PendingIntent.FLAG_MUTABLE : 0);
                s.commit(PendingIntent.getBroadcast(c, id, new Intent(c, Updater.class), flags).getIntentSender());
            }
        } catch (IOException | RuntimeException e) {
            if (id != -1) installer.abandonSession(id);
            throw e;
        } finally {
            h.disconnect();
        }
    }

    @SuppressWarnings("deprecation")
    @Override
    public void onReceive(Context c, Intent i) {
        int status = i.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE);
        if (status == PackageInstaller.STATUS_PENDING_USER_ACTION) {
            Intent ask = i.getParcelableExtra(Intent.EXTRA_INTENT);
            if (ask != null) c.startActivity(ask.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
        } else if (status != PackageInstaller.STATUS_SUCCESS && status != PackageInstaller.STATUS_FAILURE_ABORTED) {
            say(c, "The update couldn’t be installed.");
        }
    }

    private static void say(Context c, String text) {
        new Handler(Looper.getMainLooper()).post(() -> Toast.makeText(c, text, Toast.LENGTH_LONG).show());
    }
}
