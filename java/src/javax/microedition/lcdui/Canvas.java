package javax.microedition.lcdui;

import javax.microedition.lcdui.event.CanvasEvent;
import javax.microedition.lcdui.event.Event;
import javax.microedition.lcdui.keyboard.KeyMapper;

/**
 * Follows JL-Mod: paint() draws into a shared buffer, the result is copied to this canvas'
 * own screen image, and that image is presented. GameCanvas writes to the screen image directly.
 */
public abstract class Canvas extends Displayable {
	public static final int KEY_POUND = 35;
	public static final int KEY_STAR = 42;
	public static final int KEY_NUM0 = 48;
	public static final int KEY_NUM1 = 49;
	public static final int KEY_NUM2 = 50;
	public static final int KEY_NUM3 = 51;
	public static final int KEY_NUM4 = 52;
	public static final int KEY_NUM5 = 53;
	public static final int KEY_NUM6 = 54;
	public static final int KEY_NUM7 = 55;
	public static final int KEY_NUM8 = 56;
	public static final int KEY_NUM9 = 57;
	public static final int KEY_UP = -1;
	public static final int KEY_DOWN = -2;
	public static final int KEY_LEFT = -3;
	public static final int KEY_RIGHT = -4;
	public static final int KEY_FIRE = -5;
	public static final int KEY_SOFT_LEFT = -6;
	public static final int KEY_SOFT_RIGHT = -7;
	public static final int KEY_CLEAR = -8;
	public static final int KEY_SEND = -10;
	public static final int KEY_END = -11;
	public static final int UP = 1;
	public static final int LEFT = 2;
	public static final int RIGHT = 5;
	public static final int DOWN = 6;
	public static final int FIRE = 8;
	public static final int GAME_A = 9;
	public static final int GAME_B = 10;
	public static final int GAME_C = 11;
	public static final int GAME_D = 12;

	private static int fpsLimit;
	private static boolean touchInput = true;
	private static boolean forceFullscreen;
	private static String menuLabel = "Menu";
	private static Image offscreen;

	protected int width, height;
	protected int maxHeight;
	private final Object bufferLock = new Object();
	private final PaintEvent paintEvent = new PaintEvent();
	private Image screen;
	private boolean fullscreen;
	private boolean visible;
	private boolean sizeReported;
	private boolean skipLeftSoft, skipRightSoft;
	private int softPointer = -1;
	private long lastFrameTime;
	private Thread painter; // the thread inside paint(), if any

	protected Canvas() {
		this(forceFullscreen);
	}

	protected Canvas(boolean fullscreen) {
		this.fullscreen = fullscreen || forceFullscreen;
		updateSize();
	}

	public static void applySettings(int fps, boolean touch, boolean fullscreen, String menu) {
		fpsLimit = fps;
		touchInput = touch;
		forceFullscreen = fullscreen;
		if (menu != null) menuLabel = menu;
	}
	public static void setLimitFps(int fps) { fpsLimit = fps; }

	private static Font barFont() { return Font.getFont(Font.FACE_SYSTEM, Font.STYLE_PLAIN, Font.SIZE_SMALL); }

	private void updateSize() {
		width = virtualWidth;
		maxHeight = virtualHeight;
		height = fullscreen ? maxHeight : Math.max(maxHeight - barFont().getHeight() - 2, maxHeight / 2);
		synchronized (bufferLock) {
			if (screen == null) screen = Image.createImage(width, maxHeight, 0xFF000000);
		}
	}

	public void setFullScreenMode(boolean flag) {
		if (forceFullscreen) flag = true;
		if (fullscreen == flag) return;
		fullscreen = flag;
		updateSize();
		if (!visible) return;
		Display.postEvent(CanvasEvent.getInstance(this, CanvasEvent.SIZE_CHANGED, width, height));
		drawSoftBar();
		repaintInternal();
		changed();
	}

	@Override
	public int getWidth() { return width; }
	@Override
	public int getHeight() { return height; }
	@Override
	public boolean isShown() { return visible; }

	void setInvisible() { visible = false; }

	void becomeCurrent() {
		visible = true;
		Display.postEvent(CanvasEvent.getInstance(this, CanvasEvent.SHOW_NOTIFY));
		if (!sizeReported) {
			sizeReported = true;
			Display.postEvent(CanvasEvent.getInstance(this, CanvasEvent.SIZE_CHANGED, width, height));
		}
		drawSoftBar();
		repaintInternal();
	}

	public void doShowNotify() {
		if (Display.instance().getCurrent() != this) return; // replaced meanwhile
		visible = true;
		showNotify();
	}
	public void doHideNotify() {
		hideNotify();
		if (Display.instance().getCurrent() != this) visible = false;
	}

	// ---- painting

	protected abstract void paint(Graphics g);

	public final void repaint() { repaint(0, 0, width, height); }

