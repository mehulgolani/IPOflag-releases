package app.ipoflag;

import java.util.ArrayList;
import java.util.List;
import org.json.JSONArray;
import org.json.JSONObject;

/** Decides which IPOs deserve a notification today. Same rating limits as site/app.js. */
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

    static List<Note> today(JSONArray ipos, JSONObject mine, String today) {
        List<Note> out = new ArrayList<>();
        JSONObject applied = part(mine, "applied"), kinds = part(mine, "kinds"), bells = part(mine, "bells");
        for (int i = 0; i < ipos.length(); i++) {
            JSONObject r = ipos.optJSONObject(i);
            if (r == null) continue;
            int id = r.optInt("id");
            String key = String.valueOf(id);
            boolean closes = today.equals(r.optString("close")), opens = today.equals(r.optString("open"));
            if ((!closes && !opens) || applied.has(key)) continue;
            double p = gmp(r);
            boolean good = p >= CAN && kinds.optBoolean(r.optString("type"), true);
            if (!good && !bells.has(key)) continue;
            String rating = p >= MUST ? "Must apply" : p >= CAN ? "Can apply" : "You asked for this reminder";
            String text = rating + (p >= 0 ? ", GMP " + (int) Math.floor(p) + "%" : "") + ". "
                    + (closes ? "Approve the UPI request by 5 pm." : "Bidding opens at 10 am.");
            out.add(new Note(id, r.optString("name") + (closes ? " closes today" : " opens today"), text));
        }
        return out;
    }

    private static JSONObject part(JSONObject from, String key) {
        JSONObject x = from.optJSONObject(key);
        return x == null ? new JSONObject() : x;
    }

    private Rules() {}
}
