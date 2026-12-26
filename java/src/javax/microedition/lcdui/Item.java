package javax.microedition.lcdui;

import java.util.ArrayList;

import javax.microedition.lcdui.event.CommandActionEvent;

public abstract class Item {
	public static final int PLAIN = 0;
	public static final int HYPERLINK = 1;
	public static final int BUTTON = 2;
	public static final int LAYOUT_DEFAULT = 0;
	public static final int LAYOUT_LEFT = 1;
	public static final int LAYOUT_RIGHT = 2;
	public static final int LAYOUT_CENTER = 3;
	public static final int LAYOUT_TOP = 16;
	public static final int LAYOUT_BOTTOM = 32;
	public static final int LAYOUT_VCENTER = 48;
	public static final int LAYOUT_NEWLINE_BEFORE = 256;
	public static final int LAYOUT_NEWLINE_AFTER = 512;
	public static final int LAYOUT_SHRINK = 1024;
	public static final int LAYOUT_EXPAND = 2048;
	public static final int LAYOUT_VSHRINK = 4096;
	public static final int LAYOUT_VEXPAND = 8192;
	public static final int LAYOUT_2 = 16384;

	Screen owner;
	private final ArrayList<Command> commands = new ArrayList<Command>();
	private Command[] shown = new Command[0];
	private ItemCommandListener listener;
	private Command defaultCommand;
	private String label;
	private int layout;
	private int preferredWidth = -1, preferredHeight = -1;

	private void checkAlert() {
		if (owner instanceof Alert) throw new IllegalStateException("Item is owned by Alert");
	}
	void changed() {
		if (owner != null) owner.changed();
	}
	void setOwner(Screen screen) {
		if (screen != null && owner != null) throw new IllegalStateException("Item is already owned");
		owner = screen;
	}

	public void setLabel(String label) { checkAlert(); this.label = label; changed(); }
	public String getLabel() { return label; }
	public int getLayout() { return layout; }
	public void setLayout(int layout) { checkAlert(); this.layout = layout; changed(); }
	public int getMinimumWidth() { return 0; }
	public int getMinimumHeight() { return 0; }
	public int getPreferredWidth() { return preferredWidth < 0 ? 0 : preferredWidth; }
	public int getPreferredHeight() { return preferredHeight < 0 ? 0 : preferredHeight; }
	public void setPreferredSize(int w, int h) {
		if (w < -1 || h < -1) throw new IllegalArgumentException();
		checkAlert();
		preferredWidth = w;
		preferredHeight = h;
	}

	public void addCommand(Command cmd) {
		if (cmd == null) throw new NullPointerException();
		checkAlert();
		synchronized (commands) {
			if (commands.contains(cmd)) return;
			commands.add(cmd);
		}
		changed();
	}
	public void removeCommand(Command cmd) {
		synchronized (commands) {
			commands.remove(cmd);
		}
		if (defaultCommand == cmd) defaultCommand = null;
		changed();
	}
	public void setDefaultCommand(Command cmd) {
		checkAlert();
		defaultCommand = cmd;
		if (cmd != null) addCommand(cmd);
		changed();
	}
	public void setItemCommandListener(ItemCommandListener l) { checkAlert(); listener = l; changed(); }

	public void notifyStateChanged() {
		if (!(owner instanceof Form)) throw new IllegalStateException("Item is not owned by a Form");
		((Form) owner).stateChanged(this);
	}
	void postStateChanged() {
		if (owner instanceof Form) ((Form) owner).stateChanged(this);
	}

	/** Input for this item; runs on the event thread. */
	void input(int kind, int value, String text) {}

	void fireCommand(int index) {
		Command c = index < 0 ? defaultCommand : index < shown.length ? shown[index] : null;
		if (c != null && listener != null) Display.postEvent(CommandActionEvent.getInstance(listener, c, this));
	}

	final void describeTo(Json j) {
		j.object().put("label", label).put("layout", layout);
		if (preferredWidth > 0) j.put("pw", preferredWidth);
		if (preferredHeight > 0) j.put("ph", preferredHeight);
		if (listener != null) {
			Command[] list;
			synchronized (commands) {
				list = commands.toArray(new Command[commands.size()]);
			}
			shown = list;
			if (list.length > 0) Displayable.describeCommands(j, "commands", list);
			if (defaultCommand != null) j.put("default", true);
		}
		describe(j);
		j.end();
	}
	abstract void describe(Json j);
}