	public final void repaint(int x, int y, int w, int h) {
		limitFps();
		if (paintEvent.invalidate(x, y, x + w, y + h)) Display.postEvent(paintEvent);
	}

	private void repaintInternal() {
		paintEvent.invalidate(0, 0, width, height);
		Display.postEvent(paintEvent);
	}

	public final void serviceRepaints() { Display.getEventQueue().serviceRepaints(paintEvent); }

	private void present() {
		if (Display.instance().getCurrent() == this) NativeBridge.present(screen.handle, width, maxHeight);
	}

	private void limitFps() {
		if (fpsLimit <= 0) return;
		try {
			long millis = 1000 / fpsLimit - (System.currentTimeMillis() - lastFrameTime);
			if (millis > 0) Thread.sleep(millis);
		} catch (InterruptedException e) {
			Thread.currentThread().interrupt();
		}
		lastFrameTime = System.currentTimeMillis();
	}

	/** GameCanvas: part of its own buffer goes to the screen. */
	protected void flushBuffer(Image image, int x, int y, int w, int h) {
		limitFps();
		if (w <= 0 || h <= 0 || x + w < 0 || y + h < 0 || x >= width || y >= height) return;
		synchronized (bufferLock) {
			if (painter == Thread.currentThread()) {
				offscreen.getSingleGraphics().flush(image, x, y, w, h);
				return;
			}
			Graphics g = screen.getSingleGraphics();
			g.reset(0, 0, width, height);
			g.flush(image, x, y, w, h);
			present();
		}
	}

	/** Siemens ExtendedImage. */
	public void flushBuffer(Image image, int x, int y) {
		limitFps();
		synchronized (bufferLock) {
			Graphics g = screen.getSingleGraphics();
			g.reset(0, 0, width, height);
			g.drawImage(image, x, y, 0);
			present();
		}
	}

	private class PaintEvent extends Event {
		private int l, t, r, b;
		private boolean pending;

		/** Extends the dirty area; true if an event has to be queued. */
		boolean invalidate(int x0, int y0, int x1, int y1) {
			synchronized (bufferLock) {
				if (l >= r || t >= b) {
					l = x0; t = y0; r = x1; b = y1;
				} else {
					l = Math.min(l, x0); t = Math.min(t, y0); r = Math.max(r, x1); b = Math.max(b, y1);
				}
				l = Math.max(l, 0); t = Math.max(t, 0); r = Math.min(r, width); b = Math.min(b, height);
				if (l >= r || t >= b || pending) return false;
				pending = true;
				return true;
			}
		}

		@Override
		public synchronized void process() {
			int x0, y0, x1, y1;
			synchronized (bufferLock) {
				pending = false;
				if (!visible) return;
				x0 = l; y0 = t; x1 = r; y1 = b;
				l = t = r = b = 0;
			}
			if (x0 >= x1 || y0 >= y1) return;
			if (offscreen == null || offscreen.getWidth() != width || offscreen.getHeight() != maxHeight) {
				offscreen = Image.createImage(width, maxHeight, 0xFF000000);
			}
			Graphics g = offscreen.getSingleGraphics();
			g.reset(x0, y0, x1, y1);
			painter = Thread.currentThread();
			try {
				paint(g);
			} catch (Throwable e) {
				System.out.println("[Canvas] error in paint()");
				e.printStackTrace();
			}
			painter = null;
			synchronized (bufferLock) {
				Graphics s = screen.getSingleGraphics();
				s.reset(0, 0, width, height);
				s.flush(offscreen, 0, 0, width, height);
				present();
			}
		}

		@Override
		public void recycle() {}
		@Override
		public void enterQueue() {}
		@Override
		public void leaveQueue() {}
		@Override
		public boolean placeableAfter(Event event) { return event != this; }
	}

	// ---- soft key bar at the bottom of a canvas that is not full screen

	private void drawSoftBar() {
		if (fullscreen || screen == null) return;
		Command[] list = sortedCommands();
		synchronized (bufferLock) {
			Graphics g = screen.getSingleGraphics();
			g.reset(0, height, width, maxHeight);
			g.setColor(0x202124);
			g.fillRect(0, height, width, maxHeight - height);
			g.setColor(0xE8EAED);
			g.setFont(barFont());
			if (list.length > 0) g.drawString(list[0].title(), 3, height + 1, Graphics.LEFT | Graphics.TOP);
			if (list.length > 1) {
				g.drawString(list.length == 2 ? list[1].title() : menuLabel, width - 3, height + 1, Graphics.RIGHT | Graphics.TOP);
			}
			if (visible) present();
		}
	}

	@Override
	void commandsChanged() {
		drawSoftBar();
		changed();
	}

