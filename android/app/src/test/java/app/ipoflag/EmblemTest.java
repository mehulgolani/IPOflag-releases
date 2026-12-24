package app.ipoflag;

import static org.junit.Assert.assertArrayEquals;

import java.util.Arrays;
import org.junit.Test;

public class EmblemTest {
    private static final int W = 200, H = 40;

    /** A white picture with black boxes: left, top, right and bottom of each. */
    private static int[] picture(int w, int h, int[]... boxes) {
        int[] px = new int[w * h];
        Arrays.fill(px, 0xFFFFFFFF);
        for (int[] b : boxes) for (int j = b[1]; j < b[3]; j++) for (int i = b[0]; i < b[2]; i++) px[j * w + i] = 0xFF102030;
        return px;
    }

    @Test
    public void showsOnlyTheSymbolOfAWideLogo() {
        assertArrayEquals(new int[] {5, 4, 37, 36}, Emblem.part(picture(W, H, new int[] {5, 4, 37, 36}, new int[] {50, 12, 190, 28}), W, H));
    }

    @Test
    public void keepsLogosThatAreOnlyWordsOrNearlySquare() {
        assertArrayEquals(new int[] {0, 0, W, H}, Emblem.part(picture(W, H, new int[] {5, 12, 190, 28}), W, H));
        assertArrayEquals(new int[] {0, 0, 50, 40}, Emblem.part(picture(50, 40, new int[] {5, 5, 20, 20}), 50, 40));
        assertArrayEquals(new int[] {0, 0, W, H}, Emblem.part(new int[W * H], W, H));
    }
}
