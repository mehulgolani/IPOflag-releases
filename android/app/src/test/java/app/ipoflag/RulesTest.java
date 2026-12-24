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
        assertEquals("N1 closes today", got.get(0).title);
        assertEquals("Must apply, GMP 55%. Approve the UPI request by 5 pm.", got.get(0).text);
        assertEquals("Can apply, GMP 40%. Bidding opens at 10 am.", got.get(2).text);
        assertEquals("1 6", ids(Rules.today(all, new JSONObject("{\"applied\":{\"8\":1},\"kinds\":{\"SME\":false}}"), t, false)));
        assertEquals("1 2 6 8", ids(Rules.today(all, new JSONObject(), t, false)));
    }

    @Test
    public void theWordsFitTheTime() throws Exception {
        JSONObject mine = new JSONObject("{\"applied\":{\"1\":1}}");
        JSONArray opens = new JSONArray("[" + ipo(6, "Mainboard", "40", "40", "t", "z") + "]");
        assertEquals("Can apply, GMP 40%. Bidding is open.", Rules.today(opens, mine, "t", true).get(0).text);
        String lists = "[{\"id\":1,\"name\":\"A\",\"type\":\"SME\",\"allot\":\"d\",\"list\":\"e\",\"price\":425,\"listed\":%s}]";
        assertEquals("Trading starts at about 10 am.", Rules.today(new JSONArray(String.format(lists, "null")), mine, "e", false).get(0).text);
        assertEquals("Trading has started.", Rules.today(new JSONArray(String.format(lists, "null")), mine, "e", true).get(0).text);
        Rules.Note up = Rules.today(new JSONArray(String.format(lists, "509")), mine, "e", true).get(0);
        assertEquals("A listed today", up.title);
        assertEquals("Listed at ₹509, 19.8% above the IPO price.", up.text);
        assertEquals("Listed at ₹403.75, 5.0% below the IPO price.", Rules.today(new JSONArray(String.format(lists, "403.75")), mine, "e", true).get(0).text);
        assertEquals("Listed at ₹425, the IPO price.", Rules.today(new JSONArray(String.format(lists, "425")), mine, "e", true).get(0).text);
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
        assertEquals("A: allotment day", Rules.today(all, mine, "d", false).get(0).title);
        assertEquals("A lists today", Rules.today(all, mine, "e", false).get(0).title);
        assertEquals("1", ids(Rules.today(all, mine, "e", false)));
        assertEquals("B", Rules.fresh(all, mine, java.util.Collections.singleton("1")).text);
        assertEquals("2 new IPOs announced", Rules.fresh(all, mine, java.util.Collections.emptySet()).title);
        assertEquals(null, Rules.fresh(all, new JSONObject("{\"kinds\":{\"Mainboard\":false}}"), java.util.Collections.singleton("1")));
    }
}
