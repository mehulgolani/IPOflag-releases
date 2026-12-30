package app.ipoflag;

import static org.junit.Assert.assertEquals;

import org.junit.Test;

public class CloudTest {
    @Test
    public void thePrintOfAnAddress() throws Exception {
        // printf 'ipoflag owner owner@example.com' | sha256sum
        String print = "b52f556884281f7f1400e3c1c68a247150c6b6563258910a8497dc38a2114bd7";
        assertEquals(print, Cloud.printOf("owner@example.com"));
        assertEquals(print, Cloud.printOf(" Owner@Example.com "));
    }
}
