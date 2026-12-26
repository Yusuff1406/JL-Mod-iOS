package javax.microedition.lcdui;

public class Spacer extends Item {
	private int width, height;

	public Spacer(int minWidth, int minHeight) { setMinimumSize(minWidth, minHeight); }
	public void setMinimumSize(int w, int h) {
		if (w < 0 || h < 0) throw new IllegalArgumentException();
		width = w;
		height = h;
		changed();
	}
	@Override
	public int getMinimumWidth() { return width; }
	@Override
	public int getMinimumHeight() { return height; }
	@Override
	public void setLabel(String label) { throw new IllegalStateException(); }
	@Override
	public void addCommand(Command cmd) { throw new IllegalStateException(); }
	@Override
	public void setDefaultCommand(Command cmd) { throw new IllegalStateException(); }
	@Override
	void describe(Json j) { j.put("kind", "spacer").put("w", width).put("h", height); }
}
