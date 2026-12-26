package javax.microedition.lcdui;

import javax.microedition.lcdui.event.CanvasEvent;
import javax.microedition.lcdui.event.Event;
import javax.microedition.lcdui.event.EventQueue;
import javax.microedition.lcdui.event.RunnableEvent;
import javax.microedition.midlet.MIDlet;

public class Display {
	public static final int LIST_ELEMENT = 1;
	public static final int CHOICE_GROUP_ELEMENT = 2;
	public static final int ALERT = 3;
	public static final int COLOR_BACKGROUND = 0;
	public static final int COLOR_FOREGROUND = 1;
	public static final int COLOR_HIGHLIGHTED_BACKGROUND = 2;
	public static final int COLOR_HIGHLIGHTED_FOREGROUND = 3;
	public static final int COLOR_BORDER = 4;
	public static final int COLOR_HIGHLIGHTED_BORDER = 5;
	private static final int[] COLORS = {0xD0D0D0, 0x000080, 0x000080, 0xFFFFFF, 0xFFFFFF, 0x000080};

	private static Display instance;
	private static final EventQueue queue = new EventQueue();
	private static final Update update = new Update();

	private Displayable current;

	private Display() {}

	public static Display getDisplay(MIDlet midlet) {
		if (midlet == null) throw new NullPointerException();
		return instance();
	}

	static synchronized Display instance() {
		if (instance == null) instance = new Display();
		return instance;
	}

	/** The current screen, for vendor APIs that have no MIDlet at hand. */
	public static Displayable shown() { return instance().current; }

	public static void start() { queue.startProcessing(); }
	public static void postEvent(Event event) { queue.postEvent(event); }
	static EventQueue getEventQueue() { return queue; }

	public void setCurrent(Displayable next) {
		Displayable old = current;
		if (next == null) return; // a hint to go to the background
		if (next == old) {
			if (old instanceof Screen) requestUpdate(old);
			return;
		}
		if (next instanceof Alert) {
			Displayable back = old instanceof Alert ? ((Alert) old).next : old;
			((Alert) next).next = back;
		}
		show(next);
	}

	public void setCurrent(Alert alert, Displayable next) {
		if (alert == null || next == null) throw new NullPointerException();
		if (next instanceof Alert) throw new IllegalArgumentException();
		alert.next = next;
		show(alert);
	}

	private void show(Displayable next) {
		Displayable old = current;
		current = next;
		if (old instanceof Canvas) {
			((Canvas) old).setInvisible();
			postEvent(CanvasEvent.getInstance((Canvas) old, CanvasEvent.HIDE_NOTIFY));
		}
		requestUpdate(next);
		if (next instanceof Canvas) ((Canvas) next).becomeCurrent();
	}

	/** Called when an alert is closed by the user or by its timeout. */
	void alertClosed(Alert alert) {
		if (current == alert && alert.next != null) show(alert.next);
	}

	public Displayable getCurrent() { return current; }

	public void callSerially(Runnable r) {
		if (r != null) postEvent(RunnableEvent.getInstance(r));
	}

	public void setCurrentItem(Item item) {
		if (!(item.owner instanceof Form)) throw new IllegalStateException("Item is not owned by a Form");
		setCurrent(item.owner);
	}

	public boolean flashBacklight(int duration) { return false; }
	public boolean vibrate(int duration) {
		if (duration < 0) throw new IllegalArgumentException();
		NativeBridge.vibrate(duration);
		return true;
	}
	public int numAlphaLevels() { return 256; }
	public int numColors() { return 1 << 24; }
	public boolean isColor() { return true; }
	public int getBestImageHeight(int imageType) { return imageType == ALERT ? 48 : 16; }
	public int getBestImageWidth(int imageType) { return imageType == ALERT ? 48 : 16; }
	public int getBorderStyle(boolean highlighted) { return highlighted ? Graphics.SOLID : Graphics.DOTTED; }
	public int getColor(int specifier) { return COLORS[specifier]; }

	// ---- screen descriptions for the shell

	static void requestUpdate(Displayable d) {
		if (instance().current == d) queue.postEvent(update);
	}

	/** Several changes in a row produce one description. */
	private static class Update extends Event {
		private int queued;

		@Override
		public void process() {
			Displayable d = instance().current;
			if (d != null) NativeBridge.ui(d.description());
		}
		@Override
		public void recycle() {}
		@Override
		public void enterQueue() { queued++; }
		@Override
		public void leaveQueue() { queued--; }
		@Override
		public boolean placeableAfter(Event event) { return event != this; }
	}

	// ---- events from the shell

	/** Handles one event; false when the session must end. Runs on the input thread. */
	public static boolean dispatch(int[] e, String text) {
		Displayable d = instance().current;
		switch (e[0]) {
			case 0: case 1: case 2:
				if (d instanceof Canvas) ((Canvas) d).key(e[0], e[1]);
				break;
			case 3: case 4: case 5:
				if (d instanceof Canvas) ((Canvas) d).pointer(e[0], e[1], e[2], e[3]);
				break;
			case 10:
				if (d != null && d.id == e[1]) d.fireCommand(e[2]);
				break;
			case 18:
				if (d instanceof Alert && d.id == e[1]) ((Alert) d).dismissed();
				break;
			case 11: case 12: case 13: case 14: case 15: case 16: case 17:
				if (d instanceof Screen && d.id == e[1]) {
					final Screen s = (Screen) d;
					final int kind = e[0], a = e[2], b = e[3];
					final String t = text;
					postEvent(RunnableEvent.getInstance(new Runnable() {
						public void run() { s.input(kind, a, b, t); }
					}));
				}
				break;
			case 50:
				Canvas.setLimitFps(e[1]);
				break;
			case 32:
				return false;
		}
		return true;
	}

	/** The application went to the background or came back. */
	public static void setActive(boolean active) {
		Displayable d = instance().current;
		if (d instanceof Canvas) {
			if (active) ((Canvas) d).becomeCurrent();
			else postEvent(CanvasEvent.getInstance((Canvas) d, CanvasEvent.HIDE_NOTIFY));
		}
	}
}
