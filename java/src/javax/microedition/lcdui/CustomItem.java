package javax.microedition.lcdui;

/** Painted into an image that the shell shows; touches come back in item coordinates. */
public abstract class CustomItem extends Item {
	protected static final int NONE = 0;
	protected static final int TRAVERSE_HORIZONTAL = 1;
	protected static final int TRAVERSE_VERTICAL = 2;
	protected static final int KEY_PRESS = 4;
	protected static final int KEY_RELEASE = 8;
	protected static final int KEY_REPEAT = 16;
	protected static final int POINTER_PRESS = 32;
	protected static final int POINTER_RELEASE = 64;
	protected static final int POINTER_DRAG = 128;

	private Image snapshot;
	private int width, height;

	protected CustomItem(String label) { setLabel(label); }

	public int getGameAction(int keyCode) {
		return javax.microedition.lcdui.keyboard.KeyMapper.getGameAction(keyCode);
	}
	protected final int getInteractionModes() { return POINTER_PRESS | POINTER_RELEASE | POINTER_DRAG; }
	protected abstract int getMinContentWidth();
	protected abstract int getMinContentHeight();
	protected abstract int getPrefContentWidth(int height);
	protected abstract int getPrefContentHeight(int width);
	protected abstract void paint(Graphics g, int w, int h);
	protected void sizeChanged(int w, int h) {}
	protected final void invalidate() { width = 0; repaint(); }
	protected final void repaint() { snapshot = null; changed(); }
	protected final void repaint(int x, int y, int w, int h) { repaint(); }
	protected boolean traverse(int dir, int viewportWidth, int viewportHeight, int[] visRect) { return false; }
	protected void traverseOut() {}
	protected void showNotify() {}
	protected void hideNotify() {}
	protected void keyPressed(int keyCode) {}
	protected void keyRepeated(int keyCode) {}
	protected void keyReleased(int keyCode) {}
	protected void pointerPressed(int x, int y) {}
	protected void pointerDragged(int x, int y) {}
	protected void pointerReleased(int x, int y) {}

	@Override
	void input(int kind, int v, String text) {
		int x = v >> 16, y = (short) v;
		if (kind == 170) pointerPressed(x, y);
		else if (kind == 171) pointerDragged(x, y);
		else if (kind == 172) pointerReleased(x, y);
	}

	@Override
	void describe(Json j) {
		int w = Math.max(1, Math.max(getMinContentWidth(), Math.min(getPrefContentWidth(-1), Displayable.getVirtualWidth())));
		int h = Math.max(1, Math.max(getMinContentHeight(), getPrefContentHeight(w)));
		if (w != width || h != height) {
			width = w;
			height = h;
			snapshot = null;
			sizeChanged(w, h);
		}
		if (snapshot == null) {
			Image img = Image.createImage(w, h, 0);
			try {
				paint(img.getGraphics(), w, h);
			} catch (RuntimeException e) {
				e.printStackTrace();
			}
			snapshot = img;
		}
		j.put("kind", "custom").put("image", snapshot.handle).put("w", w).put("h", h);
	}
}
