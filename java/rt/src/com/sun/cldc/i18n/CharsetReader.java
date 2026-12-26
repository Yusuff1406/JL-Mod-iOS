package com.sun.cldc.i18n;

import java.io.IOException;

final class CharsetReader extends StreamReader {
    private final String encoding;
    private final int[] table;
    private final byte[] bytes = new byte[8];
    private int pending = -1;

    CharsetReader(String encoding) {
        this.encoding = encoding;
        table = Charset.table(encoding);
    }

    public int read() throws IOException {
        if (pending >= 0) {
            int low = pending;
            pending = -1;
            return low;
        }
        int first = in.read();
        if (first < 0) {
            return -1;
        }
        int value = table[first];
        bytes[0] = (byte) first;
        for (int n = 1; value == -1; ) {
            int next = n < bytes.length ? in.read() : -1;
            if (next < 0) {
                return 0xFFFD;
            }
            bytes[n++] = (byte) next;
            value = Charset.decode(encoding, bytes, n);
        }
        if (value > 0xFFFF) {
            pending = 0xDC00 | (value - 0x10000 & 0x3FF);
            return 0xD800 | value - 0x10000 >> 10;
        }
        return value;
    }

    public int read(char[] output, int offset, int length) throws IOException {
        if (offset < 0 || length < 0 || offset > output.length - length) {
            throw new IndexOutOfBoundsException();
        }
        int count = 0;
        while (count < length) {
            int value = read();
            if (value < 0) {
                return count == 0 ? -1 : count;
            }
            output[offset + count++] = (char) value;
        }
        return count;
    }

    public int sizeOf(byte[] array, int offset, int length) {
        return length;
    }
}
