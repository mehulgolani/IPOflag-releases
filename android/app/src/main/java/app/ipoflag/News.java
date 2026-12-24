package app.ipoflag;

import android.app.job.JobInfo;
import android.app.job.JobParameters;
import android.app.job.JobScheduler;
import android.app.job.JobService;
import android.content.ComponentName;
import android.content.Context;
import android.util.Log;
import org.json.JSONObject;

/** Looks for new IPOs and allotments about every half hour, also while the app is closed. Android decides on the exact moment, and
 * waits longer while the phone lies still for hours. */
public class News extends JobService {
    private static final int ID = 23;

    static void schedule(Context c) {
        try {
            JobScheduler s = c.getSystemService(JobScheduler.class);
            if (s.getPendingJob(ID) != null) return;
            s.schedule(new JobInfo.Builder(ID, new ComponentName(c, News.class)).setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY).setPeriodic(30 * 60_000L).setPersisted(true).build());
        } catch (RuntimeException e) {
            // Some phones refuse this. The app still opens, and shows the news then
            Log.w("ipoflag", "No look in the background", e);
        }
    }

    @Override
    public boolean onStartJob(JobParameters p) {
        Context c = getApplicationContext();
        if (!Reminder.store(c).getString("mine", "{}").contains("\"news\"")) return false; // switched off
        new Thread(() -> {
            try {
                JSONObject data = Reminder.fetch();
                Announced.mark(c, data.getJSONArray("ipos"), true);
                Reminder.news(c, data);
            } catch (Exception e) {
                // No internet: the next time
            }
            jobFinished(p, false);
        }).start();
        return true;
    }

    @Override
    public boolean onStopJob(JobParameters p) {
        return false;
    }
}
