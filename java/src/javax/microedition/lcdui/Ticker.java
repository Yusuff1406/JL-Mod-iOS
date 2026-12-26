package javax.microedition.lcdui;

public class Ticker {
	private String text;
	public Ticker(String text) { setString(text); }
	public String getString() { return text; }
	public void setString(String text) {
		if (text == null) throw new NullPointerException();
		this.text = text;
		Displayable d = Display.instance().getCurrent();
		if (d != null && d.getTicker() == this) d.changed();
	}
}
