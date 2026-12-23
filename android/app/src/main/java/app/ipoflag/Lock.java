package app.ipoflag;

import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.security.SecureRandom;
import java.text.Normalizer;
import java.util.Base64;
import javax.crypto.Cipher;
import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.PBEKeySpec;
import javax.crypto.spec.SecretKeySpec;

/**
 * Locks saved PANs with a password before they go into a backup: PBKDF2 with SHA-256, then AES-GCM.
 * The website did exactly the same, so backups made by version 1.5 still open. Everything goes in and out as Base64.
 */
final class Lock {
    private static final int ROUNDS = 600_000;

    static String key(String word, String salt) throws GeneralSecurityException {
        char[] w = Normalizer.normalize(word, Normalizer.Form.NFC).toCharArray();
        byte[] k = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(new PBEKeySpec(w, from(salt), ROUNDS, 256)).getEncoded();
        return to(k);
    }

    /** Returns a new iv and the locked text. */
    static String[] close(String key, String text) throws GeneralSecurityException {
        byte[] iv = new byte[12];
        new SecureRandom().nextBytes(iv);
        return new String[] {to(iv), to(aes(Cipher.ENCRYPT_MODE, key, iv, text.getBytes(StandardCharsets.UTF_8)))};
    }

    /** Throws when the key is the wrong one or the text was changed. */
    static String open(String key, String iv, String data) throws GeneralSecurityException {
        return new String(aes(Cipher.DECRYPT_MODE, key, from(iv), from(data)), StandardCharsets.UTF_8);
    }

    private static byte[] aes(int how, String key, byte[] iv, byte[] text) throws GeneralSecurityException {
        Cipher c = Cipher.getInstance("AES/GCM/NoPadding");
        c.init(how, new SecretKeySpec(from(key), "AES"), new GCMParameterSpec(128, iv));
        return c.doFinal(text);
    }

    private static byte[] from(String s) {
        return Base64.getDecoder().decode(s);
    }

    private static String to(byte[] b) {
        return Base64.getEncoder().encodeToString(b);
    }

    private Lock() {}
}
