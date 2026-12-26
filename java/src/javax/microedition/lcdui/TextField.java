package javax.microedition.lcdui;

public class TextField extends Item {
	public static final int ANY = 0;
	public static final int EMAILADDR = 1;
	public static final int NUMERIC = 2;
	public static final int PHONENUMBER = 3;
	public static final int URL = 4;
	public static final int DECIMAL = 5;
	public static final int CONSTRAINT_MASK = 0xFFFF;
	public static final int PASSWORD = 0x10000;
	public static final int UNEDITABLE = 0x20000;
	public static final int SENSITIVE = 0x40000;
	public static final int NON_PREDICTIVE = 0x80000;
	public static final int INITIAL_CAPS_WORD = 0x100000;
	public static final int INITIAL_CAPS_SENTENCE = 0x200000;

	private final TextModel model;

	public TextField(String label, String text, int maxSize, int constraints) {
		model = new TextModel(text, maxSize, constraints);
		setLabel(label);
	}
	public String getString() { return model.get(); }
	public void setString(String s) { model.set(s); changed(); }
	public int getChars(char[] data) { return model.getChars(data); }
	public void setChars(char[] data, int offset, int length) {
		setString(data == null ? "" : new String(data, offset, length));
	}
	public void insert(String s, int pos) { model.insert(s, pos); changed(); }
	public void insert(char[] data, int offset, int length, int pos) { insert(new String(data, offset, length), pos); }
	public void delete(int offset, int length) { model.delete(offset, length); changed(); }
	public int getMaxSize() { return model.max(); }
	public int setMaxSize(int max) { int r = model.max(max); changed(); return r; }
	public int size() { return model.size(); }
	public int getCaretPosition() { return model.size(); }
	public int getConstraints() { return model.constraints(); }
	public void setConstraints(int c) { model.setConstraints(c); changed(); }
	public void setInitialInputMode(String subset) {}

	@Override
	void input(int kind, int v, String text) {
		if (kind != 14 || text == null) return;
		model.typed(text);
		postStateChanged();
	}
	@Override
	void describe(Json j) {
		j.put("kind", "text");
		model.describe(j);
	}
}
