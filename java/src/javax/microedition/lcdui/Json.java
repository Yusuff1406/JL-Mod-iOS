package javax.microedition.lcdui;

/** Minimal JSON writer. */
final class Json {
	private final StringBuilder b = new StringBuilder(256);
	private boolean comma;

	private void sep() {
		if (comma) b.append(',');
		comma = true;
	}
	private Json key(String key) {
		sep();
		quote(key);
		b.append(':');
		return this;
	}
	Json object() { sep(); b.append('{'); comma = false; return this; }
	Json end() { b.append('}'); comma = true; return this; }
	Json array(String key) { key(key); b.append('['); comma = false; return this; }
	Json endArray() { b.append(']'); comma = true; return this; }
	Json put(String key, String v) {
		if (v == null) return this;
		key(key);
		quote(v);
		return this;
	}
	Json put(String key, long v) { key(key); b.append(v); return this; }
	Json put(String key, boolean v) { key(key); b.append(v ? "true" : "false"); return this; }

	private void quote(String s) {
		b.append('"');
		for (int i = 0, n = s.length(); i < n; i++) {
			char c = s.charAt(i);
			boolean lone = c >= 0xD800 && c < 0xE000;
			if (lone && c < 0xDC00 && i + 1 < n && (s.charAt(i + 1) & 0xFC00) == 0xDC00) {
				hex(c);
				hex(s.charAt(++i));
			} else if (lone) b.append('?');
			else if (c == '"' || c == '\\') b.append('\\').append(c);
			else if (c == '\n') b.append("\\n");
			else if (c < 32) hex(c);
			else b.append(c);
		}
		b.append('"');
	}
	private void hex(char c) {
		b.append("\\u");
		for (int k = 12; k >= 0; k -= 4) b.append("0123456789abcdef".charAt(c >> k & 15));
	}
	@Override
	public String toString() { return b.toString(); }
}
