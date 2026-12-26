package javax.microedition.lcdui;

public class TextBox extends Screen {
	private final TextModel model;

	public TextBox(String title, String text, int maxSize, int constraints) {
		model = new TextModel(text, maxSize, constraints);
		setTitle(title);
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
	void input(int kind, int a, int b, String text) {
		if (kind == 14 && text != null) model.typed(text);
	}
	@Override
	void describe(Json j) {
		j.put("kind", "textbox");
		model.describe(j);
	}
}
