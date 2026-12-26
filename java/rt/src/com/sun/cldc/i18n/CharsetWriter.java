package com.sun.cldc.i18n;

import java.io.IOException;

final class CharsetWriter extends StreamWriter {
    private final String encoding;
    private final byte[] bytes = new byte[8];
    private int high;

    CharsetWriter(String encoding) {
        this.encoding = encoding;
    }

    public void write(int value) throws IOException {
        value &= 0xFFFF;
        if (value >= 0xD800 && value < 0xDC00) {
            high = value;
            return;
        }
        if (high != 0 && value >= 0xDC00 && value < 0xE000) {
            value = 0x10000 + ((high & 0x3FF) << 10) + (value & 0x3FF);
        }
        high = 0;
        int n = Charset.encode(encoding, value, bytes);
        if (n == 0) {
            n = Charset.encode(encoding, '?', bytes);
        }
        out.write(bytes, 0, n);
    }

    public void write(char[] input, int offset, int length) throws IOException {
        for (int end = offset + length; offset < end; offset++) {
            write(input[offset]);
        }
    }

    public int sizeOf(char[] array, int offset, int length) {
        return length;
    }
}
