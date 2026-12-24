package app.ipoflag;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

import java.util.ArrayList;
import java.util.List;
import org.json.JSONArray;
import org.json.JSONObject;
import org.junit.Test;

public class AnnouncedTest {
    private static final String BIG = "ipo.bigshareonline.com", KFIN = "ipostatus.kfintech.com", NOW = "2026-12-24T19:05";

    private static String ipo(int id, String name, String close, String allot, String host, boolean out) {
        return "{\"id\":" + id + ",\"name\":\"" + name + "\",\"close\":\"" + close + "\",\"allot\":\"" + allot + "\",\"out\":" + out + ",\"check\":" + (host == null ? "null" : "\"https://" + host + "/x\"") + "}";
    }

    @Test
    public void readsEveryKindOfList() throws Exception {
        assertEquals("[neptune holidays, a and b foods]", Announced.names(BIG, "<select><option value=\"\">Pick</option><option value=\"1\">ENGLISH</option></select><select><option value=\"7\">NEPTUNE HOLIDAYS LIMITED</option><option value=\"8\">A &amp; B Foods Pvt Ltd - SME IPO</option><option value=\"9\">OLD LTD RIGHTS ISSUE</option></select>").toString());
        assertEquals("[ujin pharma]", Announced.names(KFIN, "x=[{\"clientId\":\"1\",\"name\":\"UJIN PHARMA LIMITED\"},{\"clientId\":\"2\",\"name\":\"PAISALO DIGITAL LIMITED NCDS DECEMBER 2026\"}]").toString());
        assertEquals("[carlsberg india]", Announced.names("in.mpms.mufg.com", "{\"d\":\"\\u003cTable\\u003e\\u003ccompanyname\\u003eCarlsberg India Limited - IPO\\u003c/companyname\\u003e\"}").toString());
        // What Bigshare hides in its page can't be chosen there, so it isn't out
        assertEquals("[neptune holidays]", Announced.names(BIG, "<select><option value=\"7\">NEPTUNE HOLIDAYS LIMITED</option>\n<!--<option value=\"6\">SOBO FILMS LIMITED</option>\n<option value=\"5\">SHELLZ LIMITED</option>-->\n</select>").toString());
        assertEquals("[]", Announced.names(BIG, "<html>Forbidden</html>").toString());
    }

    @Test
    public void namesMeetLikeInTheCollector() {
        assertTrue(Announced.listed("Harit Industries", List.of("harit industries")));
        assertTrue(Announced.listed("Gujarat Victory", List.of("gujarat victory forgings")));
        assertTrue(Announced.listed("Mehta Hitech Industries", List.of("mehta hitech")));
        assertFalse(Announced.listed("Harit Foods", List.of("harit industries", "harit")));
        assertFalse(Announced.listed("IPO", List.of("harit industries")));
    }

    @Test
    public void asksOnlyForWhatIsDue() throws Exception {
        JSONArray all = new JSONArray("[" + String.join(",",
                ipo(1, "Neptune Holidays", "2026-12-23", "2026-12-24", BIG, false), ipo(2, "Early Bird", "2026-12-23", "2026-12-28", BIG, false),
                ipo(3, "Not Yet", "2026-12-23", "2026-12-24", BIG, false), ipo(4, "Open Today", "2026-12-24", "2026-12-28", BIG, false),
                ipo(5, "Known", "2026-12-21", "2026-12-22", KFIN, true), ipo(6, "Elsewhere", "2026-12-21", "2026-12-22", "ipo.cameoindia.com", false),
                ipo(7, "No Registrar", "2026-12-21", "2026-12-22", null, false)) + "]");
        List<String> asked = new ArrayList<>();
        JSONObject own = new JSONObject("{\"99\":\"2026-11-01T10:00\"}");
        assertTrue(Announced.find(all, own, h -> {
            asked.add(h);
            return List.of("neptune holidays", "early bird", "open today", "elsewhere");
        }, NOW));
        assertEquals("[" + BIG + "]", asked.toString()); // once, and nobody else
        assertEquals(2, own.length()); // the old one is forgotten
        Announced.put(all, own);
        assertTrue(all.getJSONObject(0).getBoolean("out"));
        assertEquals(NOW, all.getJSONObject(0).getString("outAt"));
        assertEquals("2026-12-24", all.getJSONObject(1).getString("allot")); // earlier than planned
        assertFalse(all.getJSONObject(2).getBoolean("out"));
        assertFalse(all.getJSONObject(3).getBoolean("out"));
        assertFalse(all.getJSONObject(5).getBoolean("out"));
        // Later the figures still don't know it, and only the open question is asked again. The time stays
        asked.clear();
        JSONArray again = new JSONArray("[" + ipo(1, "Neptune Holidays", "2026-12-23", "2026-12-24", BIG, false) + "]");
        assertFalse(Announced.find(again, own, h -> { asked.add(h); return null; }, "2026-12-24T19:35"));
        assertEquals("[]", asked.toString());
        Announced.put(again, own);
        assertEquals(NOW, again.getJSONObject(0).getString("outAt"));
    }

    @Test
    public void withoutAnAnswerNothingChanges() throws Exception {
        JSONArray all = new JSONArray("[" + ipo(1, "Neptune Holidays", "2026-12-23", "2026-12-24", BIG, false) + "]");
        JSONObject own = new JSONObject();
        assertFalse(Announced.find(all, own, h -> { throw new java.io.IOException("403"); }, NOW));
        assertFalse(Announced.find(all, own, h -> null, NOW));
        Announced.put(all, own);
        assertFalse(all.getJSONObject(0).getBoolean("out"));
    }
}
