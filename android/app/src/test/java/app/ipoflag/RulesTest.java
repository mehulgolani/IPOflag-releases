package app.ipoflag;

import static org.junit.Assert.assertEquals;

import java.util.List;
import org.json.JSONArray;
import org.json.JSONObject;
import org.junit.Test;

public class RulesTest {
    private static String ipo(int id, String type, String gmp, String gmp2, String open, String close) {
        return "{\"id\":" + id + ",\"name\":\"N" + id + "\",\"type\":\"" + type + "\",\"price\":100,\"gmp\":" + gmp + ",\"gmp2\":" + gmp2 + ",\"open\":\"" + open + "\",\"close\":\"" + close + "\"}";
    }

    private static String ids(List<Rules.Note> notes) {
        StringBuilder b = new StringBuilder();
        for (Rules.Note n : notes) b.append(n.id).append(' ');
        return b.toString().trim();
    }

    @Test
    public void picksTheRightIpos() throws Exception {
        String a = "2026-12-22", t = "2026-12-24", z = "2026-12-28";
        JSONArray all = new JSONArray("[" + String.join(",",
                ipo(1, "Mainboard", "60", "55", a, t), ipo(2, "SME", "30", "25", a, t), ipo(3, "Mainboard", "60", "5", a, t),
                ipo(4, "Mainboard", "60", "null", a, t), ipo(5, "Mainboard", "60", "60", a, z), ipo(6, "Mainboard", "40", "40", t, z),
                ipo(7, "Mainboard", "0", "0", a, t), ipo(8, "Mainboard", "70", "70", a, t)) + "]");
        JSONObject mine = new JSONObject("{\"applied\":{\"8\":\"x\"},\"kinds\":{\"Mainboard\":true,\"SME\":true},\"bells\":{\"7\":1}}");
        List<Rules.Note> got = Rules.today(all, mine, t, false);
        assertEquals("1 2 6 7", ids(got));
        assertEquals("N1", got.get(0).title);
        assertEquals("Must apply, closes today", got.get(0).text);
        assertEquals("Must apply, closes today. Bid and approve the UPI by 5 pm.", got.get(0).more);
        assertEquals("Can apply, opens today. Bidding opens at 10 am, until 28 Dec.", got.get(2).more);
        assertEquals("1 6", ids(Rules.today(all, new JSONObject("{\"applied\":{\"8\":1},\"kinds\":{\"SME\":false}}"), t, false)));
        assertEquals("1 2 6 8", ids(Rules.today(all, new JSONObject(), t, false)));
    }

    @Test
    public void theWordsFitTheTime() throws Exception {
        JSONObject mine = new JSONObject("{\"applied\":{\"1\":1}}");
        JSONArray opens = new JSONArray("[" + ipo(6, "Mainboard", "40", "40", "t", "2026-12-28") + "]");
        assertEquals("Can apply, opens today. Bidding is open until 28 Dec.", Rules.today(opens, mine, "t", true).get(0).more);
        String lists = "[{\"id\":1,\"name\":\"A\",\"type\":\"SME\",\"allot\":\"d\",\"list\":\"e\",\"price\":425,\"listed\":%s}]";
        assertEquals("Lists today. Trading starts at about 10 am.", Rules.today(new JSONArray(String.format(lists, "null")), mine, "e", false).get(0).more);
        assertEquals("Lists today. Trading has started.", Rules.today(new JSONArray(String.format(lists, "null")), mine, "e", true).get(0).more);
        Rules.Note up = Rules.today(new JSONArray(String.format(lists, "509")), mine, "e", true).get(0);
        assertEquals("A", up.title);
        assertEquals("Listed at ₹509, +19.8%", up.text);
        assertEquals("Listed today at ₹509, 19.8% above the IPO price.", up.more);
        assertEquals("Listed today at ₹403.75, 5.0% below the IPO price.", Rules.today(new JSONArray(String.format(lists, "403.75")), mine, "e", true).get(0).more);
        assertEquals("Listed today at ₹425, the IPO price.", Rules.today(new JSONArray(String.format(lists, "425")), mine, "e", true).get(0).more);
    }

    @Test
    public void theTimeIsTheOneThatWasPicked() {
        assertEquals("08:30", Reminder.time("{\"at\":\"08:30\"}").toString());
        for (String odd : new String[] {"{}", "", "{\"at\":\"25:00\"}", "{\"at\":7}"}) assertEquals("10:00", Reminder.time(odd).toString());
    }

    @Test
    public void allotmentListingAndNewIpos() throws Exception {
        JSONArray all = new JSONArray("[{\"id\":1,\"name\":\"A\",\"type\":\"SME\",\"allot\":\"d\",\"list\":\"e\"},{\"id\":2,\"name\":\"B\",\"type\":\"Mainboard\",\"allot\":\"d\",\"list\":\"e\"}]");
        JSONObject mine = new JSONObject("{\"applied\":{\"1\":1}}");
        assertEquals("Allotment today", Rules.today(all, mine, "d", false).get(0).text);
        assertEquals("Lists today", Rules.today(all, mine, "e", false).get(0).text);
        assertEquals("1", ids(Rules.today(all, mine, "e", false)));
        // Once the allotment is out, that is told by its own notification, unless it is switched off
        JSONArray out = new JSONArray("[{\"id\":1,\"name\":\"A\",\"type\":\"SME\",\"allot\":\"d\",\"list\":\"e\",\"out\":true}]");
        assertEquals("Allotment is out", Rules.today(out, mine, "d", false).get(0).text);
        assertEquals("", ids(Rules.today(out, new JSONObject("{\"applied\":{\"1\":1},\"news\":{}}"), "d", false)));
    }

