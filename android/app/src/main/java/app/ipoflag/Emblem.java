package app.ipoflag;

/** Wide logos are unreadable in a small square, so of those only the symbol at the left end is shown. The same rule as in the app
 * (symbol in lib/app/logos.dart). */
final class Emblem {
    /** The part of a picture to show: left, top, right and bottom. The pixels are Android's, 0xAARRGGBB. */
    static int[] part(int[] px, int w, int h) {
        int[] whole = {0, 0, w, h};
        if (w < h * 1.5) return whole;
        int a = 0;
        while (a < w && !column(px, w, h, a)) a++;
        // The symbol ends at the first gap that is wide enough
        int b = a, gap = 0;
        double wide = Math.max(2, h * .04);
        for (int i = a; i < w && gap < wide; i++) {
            if (column(px, w, h, i)) {
                b = i;
                gap = 0;
            } else gap++;
        }
        int t = h, u = 0;
        for (int j = 0; j < h; j++) {
            for (int i = a; i <= b && i < w; i++) {
                if (!ink(px[j * w + i])) continue;
                t = Math.min(t, j);
                u = j;
                break;
            }
        }
        int cw = b - a + 1, ch = u - t + 1;
        return cw > ch * .6 && cw < ch * 1.8 && ch > h * .35 ? new int[] {a, t, b + 1, u + 1} : whole;
    }

    private static boolean column(int[] px, int w, int h, int i) {
        for (int j = 0; j < h; j++) if (ink(px[j * w + i])) return true;
        return false;
    }

    private static boolean ink(int p) {
        return (p >>> 24) > 40 && ((p >> 16 & 255) < 225 || (p >> 8 & 255) < 225 || (p & 255) < 225);
    }

    private Emblem() {}
}
