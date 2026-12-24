package app.ipoflag;

import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import org.json.JSONArray;
import org.json.JSONObject;

/** Decides which IPOs deserve a notification today. Same rating limits as lib/core/ipo.dart. */
final class Rules {
    static final double MUST = 50, CAN = 20;

    static final String OUT = "Allotment is out";
    private static final String OUT_MORE = "Allotment is out. Tap to check if you got shares.";

    static final class Note {
        final int id;
        /** The name of the IPO, what happens in a few words that fit beside the logo, and the whole sentence for the opened notification. */
        final String title, text, more;
        /** Up to three numbers with their names, and the rating that colours the first of them, 0 to 3, or -1 for none. */
        final String[][] facts;
        final int level;
        /** The picture of the company, and where a tap leads. */
        String logo, place;

        Note(int id, String title, String text) {
            this(id, title, text, text, -1);
        }

        Note(int id, String title, String text, String more, int level, String[]... facts) {
            this.id = id;
            this.title = title;
            this.text = text;
            this.more = more;
            this.level = level;
            this.facts = facts;
            place = id == 0 ? "#/calendar" : "#/ipo/" + id;
        }

        private Note of(JSONObject r) {
            logo = r.isNull("logo") ? null : r.optString("logo");
            return this;
        }
    }

    /** The lower GMP of the two sites as a percentage, or -1 when only one site has it. */
    static double gmp(JSONObject r) {
        if (r.isNull("gmp") || r.isNull("gmp2")) return -1;
        return Math.min(r.optDouble("gmp"), r.optDouble("gmp2")) / r.optDouble("price") * 100;
    }

    /** The same as in the app: the lower GMP counts, and with only one site an IPO is Risky at best. */
    static int level(JSONObject r) {
        double both = gmp(r), high = Math.max(r.optDouble("gmp", 0), r.optDouble("gmp2", 0)) / r.optDouble("price") * 100;
        return both >= MUST ? 3 : both >= CAN ? 2 : high >= 2 ? 1 : 0;
    }

    /** The lower GMP in rupees. NaN when no site has one. */
    private static double lower(JSONObject r) {
        double a = r.optDouble("gmp"), b = r.optDouble("gmp2");
        return Double.isNaN(a) ? b : Double.isNaN(b) ? a : Math.min(a, b);
    }

    private static String percent(JSONObject r) {
        double p = lower(r) / r.optDouble("price") * 100;
        return Double.isNaN(p) ? "Not known" : p > 0 && p < 1 ? "<1%" : (int) Math.floor(p) + "%";
    }

    private static String profit(JSONObject r) {
        double g = lower(r);
        return Double.isNaN(g) ? "Not known" : rs(Math.floor(g * r.optInt("qty") + .5));
    }

    /** ₹2,81,690 or ₹63.50 */
    static String rs(double v) {
        long paise = Math.round(Math.abs(v) * 100), whole = paise / 100;
        String s = String.valueOf(whole), end = s.length() > 3 ? s.substring(s.length() - 3) : s, head = s.substring(0, s.length() - end.length());
        head = head.replaceAll("(\\d)(?=(\\d\\d)+$)", "$1,");
        return (v < 0 ? "−₹" : "₹") + head + (head.isEmpty() ? "" : ",") + end + (paise % 100 == 0 ? "" : String.format(java.util.Locale.ENGLISH, ".%02d", paise % 100));
    }

    /** 28-30 Dec, or 30 Dec-1 Jan */
    static String days(String a, String b) {
        String from = day(a), to = day(b);
        int gap = from.indexOf(' ');
        return from.equals(to) ? to : (gap > 0 && to.endsWith(from.substring(gap)) ? from.substring(0, gap) : from) + "-" + to;
    }

    /** 24 Dec, from 2026-12-24 */
    static String day(String d) {
        try {
            java.time.LocalDate x = java.time.LocalDate.parse(d.substring(0, 10));
            return x.getDayOfMonth() + " " + new String[] {"Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"}[x.getMonthValue() - 1];
        } catch (RuntimeException e) {
            return "Not known";
        }
    }

    private static String[] f(String name, String value) {
        return new String[] {name, value};
    }

    private static String[] pay(JSONObject r) {
        return f("You pay", rs(r.optDouble("price") * r.optInt("qty")));
    }

    /** The price of the first trade, like: Listed at ₹509, +19.8%. In full: Listed today at ₹509, 19.8% above the IPO price. */
    private static String listed(JSONObject r, boolean full) {
        double first = r.optDouble("listed"), price = r.optDouble("price"), gain = (first / price - 1) * 100;
        String at = (full ? "Listed today at ₹" : "Listed at ₹") + new java.text.DecimalFormat("#,##0.##", java.text.DecimalFormatSymbols.getInstance(java.util.Locale.ENGLISH)).format(first);
        if (!full) return at + (Math.abs(gain) < .05 ? "" : String.format(java.util.Locale.ENGLISH, ", %s%.1f%%", gain > 0 ? "+" : "−", Math.abs(gain)));
        return at + (Math.abs(gain) < .05 ? ", the IPO price." : String.format(java.util.Locale.ENGLISH, ", %.1f%% %s the IPO price.", Math.abs(gain), gain > 0 ? "above" : "below"));
    }

