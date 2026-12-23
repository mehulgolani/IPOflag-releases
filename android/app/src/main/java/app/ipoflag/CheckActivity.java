package app.ipoflag;

import android.annotation.SuppressLint;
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
import android.os.Handler;
import android.os.Looper;
import android.os.PersistableBundle;
import android.view.Gravity;
import android.view.View;
import android.view.WindowInsets;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.LinearLayout;
import android.widget.TextView;
import java.util.Set;

/** Opens the registrar's official page, fills in the IPO and one saved PAN, and leaves the registrar's answer on screen. */
public class CheckActivity extends Activity {
    /** The PAN is only ever typed into these pages. Keep the same list as REGISTRARS in tools/update.py. */
    static final Set<String> REGISTRARS = Set.of("in.mpms.mufg.com", "ipostatus.kfintech.com", "ipo.bigshareonline.com", "ipo.cameoindia.com",
            "www.skylinerta.com", "www.purvashare.com", "maashitla.com", "www.integratedregistry.in");
    private static final int EVERY = 600, MOST = 70;

    private final Handler clock = new Handler(Looper.getMainLooper());
    private WebView web;
    private TextView status;
    private String host, name, ipo, pan, script;
    private int tries;
    private boolean over;

    static boolean allowed(Uri u) {
        return u != null && "https".equals(u.getScheme()) && u.getHost() != null && REGISTRARS.contains(u.getHost()) && u.getUserInfo() == null && u.getPort() == -1;
    }

    @SuppressLint("SetJavaScriptEnabled")
    @SuppressWarnings("deprecation")
    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        Intent i = getIntent();
        Uri page = i.getData();
        name = i.getStringExtra("name");
        ipo = i.getStringExtra("ipo");
        pan = i.getStringExtra("pan");
        script = i.getStringExtra("script");
        if (!allowed(page) || pan == null || script == null) {
            finish();
            return;
        }
        host = page.getHost();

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
        status = text("Opening " + host, 13, dim);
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

        web = new WebView(this);
        root.addView(web, new LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 0, 1));
        setContentView(root);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        s.setUseWideViewPort(true);
        s.setLoadWithOverviewMode(true);
        web.setWebViewClient(new WebViewClient() {
            @Override
            public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
                return r.isForMainFrame() && !allowed(r.getUrl()); // stay on registrar pages
            }

            @Override
            public void onReceivedError(WebView v, WebResourceRequest r, WebResourceError e) {
                if (r.isForMainFrame()) end("Couldn’t open the page. Check your internet, or try again later.");
            }
        });
        web.loadUrl(page.toString());
        clock.postDelayed(this::fill, EVERY);
    }

    /** Runs the filling script again and again until it says how it went. */
    private void fill() {
        if (over) return;
        if (++tries > MOST) {
            byHand();
            return;
        }
        String at = web.getUrl();
        if (at == null || !host.equals(Uri.parse(at).getHost())) {
            clock.postDelayed(this::fill, EVERY);
            return;
        }
        web.evaluateJavascript(script, r -> {
            if (over) return;
            if ("\"done\"".equals(r)) end("PAN filled in. The registrar’s answer shows below.");
            else if ("\"missing\"".equals(r)) end(ipo + " isn’t on this page yet, so the result is probably not out.");
            else if ("\"hand\"".equals(r)) byHand();
            else {
                status.setText("Filling in the form");
                clock.postDelayed(this::fill, EVERY);
            }
        });
    }

    private void byHand() {
        ClipData c = ClipData.newPlainText("PAN", pan);
        PersistableBundle b = new PersistableBundle();
        b.putBoolean(Build.VERSION.SDK_INT >= 33 ? ClipDescription.EXTRA_IS_SENSITIVE : "android.content.extra.IS_SENSITIVE", true);
        c.getDescription().setExtras(b);
        getSystemService(ClipboardManager.class).setPrimaryClip(c);
        end("PAN copied. Choose the IPO below and paste it.");
    }

    private void end(String say) {
        if (over) return;
        over = true;
        status.setText(say);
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
        over = true;
        clock.removeCallbacksAndMessages(null);
        if (web != null) web.destroy();
        super.onDestroy();
    }
}