    private static java.util.Set<String> set(String... ids) {
        return new java.util.HashSet<>(java.util.Arrays.asList(ids));
    }

    private static List<String> titles(List<Rules.Note> notes) {
        List<String> t = new java.util.ArrayList<>();
        for (Rules.Note n : notes) t.add(n.title + ": " + n.text);
        return t;
    }

    @Test
    public void newIposAndAllotments() throws Exception {
        String one = "{\"id\":%d,\"name\":\"N%d\",\"type\":\"%s\",\"open\":\"2026-12-28\",\"close\":\"2026-12-30\",\"list\":\"2027-01-04\",\"price\":63,\"qty\":4000,\"gmp\":null,\"gmp2\":null,\"check\":%s,\"out\":%s,\"logo\":\"logos/1.png\"}";
        JSONArray all = new JSONArray("[" + String.format(one, 1, 1, "SME", "null", "false") + "," + String.format(one, 2, 2, "Mainboard", "\"https://r\"", "true") + "," + String.format(one, 3, 3, "Mainboard", "null", "true") + "]");
        JSONObject on = new JSONObject("{\"news\":{},\"told\":[]}");
        List<Rules.Note> got = Rules.news(all, on, set("2", "3"), set());
        assertEquals(List.of("N2: Allotment is out", "N3: Allotment is out", "N1: New SME IPO, 28-30 Dec"), titles(got));
        assertEquals("New SME IPO. You can apply 28-30 Dec.", got.get(2).more);
        assertEquals("₹2,52,000", got.get(2).facts[2][1]);
        assertEquals("Not known", got.get(2).facts[0][1]);
        assertEquals("#/ipo/1", got.get(2).place);
        assertEquals("#/check/2", got.get(0).place);
        assertEquals("#/ipo/3", got.get(1).place); // this registrar can't be asked
        assertEquals("logos/1.png", got.get(0).logo);
        // Nothing changed, the first look, switched off, a hidden kind, and what the app has shown already
        assertEquals(0, Rules.news(all, on, set("1", "2", "3"), set("2", "3")).size());
        assertEquals(0, Rules.news(all, on, null, null).size());
        assertEquals(0, Rules.news(all, new JSONObject("{}"), set(), set()).size());
        assertEquals(List.of("N1: New SME IPO, 28-30 Dec"), titles(Rules.news(all, new JSONObject("{\"news\":{\"Mainboard\":false}}"), set("2"), set())));
        assertEquals(List.of("N3: Allotment is out"), titles(Rules.news(all, new JSONObject("{\"news\":{},\"told\":[\"1-new\",\"2-out\"]}"), set("2"), set())));
        // Many at once come as one
        StringBuilder many = new StringBuilder("[");
        for (int i = 1; i < 6; i++) many.append(i > 1 ? "," : "").append(String.format(one, i, i, "SME", "null", "false"));
        got = Rules.news(new JSONArray(many + "]"), on, set("9"), set());
        assertEquals("5 new IPOs", got.get(0).title);
        assertEquals("N1, N2, N3, N4, N5", got.get(0).text);
    }

    @Test
    public void theNumbersAreThoseOfTheApp() throws Exception {
        JSONObject r = new JSONObject("{\"price\":142,\"qty\":105,\"gmp\":5,\"gmp2\":15}");
        assertEquals(1, Rules.level(r));
        JSONArray all = new JSONArray("[{\"id\":7,\"name\":\"S\",\"type\":\"Mainboard\",\"open\":\"a\",\"close\":\"t\",\"price\":142,\"qty\":105,\"gmp\":5,\"gmp2\":15}]");
        Rules.Note n = Rules.today(all, new JSONObject("{\"bells\":{\"7\":1}}"), "t", false).get(0);
        assertEquals("GMP 3%, Profit ₹525, You pay ₹14,910", n.facts[0][0] + " " + n.facts[0][1] + ", " + n.facts[1][0] + " " + n.facts[1][1] + ", " + n.facts[2][0] + " " + n.facts[2][1]);
        assertEquals("Closes today at 5 pm", n.text);
        assertEquals("₹1,23,45,678", Rules.rs(12345678));
        assertEquals("₹63.50", Rules.rs(63.5));
        assertEquals("−₹210", Rules.rs(-210));
        assertEquals("₹0", Rules.rs(0));
    }

    @Test
    public void writesTheDaysToApplyShort() {
        assertEquals("28-30 Dec", Rules.days("2026-12-28", "2026-12-30"));
        assertEquals("30 Dec-1 Jan", Rules.days("2026-12-30", "2027-01-01"));
        assertEquals("28 Dec", Rules.days("2026-12-28", "2026-12-28"));
    }
}