    /** What to say today. The market is [open] from 10 am on, for new listings and for bids. */
    static List<Note> today(JSONArray ipos, JSONObject mine, String today, boolean open) {
        List<Note> out = new ArrayList<>();
        JSONObject applied = part(mine, "applied"), kinds = part(mine, "kinds"), bells = part(mine, "bells");
        for (int i = 0; i < ipos.length(); i++) {
            JSONObject r = ipos.optJSONObject(i);
            if (r == null) continue;
            int id = r.optInt("id");
            String key = String.valueOf(id);
            boolean closes = today.equals(r.optString("close")), opens = today.equals(r.optString("open"));
            if (applied.has(key) || bells.has(key)) {
                String what = today.equals(r.optString("allot")) ? "allotment" : today.equals(r.optString("list")) ? "listing" : null;
                boolean priced = !r.isNull("listed");
                String name = r.optString("name");
                if ("listing".equals(what)) {
                    double made = priced ? (r.optDouble("listed") - r.optDouble("price")) * r.optInt("qty") : 0;
                    out.add((priced
                            ? new Note(id, name, listed(r, false), listed(r, true), made > 0 ? 3 : made < 0 ? 0 : -1, f("Profit on 1 lot", rs(made)), f("Listing price", rs(r.optDouble("listed"))), f("IPO price", rs(r.optDouble("price"))))
                            : new Note(id, name, "Lists today", "Lists today. " + (open ? "Trading has started." : "Trading starts at about 10 am."), level(r), f("GMP", percent(r)), f("Profit by GMP", profit(r)), f("IPO price", rs(r.optDouble("price"))))).of(r));
                } else if (what != null && (!r.optBoolean("out") || !mine.has("news"))) { // once it is out, that has its own notification
                    out.add(new Note(id, name, r.optBoolean("out") ? OUT : "Allotment today", r.optBoolean("out") ? OUT_MORE : "Allotment today. The result can come late in the evening.", level(r), f("GMP", percent(r)), f("Profit", profit(r)), f("Listing", day(r.optString("list")))).of(r));
                }
            }
            if ((!closes && !opens) || applied.has(key)) continue;
            double p = gmp(r);
            boolean good = p >= CAN && kinds.optBoolean(r.optString("type"), true);
            if (!good && !bells.has(key)) continue;
            String rated = p >= MUST ? "Must apply, " : p >= CAN ? "Can apply, " : "", day = closes ? "closes today" : "opens today";
            String text = rated.isEmpty() ? Character.toUpperCase(day.charAt(0)) + day.substring(1) : rated + day;
            String more = closes ? "Bid and approve the UPI by 5 pm." : (open ? "Bidding is open until " : "Bidding opens at 10 am, until ") + day(r.optString("close")) + ".";
            out.add(new Note(id, r.optString("name"), rated.isEmpty() && closes ? text + " at 5 pm" : text, text + ". " + more, level(r), f("GMP", percent(r)), f("Profit", profit(r)), pay(r)).of(r));
        }
        return out;
    }

    /**
     * What has come out since the last look: new IPOs, and allotments. [known] and [out] are the ids of that time, null when there was
     * none, and then nothing is new. What the app itself has shown already, or what is of a hidden kind, is left out.
     */
    static List<Note> news(JSONArray ipos, JSONObject mine, Set<String> known, Set<String> outs) {
        List<Note> out = new ArrayList<>(), fresh = new ArrayList<>();
        JSONObject kinds = mine.optJSONObject("news");
        if (kinds == null) return out; // switched off
        JSONArray told = mine.optJSONArray("told");
        String seen = told == null ? "" : told.toString();
        for (int i = 0; i < ipos.length(); i++) {
            JSONObject r = ipos.optJSONObject(i);
            if (r == null || !kinds.optBoolean(r.optString("type"), true) || !r.isNull("listed")) continue;
            int id = r.optInt("id");
            String key = String.valueOf(id), name = r.optString("name");
            if (r.optBoolean("out") && outs != null && !outs.contains(key) && !seen.contains("\"" + id + "-out\"")) {
                Note n = new Note(id, name, OUT, OUT_MORE, level(r), f("GMP", percent(r)), f("Profit", profit(r)), f("Listing", day(r.optString("list")))).of(r);
                if (!r.isNull("check")) n.place = "#/check/" + id;
                out.add(n);
            }
            if (known != null && !known.contains(key) && !r.optBoolean("out") && !seen.contains("\"" + id + "-new\""))
                fresh.add(new Note(id, name, fresh(r) + ", " + days(r.optString("open"), r.optString("close")), fresh(r) + ". You can apply " + days(r.optString("open"), r.optString("close")) + ".",
                        level(r), f("GMP", percent(r)), f("Price", rs(r.optDouble("price"))), pay(r)).of(r));
        }
        if (fresh.size() > 3) {
            List<String> names = new ArrayList<>();
            for (Note n : fresh) names.add(n.title);
            out.add(new Note(0, fresh.size() + " new IPOs", String.join(", ", names)));
        } else out.addAll(fresh);
        return out;
    }

    private static String fresh(JSONObject r) {
        return "SME".equals(r.optString("type")) ? "New SME IPO" : "New IPO";
    }

    private static JSONObject part(JSONObject from, String key) {
        JSONObject x = from.optJSONObject(key);
        return x == null ? new JSONObject() : x;
    }

    private Rules() {}
}
