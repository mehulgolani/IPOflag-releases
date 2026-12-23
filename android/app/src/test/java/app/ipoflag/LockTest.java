package app.ipoflag;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertNotEquals;
import static org.junit.Assert.assertThrows;

import java.security.GeneralSecurityException;
import org.junit.Test;

public class LockTest {
    // Made in a browser with the code of version 1.5
    private static final String WORD = "p\u00e4ssw\u00f6rd \u20b9 \u0928\u092e\u0938\u094d\u0924\u0947", SALT = "nKDpRBs38TI+Vrv1x5AV5A==", KEY = "aD3l7mBoQe+fP7AB3JmOWc4TzbFUgBne2SJk1TKp6Jo=", IV = "O1xre++tp6hHTVFA", DATA = "HR4OzC5RwrXPOyKmFDgJENtbN2SCacRvqcziLS/BS2OqRABdF90QR+yzH5Y9I4xFWoU7HpVKvJJwfH31q4Nw", TEXT = "[{\"name\":\"Jos\u00e9 \u0930\u0935\u093f\",\"pan\":\"ABCDE1234F\"}]";

    @Test
    public void opensWhatTheWebsiteLocked() throws Exception {
        String key = Lock.key(WORD, SALT);
        assertEquals(KEY, key);
        assertEquals(TEXT, Lock.open(key, IV, DATA));
    }

    @Test
    public void theSamePasswordTypedInAnotherWay() throws Exception {
        assertEquals(KEY, Lock.key(java.text.Normalizer.normalize(WORD, java.text.Normalizer.Form.NFD), SALT));
    }

    @Test
    public void onlyTheRightKeyOpensIt() throws Exception {
        String[] a = Lock.close(KEY, TEXT), b = Lock.close(KEY, TEXT);
        assertNotEquals(a[0], b[0]);
        assertEquals(TEXT, Lock.open(KEY, a[0], a[1]));
        String other = Lock.key("wrong password", SALT);
        assertThrows(GeneralSecurityException.class, () -> Lock.open(other, a[0], a[1]));
    }
}