	private void showMenu(int skip) {
		Command[] list = sortedCommands();
		shown = list;
		Json j = new Json().object().put("id", id).put("kind", "menu").put("skip", skip);
		describeCommands(j, "commands", list);
		NativeBridge.ui(j.end().toString());
	}

	private boolean fireLeftSoft() {
		Command[] list = sortedCommands();
		if (list.length == 0) return false;
		if (fullscreen) {
			if (list.length == 1 || listener == null) return false;
			showMenu(0);
			return true;
		}
		fireCommandAction(list[0]);
		return true;
	}

	private boolean fireRightSoft() {
		Command[] list = sortedCommands();
		if (list.length == 0 || (fullscreen && listener == null)) return false;
		if (fullscreen || list.length > 2) {
			showMenu(fullscreen ? 0 : 1);
			return true;
		}
		if (list.length == 1) return false;
		fireCommandAction(list[1]);
		return true;
	}

	@Override
	void describe(Json j) {
		j.put("kind", "canvas").put("fullscreen", fullscreen).put("w", width).put("h", maxHeight);
	}

	// ---- input

	void key(int type, int keyCode) {
		if (keyCode == KEY_SOFT_LEFT || keyCode == KEY_SOFT_RIGHT) {
			boolean left = keyCode == KEY_SOFT_LEFT;
			if (type == CanvasEvent.KEY_PRESSED) {
				if (left ? fireLeftSoft() : fireRightSoft()) {
					if (left) skipLeftSoft = true; else skipRightSoft = true;
					return;
				}
			} else if (left ? skipLeftSoft : skipRightSoft) {
				if (type == CanvasEvent.KEY_RELEASED) {
					if (left) skipLeftSoft = false; else skipRightSoft = false;
				}
				return;
			}
		}
		if (type == CanvasEvent.KEY_PRESSED) postKeyPressed(keyCode);
		else if (type == CanvasEvent.KEY_REPEATED) postKeyRepeated(keyCode);
		else postKeyReleased(keyCode);
	}

	public void postKeyPressed(int keyCode) {
		Display.postEvent(CanvasEvent.getInstance(this, CanvasEvent.KEY_PRESSED, KeyMapper.convertKeyCode(keyCode)));
	}
	public void postKeyReleased(int keyCode) {
		Display.postEvent(CanvasEvent.getInstance(this, CanvasEvent.KEY_RELEASED, KeyMapper.convertKeyCode(keyCode)));
	}
	public void postKeyRepeated(int keyCode) {
		Display.postEvent(CanvasEvent.getInstance(this, CanvasEvent.KEY_REPEATED, KeyMapper.convertKeyCode(keyCode)));
	}

	void pointer(int type, int pointer, int x, int y) {
		if (type == CanvasEvent.POINTER_PRESSED && y >= height && !fullscreen) {
			softPointer = pointer;
			if (x < width / 2) fireLeftSoft(); else fireRightSoft();
			return;
		}
		if (pointer == softPointer) {
			if (type == CanvasEvent.POINTER_RELEASED) softPointer = -1;
			return;
		}
		if (touchInput) Display.postEvent(CanvasEvent.getInstance(this, type, pointer, x, y));
	}

	public int getKeyCode(int gameAction) {
		int res = KeyMapper.getKeyCode(gameAction);
		if (res == Integer.MAX_VALUE) throw new IllegalArgumentException("unknown game action " + gameAction);
		return res;
	}
	public int getGameAction(int keyCode) { return KeyMapper.getGameAction(keyCode); }
	public String getKeyName(int keyCode) {
		String res = KeyMapper.getKeyName(keyCode);
		if (res == null) throw new IllegalArgumentException("unknown keycode " + keyCode);
		return res;
	}

	public boolean hasPointerEvents() { return touchInput; }
	public boolean hasPointerMotionEvents() { return touchInput; }
	public boolean hasRepeatEvents() { return true; }
	public boolean isDoubleBuffered() { return true; }

	protected void showNotify() {}
	protected void hideNotify() {}
	protected void keyPressed(int keyCode) {}
	protected void keyRepeated(int keyCode) {}
	protected void keyReleased(int keyCode) {}
	protected void pointerPressed(int x, int y) {}
	protected void pointerDragged(int x, int y) {}
	protected void pointerReleased(int x, int y) {}

	public void pointerPressed(int pointer, float x, float y) { if (pointer == 0) pointerPressed((int) x, (int) y); }
	public void pointerDragged(int pointer, float x, float y) { if (pointer == 0) pointerDragged((int) x, (int) y); }
	public void pointerReleased(int pointer, float x, float y) { if (pointer == 0) pointerReleased((int) x, (int) y); }
	public void doKeyPressed(int keyCode) { keyPressed(keyCode); }
	public void doKeyRepeated(int keyCode) { keyRepeated(keyCode); }
	public void doKeyReleased(int keyCode) { keyReleased(keyCode); }
}
