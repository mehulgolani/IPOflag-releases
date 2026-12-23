package app.ipoflag;

import android.annotation.SuppressLint;
import android.content.Context;
import android.net.Uri;
import android.os.Handler;
import android.os.Looper;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import java.util.Set;
import java.util.function.Consumer;

/** A registrar's official page: opens it, runs the script that fills in its form and, if asked, the one that reads the answer. */
class Registrar {
    /** A PAN is only ever typed into these pages. Keep the same list as REGISTRARS in tools/update.py. */
    static final Set<String> HOSTS = Set.of("in.mpms.mufg.com", "ipostatus.kfintech.com", "ipo.bigshareonline.com", "ipo.cameoindia.com",
            "www.skylinerta.com", "www.purvashare.com", "maashitla.com", "www.integratedregistry.in");
    private static final int EVERY = 600, FILL = 70, READ = 120;

    final WebView web;
    private final Handler clock = new Handler(Looper.getMainLooper());
    private final String host, read;
    private final Consumer<String> tell;
    private String script;
    private int left = FILL;
    private boolean over;

    static boolean allowed(Uri u) {
        return u != null && "https".equals(u.getScheme()) && u.getHost() != null && HOSTS.contains(u.getHost()) && u.getUserInfo() == null && u.getPort() == -1;
    }

    /** Tells one word when finished: the scripts' own answer, "hand" when the form couldn't be filled in, or "fail". */
    @SuppressLint("SetJavaScriptEnabled")
    Registrar(Context c, Uri page, String fill, String read, Consumer<String> tell) {
        this.host = page.getHost();
        this.script = fill;
        this.read = read;
        this.tell = tell;
        web = new WebView(c);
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
                if (r.isForMainFrame()) end("fail");
            }
        });
        web.loadUrl(page.toString());
        clock.postDelayed(this::step, EVERY);
    }

    /** Runs the current script again and again until it says something other than "wait". */
    private void step() {
        if (over) return;
        if (--left < 0) {
            end(script.equals(read) ? "fail" : "hand");
            return;
        }
        String at = web.getUrl();
        if (at == null || !host.equals(Uri.parse(at).getHost())) {
            clock.postDelayed(this::step, EVERY);
            return;
        }
        web.evaluateJavascript(script, r -> {
            if (over) return;
            String word = r == null || !r.matches("\"[a-z]+( \\d{1,12})?\"") ? "wait" : r.substring(1, r.length() - 1);
            if (word.equals("done") && read != null) {
                script = read;
                left = READ;
            } else if (!word.equals("wait")) {
                end(word);
                return;
            }
            clock.postDelayed(this::step, EVERY);
        });
    }

    private void end(String word) {
        if (over) return;
        over = true;
        tell.accept(word);
    }

    void close() {
        over = true;
        clock.removeCallbacksAndMessages(null);
        web.destroy();
    }
}
