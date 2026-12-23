package app.ipoflag;

import android.app.Activity;
import android.content.ClipData;
import android.content.ClipDescription;
import android.content.ClipboardManager;
import android.content.Intent;
import android.graphics.Color;
import android.graphics.Typeface;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.PersistableBundle;
import android.view.Gravity;
import android.view.View;
import android.view.WindowInsets;
import android.widget.LinearLayout;
import android.widget.TextView;

/** Opens the registrar's official page, fills in the IPO and one saved PAN, and leaves the registrar's answer on screen. */
public class CheckActivity extends Activity {
    private TextView status;
    private Registrar page;
    private String ipo, pan;

    @SuppressWarnings("deprecation")
    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        Intent i = getIntent();
        Uri at = i.getData();
        String name = i.getStringExtra("name");
        ipo = i.getStringExtra("ipo");
        pan = i.getStringExtra("pan");
        String script = i.getStringExtra("script");
        if (!Registrar.allowed(at) || pan == null || script == null) {
            finish();
            return;
        }
        boolean dark = Reminder.store(this).getBoolean("dark", false);
        int back = dark ? Color.rgb(28, 31, 34) : Color.WHITE, ink = dark ? Color.rgb(240, 241, 243) : Color.rgb(28, 30, 33), dim = dark ? Color.rgb(176, 180, 186) : Color.rgb(92, 96, 102);
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(back);
        getWindow().setStatusBarColor(back);
        getWindow().setNavigationBarColor(back);
        getWindow().getDecorView().setSystemUiVisibility(dark ? 0 : View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR | View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR);
        if (Build.VERSION.SDK_INT >= 30) {
            root.setOnApplyWindowInsetsListener((v, all) -> {
                android.graphics.Insets b = all.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout() | WindowInsets.Type.ime());
                v.setPadding(b.left, b.top, b.right, b.bottom);
                return WindowInsets.CONSUMED;
            });
        }

        LinearLayout bar = new LinearLayout(this);
        bar.setGravity(Gravity.CENTER_VERTICAL);
        bar.setPadding(px(20), px(12), px(8), px(12));
        LinearLayout words = new LinearLayout(this);
        words.setOrientation(LinearLayout.VERTICAL);
        TextView title = text(ipo + (name == null || name.isEmpty() ? "" : ", " + name), 16, ink);
        title.setTypeface(Typeface.create("sans-serif-medium", Typeface.NORMAL));
        status = text("Filling in " + at.getHost(), 13, dim);
        status.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);
        words.addView(title);
        words.addView(status);
        bar.addView(words, new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1));
        TextView close = text("Close", 14, ink);
        close.setTypeface(Typeface.create("sans-serif-medium", Typeface.NORMAL));
        close.setGravity(Gravity.CENTER);
        close.setMinHeight(px(48));
        close.setPadding(px(12), 0, px(12), 0);
        close.setOnClickListener(v -> finish());
        bar.addView(close);
        root.addView(bar);

        page = new Registrar(this, at, script, null, this::end);
        root.addView(page.web, new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1));
        setContentView(root);
    }

    private void end(String word) {
        switch (word) {
            case "done" -> status.setText("PAN filled in. The registrar’s answer shows below.");
            case "missing" -> status.setText(ipo + " isn’t on this page yet, so the result is probably not out.");
            case "fail" -> status.setText("Couldn’t open the page. Check your internet, or try again later.");
            default -> byHand();
        }
    }

    private void byHand() {
        ClipData c = ClipData.newPlainText("PAN", pan);
        PersistableBundle b = new PersistableBundle();
        b.putBoolean(Build.VERSION.SDK_INT >= 33 ? ClipDescription.EXTRA_IS_SENSITIVE : "android.content.extra.IS_SENSITIVE", true);
        c.getDescription().setExtras(b);
        getSystemService(ClipboardManager.class).setPrimaryClip(c);
        status.setText("PAN copied. Choose the IPO below and paste it.");
    }

    private TextView text(String s, int size, int color) {
        TextView t = new TextView(this);
        t.setText(s);
        t.setTextSize(size);
        t.setTextColor(color);
        return t;
    }

    private int px(int dp) {
        return Math.round(dp * getResources().getDisplayMetrics().density);
    }

    @Override
    protected void onDestroy() {
        if (page != null) page.close();
        super.onDestroy();
    }
}
