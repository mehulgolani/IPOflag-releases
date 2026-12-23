package app.ipoflag;

import android.Manifest;
import android.annotation.SuppressLint;
import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.Intent;
import android.graphics.Color;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.view.View;
import android.view.WindowInsets;
import android.webkit.JavascriptInterface;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.FrameLayout;
import org.json.JSONObject;

/** Shows the IPO Flag site full screen and links it to the phone's reminders and share menu. */
public class MainActivity extends Activity {
    private WebView web;
    private FrameLayout root;
    private Registrar asking;
    private Cloud cloud;

    @SuppressLint("SetJavaScriptEnabled")
    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        web = new WebView(this);
        root = new FrameLayout(this);
        paint(Reminder.store(this).getBoolean("dark", false));
        root.addView(web);
        if (Build.VERSION.SDK_INT >= 30) {
            root.setOnApplyWindowInsetsListener((v, all) -> {
                android.graphics.Insets b = all.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout());
                v.setPadding(b.left, b.top, b.right, b.bottom);
                return WindowInsets.CONSUMED;
            });
        }
        setContentView(root);

        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        web.addJavascriptInterface(new Phone(), "IPOFlagApp");
        web.setWebViewClient(new WebViewClient() {
            @Override
            public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
                if (r.getUrl().toString().startsWith(Reminder.SITE)) return false;
                // Only our own site opens inside the app
                try {
                    if ("https".equals(r.getUrl().getScheme())) startActivity(new Intent(Intent.ACTION_VIEW, r.getUrl()));
                } catch (ActivityNotFoundException ignored) {
                }
                return true;
            }

            @Override
            public void onReceivedError(WebView v, WebResourceRequest r, WebResourceError e) {
                if (r.isForMainFrame()) offline();
            }
        });
        if (state == null || web.restoreState(state) == null) web.loadUrl(address(getIntent()));

        cloud = new Cloud(this, (job, word, text) -> {
            String at = web.getUrl();
            if (!isDestroyed() && at != null && at.startsWith(Reminder.SITE)) web.evaluateJavascript("clouded(" + job + ",'" + word + "'," + JSONObject.quote(text) + ")", null);
        });
        Reminder.schedule(this);
        if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != 0) {
            requestPermissions(new String[] {Manifest.permission.POST_NOTIFICATIONS}, 1);
        }
    }

    /** Matches the bars at the top and bottom of the screen to the chosen theme. */
    @SuppressWarnings("deprecation")
    private void paint(boolean dark) {
        int c = dark ? Color.rgb(28, 31, 34) : Color.WHITE;
        root.setBackgroundColor(c);
        web.setBackgroundColor(c);
        getWindow().setStatusBarColor(c);
        getWindow().setNavigationBarColor(c);
        getWindow().getDecorView().setSystemUiVisibility(dark ? 0 : View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR | View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR);
    }

    /** The registrar's page sits full size behind the site, because a page without a size doesn't lay itself out. */
    private void ask(int job, Uri page, String fill, String read) {
        hush();
        if (isDestroyed()) return;
        asking = new Registrar(this, page, fill, read, word -> {
            hush();
            String at = web.getUrl();
            if (at != null && at.startsWith(Reminder.SITE)) web.evaluateJavascript("heard(" + job + ",'" + (word.equals("hand") ? "fail" : word) + "')", null);
        });
        asking.web.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS);
        asking.web.setFocusable(false);
        root.addView(asking.web, 0);
    }

    private void hush() {
        if (asking == null) return;
        root.removeView(asking.web);
        asking.close();
        asking = null;
    }

    @Override
    protected void onActivityResult(int request, int result, Intent data) {
        super.onActivityResult(request, result, data);
        if (request == Cloud.SIGN_IN) cloud.back(result, data);
    }

    private void offline() {
        web.loadDataWithBaseURL(null, "<meta name=viewport content='width=device-width'><body style='font:16px/24px sans-serif;text-align:center;padding:35vh 24px 0;color:#1c1e21'>"
                + "No internet connection.<p><a style='color:#0a7a4e;font-weight:600' href='" + Reminder.SITE + "'>Try again</a>", "text/html", "utf-8", null);
    }

    private static String address(Intent i) {
        String to = i.getDataString();
        return to != null && to.startsWith(Reminder.SITE) ? to : Reminder.SITE;
    }

    @Override
    protected void onNewIntent(Intent i) {
        super.onNewIntent(i);
        if (i.getData() != null) web.loadUrl(address(i));
    }

    @Override
    protected void onSaveInstanceState(Bundle out) {
        super.onSaveInstanceState(out);
        web.saveState(out);
    }

    @Override
    protected void onPause() {
        web.onPause();
        super.onPause();
    }

    @Override
    protected void onResume() {
        super.onResume();
        web.onResume();
    }

    @Override
    protected void onDestroy() {
        hush();
        cloud.close();
        web.destroy();
        super.onDestroy();
    }

    @SuppressWarnings("deprecation")
    @Override
    public void onBackPressed() {
        if (web.canGoBack()) web.goBack();
        else super.onBackPressed();
    }

    /** What the site can ask of the phone. */
    private class Phone {
        @JavascriptInterface
        public void sync(String mine) {
            Reminder.store(MainActivity.this).edit().putString("mine", mine).apply();
        }

        @JavascriptInterface
        public int version() {
            return Updater.version(MainActivity.this);
        }

        /** Asks a registrar about one PAN behind the scenes, then gives the site the answer: heard(job, word). */
        @JavascriptInterface
        public void ask(int job, String url, String fill, String read) {
            Uri u = Uri.parse(url);
            if (Registrar.allowed(u)) runOnUiThread(() -> MainActivity.this.ask(job, u, fill, read));
        }

        /** The backup in the person's own Google Drive. The answer comes as clouded(job, word, text). */
        @JavascriptInterface
        public void cloud(int job, String act, String text, boolean ask) {
            runOnUiThread(() -> cloud.run(job, act, text, ask));
        }

        @JavascriptInterface
        public void hush() {
            runOnUiThread(MainActivity.this::hush);
        }

        /** Opens a registrar's page inside the app and fills in one PAN. */
        @JavascriptInterface
        public void check(String url, String name, String ipo, String pan, String script) {
            Uri u = Uri.parse(url);
            if (!Registrar.allowed(u)) return;
            startActivity(new Intent(MainActivity.this, CheckActivity.class).setData(u)
                    .putExtra("name", name).putExtra("ipo", ipo).putExtra("pan", pan).putExtra("script", script));
        }

        @JavascriptInterface
        public void update() {
            Updater.start(MainActivity.this);
        }

        @JavascriptInterface
        public void look(boolean dark) {
            Reminder.store(MainActivity.this).edit().putBoolean("dark", dark).apply();
            runOnUiThread(() -> paint(dark));
        }

        @JavascriptInterface
        public void share(String title, String link) {
            Intent i = new Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_SUBJECT, title).putExtra(Intent.EXTRA_TEXT, title + "\n" + link);
            startActivity(Intent.createChooser(i, null));
        }
    }
}
