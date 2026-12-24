package app.ipoflag;

import android.content.Context;
import android.content.SharedPreferences;
import android.webkit.WebSettings;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URI;
import java.net.URL;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.Iterator;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

/**
 * Finds out from the registrars themselves which allotments are out. A registrar adds an IPO to the public list on its page at that
 * moment. Some of them answer phones but not the server that collects the figures, so without this their allotments would show hours
 * late. Only the lists are read: no PAN is needed for that, and none is sent. The same reading as in tools/update.py.
 */
final class Announced {
    private static final Map<String, String> PAGES = Map.of(
            "in.mpms.mufg.com", "https://in.mpms.mufg.com/Initial_Offer/IPO.aspx/GetDetails",
            "ipostatus.kfintech.com", "https://ipostatus.kfintech.com/",
            "ipo.bigshareonline.com", "https://ipo.bigshareonline.com/IPO_Status.html",
            "www.skylinerta.com", "https://www.skylinerta.com/ipo.php",
            "www.purvashare.com", "https://www.purvashare.com/investor-service/ipo-query");
    /** The page of Bigshare also has a list of languages. */
    private static final Set<String> TONGUES = Set.of("english", "hindi", "marathi", "gujrati", "gujarati", "telugu", "bengali", "tamil", "kannada", "malayalam", "punjabi");
    private static final int MOST = 3_000_000;
    private static final long PAUSE = 3 * 60_000L;
    private static final Map<String, Long> asked = new HashMap<>();

    interface Lists { List<String> of(String host) throws Exception; }

    /** Marks in [ipos] what this phone has found out by itself, now if it may [ask], or earlier. */
    static synchronized void mark(Context c, JSONArray ipos, boolean ask) throws JSONException {
        SharedPreferences s = Reminder.store(c);
        JSONObject own = new JSONObject(s.getString("own", "{}"));
        String now = LocalDateTime.now(ZoneId.of("Asia/Kolkata")).truncatedTo(ChronoUnit.MINUTES).toString();
        if (ask && find(ipos, own, host -> read(host, WebSettings.getDefaultUserAgent(c)), now)) s.edit().putString("own", own.toString()).apply();
        put(ipos, own);
    }

    /** Asks the registrars of those that could be out by now, and adds the ids of those that are, with the time. */
    static boolean find(JSONArray ipos, JSONObject own, Lists lists, String now) throws JSONException {
        String today = now.substring(0, 10);
        Map<String, List<String>> read = new HashMap<>();
        boolean more = false;
        // What is no longer there is forgotten
        StringBuilder here = new StringBuilder(" ");
        for (int i = 0; i < ipos.length(); i++) here.append(ipos.getJSONObject(i).optInt("id")).append(' ');
        for (Iterator<String> k = own.keys(); k.hasNext(); ) if (here.indexOf(" " + k.next() + " ") < 0) k.remove();
        for (int i = 0; i < ipos.length(); i++) {
            JSONObject r = ipos.getJSONObject(i);
            String key = String.valueOf(r.optInt("id")), host = host(r);
            if (r.optBoolean("out") || own.has(key) || r.optString("close").compareTo(today) >= 0 || !PAGES.containsKey(host)) continue;
            if (!read.containsKey(host)) {
                List<String> names = null;
                try {
                    names = lists.of(host);
                } catch (Exception e) {
                    // Not now: the figures say it later, or the next look does
                }
                read.put(host, names);
            }
            if (read.get(host) == null || !listed(r.optString("name"), read.get(host))) continue;
            own.put(key, now);
            more = true;
        }
        return more;
    }

    static void put(JSONArray ipos, JSONObject own) throws JSONException {
        for (int i = 0; i < ipos.length(); i++) {
            JSONObject r = ipos.getJSONObject(i);
            String at = own.optString(String.valueOf(r.optInt("id")));
            if (at.isEmpty()) continue;
            r.put("out", true).put("outAt", at);
            if (r.optString("allot").compareTo(at.substring(0, 10)) > 0) r.put("allot", at.substring(0, 10)); // earlier than planned
        }
    }

