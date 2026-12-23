package app.ipoflag;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.content.pm.Signature;
import android.os.Build;
import androidx.core.content.FileProvider;
import java.io.File;
import java.util.HashSet;
import java.util.Set;

/** Hands a downloaded version of the app to Android's installer, which always asks the person first. */
final class Installer {
    /** Null when Android took it over, notOurs when the file is not a newer IPO Flag from the same maker, or refused. */
    static String run(Activity from, File f) {
        if (!newer(from, f)) return "notOurs";
        Intent i = new Intent(Intent.ACTION_VIEW)
                .setDataAndType(FileProvider.getUriForFile(from, from.getPackageName() + ".updates", f), "application/vnd.android.package-archive")
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        try {
            from.startActivity(i);
            return null;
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
    private static boolean newer(Context c, File f) {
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
