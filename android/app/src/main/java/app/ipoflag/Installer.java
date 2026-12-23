package app.ipoflag;

import android.app.Activity;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.PackageInfo;
import android.content.pm.PackageInstaller;
import android.content.pm.PackageManager;
import android.content.pm.Signature;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;
import androidx.core.content.FileProvider;
import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.util.UUID;
import java.util.HashSet;
import java.util.Set;

/**
 * Installs a downloaded version of the app. Android's own install service does it and says how it went. Where a phone's maker
 * has blocked that, the file goes to the installer that also opens downloads.
 */
final class Installer {
    interface Said { void say(String word); }

    /** What Android's answer is called. No other app can guess it, so none can answer instead. */
    private static final String DONE = "app.ipoflag.INSTALLED." + UUID.randomUUID();

    /** The person has allowed this app to install apps. Android calls that installing unknown apps. */
    static boolean may(Context c) {
        return c.getPackageManager().canRequestPackageInstalls();
    }

    /** Opens the one switch for that, for this app only. */
    static boolean ask(Activity from, int request) {
        Uri me = Uri.parse("package:" + from.getPackageName());
        for (Intent i : new Intent[] {new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, me), new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, me)}) {
            try {
                from.startActivityForResult(i, request);
                return true;
            } catch (RuntimeException e) {
                // Not every phone has this page
            }
        }
        return false;
    }

    /** Copies the file into Android's install service. Slow, so not on the main thread. */
    static void hand(Context c, File f) throws IOException {
        PackageInstaller all = c.getPackageManager().getPackageInstaller();
        for (PackageInstaller.SessionInfo old : all.getMySessions()) {
            try {
                all.abandonSession(old.getSessionId());
            } catch (RuntimeException e) {
                // It was over already
            }
        }
        PackageInstaller.SessionParams p = new PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL);
        p.setAppPackageName(c.getPackageName());
        p.setSize(f.length());
        // An app that updates itself needs no second question, once the person has allowed it to install
        if (Build.VERSION.SDK_INT >= 31) p.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED);
        int id = all.createSession(p);
        try (PackageInstaller.Session s = all.openSession(id)) {
            try (InputStream in = new FileInputStream(f); OutputStream out = s.openWrite("app", 0, f.length())) {
                byte[] part = new byte[1 << 16];
                for (int n; (n = in.read(part)) > 0; ) out.write(part, 0, n);
                s.fsync(out);
            }
            Intent back = new Intent(DONE).setPackage(c.getPackageName());
            int kind = PendingIntent.FLAG_UPDATE_CURRENT | (Build.VERSION.SDK_INT >= 31 ? PendingIntent.FLAG_MUTABLE : 0);
            s.commit(PendingIntent.getBroadcast(c, id, back, kind).getIntentSender());
        }
    }

    /**
     * Listens for how it went, once: cancelled when the person said no, full without enough space, handed when the other
     * installer took over, or refused. After success this app is gone before it could hear of it.
     */
    static BroadcastReceiver listen(Activity a, File f, Said said) {
        BroadcastReceiver r = new BroadcastReceiver() {
            @Override
            public void onReceive(Context c, Intent i) {
                int how = i.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE);
                if (how == PackageInstaller.STATUS_PENDING_USER_ACTION) {
                    Intent question = question(i);
                    try {
                        a.startActivity(question);
                    } catch (RuntimeException e) {
                        said.say(open(a, f));
                    }
                    return;
                }
                said.say(switch (how) {
                    case PackageInstaller.STATUS_SUCCESS -> "handed";
                    case PackageInstaller.STATUS_FAILURE_ABORTED -> "cancelled";
                    case PackageInstaller.STATUS_FAILURE_STORAGE -> "full";
                    default -> open(a, f);
                });
            }
        };
        IntentFilter only = new IntentFilter(DONE);
        if (Build.VERSION.SDK_INT >= 33) a.registerReceiver(r, only, Context.RECEIVER_NOT_EXPORTED);
        else a.registerReceiver(r, only, null, null);
        return r;
    }

    @SuppressWarnings("deprecation")
    private static Intent question(Intent i) {
        return Build.VERSION.SDK_INT >= 33 ? i.getParcelableExtra(Intent.EXTRA_INTENT, Intent.class) : i.getParcelableExtra(Intent.EXTRA_INTENT);
    }

    /** The other way: the installer that opens downloaded files. */
    static String open(Activity from, File f) {
        Intent i = new Intent(Intent.ACTION_VIEW)
                .setDataAndType(FileProvider.getUriForFile(from, from.getPackageName() + ".updates", f), "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        try {
            from.startActivity(i);
            return "handed";
        } catch (RuntimeException e) {
            return "refused";
        }
    }

    static int version(Context c) {
        try {
            return code(c.getPackageManager().getPackageInfo(c.getPackageName(), 0));
        } catch (PackageManager.NameNotFoundException e) {
            return 0;
        }
    }

    /** Android checks this again, but says it less clearly. */
    static boolean newer(Context c, File f) {
        PackageManager all = c.getPackageManager();
        try {
            PackageInfo now = all.getPackageInfo(c.getPackageName(), SIGNERS), next = all.getPackageArchiveInfo(f.getPath(), SIGNERS);
            if (next == null || !next.packageName.equals(now.packageName) || code(next) <= code(now)) return false;
            Set<String> by = signers(next);
            // Some versions of Android can't tell who signed a file. Then its installer still does.
            return by.isEmpty() || by.equals(signers(now));
        } catch (PackageManager.NameNotFoundException e) {
            return false;
        }
    }

    @SuppressWarnings("deprecation")
    private static final int SIGNERS = Build.VERSION.SDK_INT >= 28 ? PackageManager.GET_SIGNING_CERTIFICATES | PackageManager.GET_SIGNATURES : PackageManager.GET_SIGNATURES;

    @SuppressWarnings("deprecation")
    private static int code(PackageInfo p) {
        return Build.VERSION.SDK_INT >= 28 ? (int) p.getLongVersionCode() : p.versionCode;
    }

    @SuppressWarnings("deprecation")
    private static Set<String> signers(PackageInfo p) {
        Signature[] s = Build.VERSION.SDK_INT >= 28 && p.signingInfo != null ? p.signingInfo.getApkContentsSigners() : p.signatures;
        Set<String> all = new HashSet<>();
        if (s != null) for (Signature x : s) all.add(x.toCharsString());
        return all;
    }

    private Installer() {}
}