    private static String host(JSONObject r) {
        try {
            return r.isNull("check") ? "" : String.valueOf(new URI(r.optString("check")).getHost());
        } catch (Exception e) {
            return "";
        }
    }

    /** The names in a registrar's list. Null when it was read a moment ago. */
    private static List<String> read(String host, String browser) throws Exception {
        long now = System.currentTimeMillis();
        Long last = asked.get(host);
        if (last != null && now >= last && now - last < PAUSE) return null;
        asked.put(host, now);
        String page = PAGES.get(host);
        if (host.equals("ipo.bigshareonline.com")) {
            // Its other two servers have the same list
            for (String server : new String[] {"ipo1", "ipo2"}) {
                try {
                    List<String> names = names(host, get(page, false, browser));
                    if (!names.isEmpty()) return names;
                } catch (IOException e) {
                    // The next one, then
                }
                page = PAGES.get(host).replace("//ipo.", "//" + server + ".");
            }
        }
        String said = get(page, host.startsWith("in.mpms"), browser);
        if (host.startsWith("ipostatus")) {
            Matcher m = Pattern.compile("src=\"\\./(static/js/main[^\"]+)\"").matcher(said);
            if (!m.find()) return null;
            said = get(page + m.group(1), false, browser);
        }
        return names(host, said);
    }

    static List<String> names(String host, String said) throws JSONException {
        String how = "(?is)<option[^>]*value=\"[^\"]+\"[^>]*>(.*?)(?=</?option|</select)";
        if (host.startsWith("in.mpms")) {
            said = new JSONObject(said).getString("d");
            how = "<companyname>(.*?)</companyname>";
        } else if (!host.startsWith("ipostatus")) {
            said = said.replaceAll("(?s)<!--.*?-->", ""); // Bigshare hides old companies in a comment: nobody can choose those
        } else how = "\"clientId\":\"[^\"]*\",\"name\":\"([^\"]*)\"";
        List<String> all = new ArrayList<>();
        Pattern other = Pattern.compile("(?i)\\b(ncds?|rights?|buy ?back|bonds?)\\b");
        for (Matcher m = Pattern.compile(how).matcher(said); m.find(); ) {
            String name = m.group(1).replaceAll("<[^>]+>", " ").replace("&amp;", "&"), w = words(name);
            if (!w.isEmpty() && !TONGUES.contains(w) && !other.matcher(name).find()) all.add(w);
        }
        return all;
    }

    static String words(String name) {
        String s = name.toLowerCase(Locale.ENGLISH).replace("&", " and ").replaceAll("\\b(limited|ltd|ipo|sme|the|private|pvt)\\b", " ");
        return s.replaceAll("[^a-z0-9]+", " ").trim();
    }

    static boolean listed(String name, List<String> names) {
        String want = words(name);
        if (want.isEmpty()) return false;
        for (String w : names) if (w.equals(want) || w.startsWith(want + " ") || w.length() > 5 && want.startsWith(w + " ")) return true;
        return false;
    }

    /** The registrars turn away what doesn't say which browser it is, so this says the name of the phone's own one, which shows the same
     * pages when a result is checked. */
    private static String get(String page, boolean post, String browser) throws IOException {
        HttpURLConnection h = (HttpURLConnection) new URL(page).openConnection();
        h.setConnectTimeout(8000);
        h.setReadTimeout(12_000);
        h.setRequestProperty("User-Agent", browser);
        try {
            if (post) {
                h.setDoOutput(true);
                h.setRequestProperty("Content-Type", "application/json; charset=utf-8");
                h.getOutputStream().write("{}".getBytes());
            }
            try (InputStream in = h.getInputStream()) {
                ByteArrayOutputStream all = new ByteArrayOutputStream();
                byte[] part = new byte[16_384];
                for (int n; (n = in.read(part)) > 0; ) {
                    all.write(part, 0, n);
                    if (all.size() > MOST) throw new IOException("too long");
                }
                return all.toString("UTF-8");
            }
        } finally {
            h.disconnect();
        }
    }

    private Announced() {}
}
