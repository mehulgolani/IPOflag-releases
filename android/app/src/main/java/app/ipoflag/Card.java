package app.ipoflag;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Rect;
import android.graphics.RectF;
import android.net.Uri;
import android.os.Build;
import android.view.View;
import android.widget.RemoteViews;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;

/** A notification that looks like a card of the app: the logo of the company, what happens, and the three numbers that matter. */
final class Card {
    /** The kinds of notification, which can be switched one by one in the phone's settings. */
    static final String DAYS = "days", NEWS = "news";
    private static final int[] NAMES = {R.id.name1, R.id.name2, R.id.name3}, VALUES = {R.id.value1, R.id.value2, R.id.value3};
    private static final int[] TONES = {R.color.ignore, R.color.risky, R.color.can, R.color.must};

    static void show(Context c, Rules.Note n, String kind, int slot) {
        NotificationManager m = c.getSystemService(NotificationManager.class);
        m.createNotificationChannel(new NotificationChannel(DAYS, "IPO days", NotificationManager.IMPORTANCE_HIGH));
        m.createNotificationChannel(new NotificationChannel(NEWS, "New IPO and allotment", NotificationManager.IMPORTANCE_HIGH));
        Intent open = new Intent(c, MainActivity.class).setAction(Intent.ACTION_VIEW).setData(Uri.parse(Reminder.SITE + n.place));
        PendingIntent tap = PendingIntent.getActivity(c, slot, open, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        Notification.Builder b = new Notification.Builder(c, kind).setSmallIcon(R.drawable.bell).setColor(c.getColor(R.color.green))
                .setContentTitle(n.title).setContentText(n.text).setContentIntent(tap).setAutoCancel(true).setCategory(Notification.CATEGORY_REMINDER);
        if (n.facts.length == 0) b.setStyle(new Notification.BigTextStyle().bigText(n.more));
        else {
            Bitmap logo = n.logo == null ? null : logo(n.logo);
            b.setStyle(new Notification.DecoratedCustomViewStyle()).setCustomContentView(words(c, R.layout.note_small, n.title, n.text, logo)).setCustomBigContentView(numbers(c, n, logo));
        }
        m.notify(slot, b.build());
    }

    /** The logo stands in the layout: as Android's own large icon it would take room from the numbers. */
    private static RemoteViews words(Context c, int layout, String title, String text, Bitmap logo) {
        RemoteViews v = new RemoteViews(c.getPackageName(), layout);
        v.setTextViewText(R.id.title, title);
        v.setTextViewText(R.id.text, text);
        if (logo != null) {
            v.setImageViewBitmap(R.id.logo, logo);
            v.setViewVisibility(R.id.logo, View.VISIBLE);
        }
        return v;
    }

    private static RemoteViews numbers(Context c, Rules.Note n, Bitmap logo) {
        RemoteViews v = words(c, R.layout.note, n.title, n.more, logo);
        for (int i = 0; i < NAMES.length; i++) {
            boolean there = i < n.facts.length;
            v.setViewVisibility(NAMES[i], there ? View.VISIBLE : View.INVISIBLE);
            v.setViewVisibility(VALUES[i], there ? View.VISIBLE : View.INVISIBLE);
            if (!there) continue;
            v.setTextViewText(NAMES[i], n.facts[i][0]);
            v.setTextViewText(VALUES[i], n.facts[i][1]);
        }
        // Where Android can, the colour follows when the phone turns dark later
        if (n.level >= 0 && Build.VERSION.SDK_INT >= 31) v.setColor(R.id.value1, "setTextColor", TONES[n.level]);
        else if (n.level >= 0) v.setTextColor(R.id.value1, c.getColor(TONES[n.level]));
        return v;
    }

    /** The logo on white, because most of them are drawn for that. Without it the notification comes all the same. */
    private static Bitmap logo(String at) {
        try {
            HttpURLConnection h = (HttpURLConnection) new URL(Reminder.SITE + at).openConnection();
            h.setConnectTimeout(1500);
            h.setReadTimeout(1500);
            Bitmap art;
            try (InputStream in = h.getInputStream()) {
                art = BitmapFactory.decodeStream(in);
            } finally {
                h.disconnect();
            }
            if (art == null) return null;
            int[] px = new int[art.getWidth() * art.getHeight()];
            art.getPixels(px, 0, art.getWidth(), 0, 0, art.getWidth(), art.getHeight());
            int[] box = Emblem.part(px, art.getWidth(), art.getHeight());
            Rect part = new Rect(box[0], box[1], box[2], box[3]);
            int size = 192, room = size - (part.width() > part.height() * 1.5 ? 12 : 32);
            float by = Math.min((float) room / part.width(), (float) room / part.height()), w = part.width() * by, t = part.height() * by;
            Bitmap out = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888);
            Canvas on = new Canvas(out);
            Paint p = new Paint(Paint.ANTI_ALIAS_FLAG | Paint.FILTER_BITMAP_FLAG);
            p.setColor(Color.WHITE);
            on.drawRoundRect(new RectF(0, 0, size, size), 44, 44, p);
            on.drawBitmap(art, part, new RectF((size - w) / 2, (size - t) / 2, (size + w) / 2, (size + t) / 2), p);
            return out;
        } catch (Exception e) {
            return null;
        }
    }

    private Card() {}
}
