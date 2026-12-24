package app.ipoflag;

import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import org.json.JSONArray;
import org.json.JSONObject;

/** Decides which IPOs deserve a notification today. Same rating limits as lib/core/ipo.dart. */
final class Rules {
    static final double MUST = 50, CAN = 20;

    static final class Note {
        final int id;
        final String title, text;

        Note(int id, String title, String text) {
            this.id = id;
            this.title = title;
            this.text = text;
        }
    }

    /** The lower GMP of the two sites as a percentage, or -1 when only one site has it. */
    static double gmp(JSONObject r) {
        if (r.isNull("gmp") || r.isNull("gmp2")) return -1;
        return Math.min(r.optDouble("gmp"), r.optDouble("gmp2")) / r.optDouble("price") * 100;
    }

    /** The price of the first trade, like: Listed at ₹509, 19.8% above the IPO price. */
    private static String listed(JSONObject r) {
        double first = r.optDouble("listed"), price = r.optDouble("price"), gain = (first / price - 1) * 100;
        String at = "Listed at ₹" + new java.text.DecimalFormat("#,##0.##", java.text.DecimalFormatSymbols.getInstance(java.util.Locale.ENGLISH)).format(first);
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
                if (what != null) out.add(new Note(id, r.optString("name") + (!what.equals("listing") ? ": allotment day" : priced ? " listed today" : " lists today"),
                        what.equals("listing") ? priced ? listed(r) : open ? "Trading has started." : "Trading starts at about 10 am." : "The result is expected today. It can come late in the evening."));
            }
            if ((!closes && !opens) || applied.has(key)) continue;
            double p = gmp(r);
            boolean good = p >= CAN && kinds.optBoolean(r.optString("type"), true);
            if (!good && !bells.has(key)) continue;
            String rating = p >= MUST ? "Must apply" : p >= CAN ? "Can apply" : "You asked for this reminder";
            String text = rating + (p >= 0 ? ", GMP " + (int) Math.floor(p) + "%" : "") + ". "
                    + (closes ? "Approve the UPI request by 5 pm." : open ? "Bidding is open." : "Bidding opens at 10 am.");
            out.add(new Note(id, r.optString("name") + (closes ? " closes today" : " opens today"), text));
        }
        return out;
    }

    /** IPOs that were not there at the last check, or null when there are none. */
    static Note fresh(JSONArray ipos, JSONObject mine, Set<String> known) {
        JSONObject kinds = part(mine, "kinds");
        List<String> names = new ArrayList<>();
        int id = 0;
        for (int i = 0; i < ipos.length(); i++) {
            JSONObject r = ipos.optJSONObject(i);
            if (r == null || known.contains(String.valueOf(r.optInt("id"))) || !kinds.optBoolean(r.optString("type"), true)) continue;
            names.add(r.optString("name"));
            id = r.optInt("id");
        }
        if (names.isEmpty()) return null;
        return new Note(names.size() == 1 ? id : 0, names.size() == 1 ? "New IPO announced" : names.size() + " new IPOs announced", String.join(", ", names));
    }

    private static JSONObject part(JSONObject from, String key) {
        JSONObject x = from.optJSONObject(key);
        return x == null ? new JSONObject() : x;
    }

    private Rules() {}
}
