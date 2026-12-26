package javax.microedition.lcdui;

/** Editable text shared by TextField and TextBox. */
final class TextModel {
	private StringBuilder text = new StringBuilder();
	private int max;
	private int constraints;

	TextModel(String text, int max, int constraints) {
		if (max <= 0) throw new IllegalArgumentException();
		this.max = max;
		setConstraints(constraints);
		set(text);
	}
	synchronized String get() { return text.toString(); }
	synchronized void set(String s) {
		if (s == null) s = "";
		if (s.length() > max) throw new IllegalArgumentException("Text is longer than " + max);
		text = new StringBuilder(s);
	}
	synchronized void typed(String s) { text = new StringBuilder(s.length() > max ? s.substring(0, max) : s); }
	synchronized void insert(String s, int pos) {
		if (text.length() + s.length() > max) throw new IllegalArgumentException();
		text.insert(Math.max(0, Math.min(pos, text.length())), s);
	}
	synchronized void delete(int offset, int length) {
		if (offset < 0 || length < 0 || offset + length > text.length()) throw new StringIndexOutOfBoundsException();
		text.delete(offset, offset + length);
	}
	synchronized int size() { return text.length(); }
	synchronized int getChars(char[] data) {
		if (data.length < text.length()) throw new ArrayIndexOutOfBoundsException();
		text.getChars(0, text.length(), data, 0);
		return text.length();
	}
	int max() { return max; }
	synchronized int max(int v) {
		if (v <= 0) throw new IllegalArgumentException();
		max = v;
		if (text.length() > v) text.setLength(v);
		return v;
	}
	int constraints() { return constraints; }
	void setConstraints(int c) {
		if ((c & TextField.CONSTRAINT_MASK) > TextField.DECIMAL) throw new IllegalArgumentException();
		constraints = c;
	}
	void describe(Json j) { j.put("text", get()).put("max", max).put("constraints", constraints); }
}
