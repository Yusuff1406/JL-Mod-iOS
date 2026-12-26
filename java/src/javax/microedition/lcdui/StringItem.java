package javax.microedition.lcdui;

public class StringItem extends Item {
	private String text;
	private final int appearance;
	private Font font;

	public StringItem(String label, String text) { this(label, text, PLAIN); }
	public StringItem(String label, String text, int appearance) {
		if (appearance < PLAIN || appearance > BUTTON) throw new IllegalArgumentException();
		this.appearance = appearance;
		setLabel(label);
		setText(text);
	}
	public void setText(String text) { this.text = text; changed(); }
	public String getText() { return text; }
	public int getAppearanceMode() { return appearance; }
	public void setFont(Font font) { this.font = font; changed(); }
	public Font getFont() { return font == null ? Font.getDefaultFont() : font; }

	@Override
	void describe(Json j) {
		j.put("kind", "string").put("text", text).put("look", appearance);
		if (font != null) j.put("style", font.getStyle()).put("size", font.getSize());
	}
}
