package app.ipoflag;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.time.DayOfWeek;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import org.json.JSONArray;
import org.json.JSONObject;

/** Wakes on weekdays at the time the person has picked, in India time, and says which good IPOs close or open today. */
public class Reminder extends BroadcastReceiver {
    static final String SITE = "https://mehulgolani.github.io/IPOflag-releases/";
    private static final ZoneId INDIA = ZoneId.of("Asia/Kolkata");
    private static final String TRY = "try";

    static SharedPreferences store(Context c) {
        return c.getSharedPreferences("mine", Context.MODE_PRIVATE);
    }

    static void schedule(Context c) {
        LocalTime time = time(store(c).getString("mine", "{}"));
        ZonedDateTime now = ZonedDateTime.now(INDIA), at = now.with(time);
        while (!at.isAfter(now) || at.getDayOfWeek() == DayOfWeek.SATURDAY || at.getDayOfWeek() == DayOfWeek.SUNDAY) at = at.plusDays(1);
        alarm(c, at.toInstant().toEpochMilli(), 0);
    }

    /** 10 am until the person picks another time. */
    static LocalTime time(String mine) {
        try {
            return LocalTime.parse(new JSONObject(mine).optString("at", "10:00"));
        } catch (Exception e) {
            return LocalTime.of(10, 0);
        }
    }

    private static void alarm(Context c, long at, int tries) {
        Intent i = new Intent(c, Reminder.class).putExtra(TRY, tries).setAction("app.ipoflag.CHECK");
        PendingIntent p = PendingIntent.getBroadcast(c, 0, i, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        AlarmManager m = c.getSystemService(AlarmManager.class);
        // Whoever picks 8:30 on a clock expects it at 8:30. Without the permission Android may be some minutes late.
        if (Build.VERSION.SDK_INT < 31 || m.canScheduleExactAlarms()) m.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, p);
        else m.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, p);
    }

    @Override
    public void onReceive(Context context, Intent intent) {
        Context c = context.getApplicationContext();
        if (!"app.ipoflag.CHECK".equals(intent.getAction())) {
            schedule(c);
            News.schedule(c);
            if (Intent.ACTION_MY_PACKAGE_REPLACED.equals(intent.getAction())) updated(c);
            return;
        }
        int tries = intent.getIntExtra(TRY, 0);
        PendingResult result = goAsync();
        new Thread(() -> {
            try {
                check(c);
                schedule(c);
            } catch (Exception e) {
                // No internet: try again every 15 minutes, for up to two hours
                if (tries < 8) alarm(c, System.currentTimeMillis() + 15 * 60_000L, tries + 1);
                else schedule(c);
            } finally {
                result.finish();
            }
        }).start();
    }

    /** Android closes an app that updates itself, so this says that it worked and leads back in. */
    private static void updated(Context c) {
        if (!store(c).getBoolean("updating", false)) return;
        store(c).edit().remove("updating").apply();
        Card.show(c, new Rules.Note(0, "IPO Flag is updated", "Tap to open the new version."), Card.DAYS, 2);
    }

    static JSONObject fetch() throws Exception {
        HttpURLConnection h = (HttpURLConnection) new URL(SITE + "data.json?t=" + System.currentTimeMillis() / 60_000).openConnection();
        h.setConnectTimeout(4000);
        h.setReadTimeout(4000);
        try (InputStream in = h.getInputStream()) {
            ByteArrayOutputStream all = new ByteArrayOutputStream();
            byte[] part = new byte[8192];
            for (int n; (n = in.read(part)) > 0; ) all.write(part, 0, n);
            return new JSONObject(all.toString("UTF-8"));
        } finally {
            h.disconnect();
        }
    }

    private static void check(Context c) throws Exception {
        JSONObject data = fetch(), mine = new JSONObject(store(c).getString("mine", "{}"));
        ZonedDateTime time = ZonedDateTime.now(INDIA);
        String today = time.toLocalDate().toString();
        Announced.mark(c, data.getJSONArray("ipos"), false); // it has only seconds, so nobody is asked now
        for (Rules.Note n : Rules.today(data.getJSONArray("ipos"), mine, today, time.getHour() >= 10)) Card.show(c, n, Card.DAYS, n.id + 10);
        news(c, data);
    }

    /** New IPOs and allotments since the last look. The daily check and the one in the background both come here, one after the other. */
    static synchronized void news(Context c, JSONObject data) throws Exception {
        JSONArray ipos = data.getJSONArray("ipos");
        SharedPreferences s = store(c);
        Set<String> all = new HashSet<>(), outs = new HashSet<>();
        for (int i = 0; i < ipos.length(); i++) {
            JSONObject r = ipos.getJSONObject(i);
            all.add(String.valueOf(r.getInt("id")));
            if (r.optBoolean("out")) outs.add(String.valueOf(r.getInt("id")));
        }
        List<Rules.Note> notes = Rules.news(ipos, new JSONObject(s.getString("mine", "{}")), s.getStringSet("known", null), s.getStringSet("outs", null));
        s.edit().putStringSet("known", all).putStringSet("outs", outs).apply();
        for (Rules.Note n : notes) Card.show(c, n, Card.NEWS, n.id + (n.text.equals(Rules.OUT) ? 2_000_000 : 1_000_000));
    }
}
