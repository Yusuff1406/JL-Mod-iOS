package com.sun.cldc.i18n;

/** Every encoding iconv knows, one character at a time. */
public final class Charset {
    private static String lastName;
    private static int[] lastTable;

    private Charset() {
    }

    /** @return code point, -1 when more bytes are needed, -2 when the encoding is unknown */
    static native int decode(String encoding, byte[] data, int length);

    /** @return number of bytes written to out, 0 when the character has no representation */
    static native int encode(String encoding, int codePoint, byte[] out);

    static boolean isSupported(String encoding) {
        return decode(encoding, new byte[1], 1) != -2;
    }

    /** What each first byte means on its own; games decode long texts, so this is kept. */
    static synchronized int[] table(String encoding) {
        if (!encoding.equals(lastName)) {
            int[] table = new int[256];
            byte[] one = new byte[1];
            for (int i = 0; i < 256; i++) {
                one[0] = (byte) i;
                table[i] = decode(encoding, one, 1);
            }
            lastTable = table;
            lastName = encoding;
        }
        return lastTable;
    }
}
