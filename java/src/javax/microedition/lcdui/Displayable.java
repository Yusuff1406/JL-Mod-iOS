package javax.microedition.lcdui;

import java.util.ArrayList;
import java.util.Collections;

import javax.microedition.lcdui.event.CommandActionEvent;

public abstract class Displayable {
	static int virtualWidth = 240;
	static int virtualHeight = 320;
	private static int lastId;

	/** Identifies the screen in messages to the application shell. */
	final int id = nextId();
	final ArrayList<Command> commands = new ArrayList<Command>();
	CommandListener listener;
	private String title;
	private Ticker ticker;
	/** Commands in the order last shown to the user: events refer to them by index. */
	Command[] shown = new Command[0];

	private static synchronized int nextId() { return ++lastId; }

	public static void setVirtualSize(int w, int h) {
		virtualWidth = w;
		virtualHeight = h;
	}
	public static int getVirtualWidth() { return virtualWidth; }
	public static int getVirtualHeight() { return virtualHeight; }

	public void setTitle(String title) {
		this.title = title;
		changed();
	}
	public String getTitle() { return title; }

	public void setTicker(Ticker ticker) {
		this.ticker = ticker;
		changed();
	}
	public Ticker getTicker() { return ticker; }

	public int getWidth() { return virtualWidth; }
	public int getHeight() { return virtualHeight; }

	public boolean isShown() {
		Display d = Display.instance();
		return d != null && d.getCurrent() == this;
	}

	public void addCommand(Command cmd) {
		if (cmd == null) throw new NullPointerException();
		synchronized (commands) {
			if (commands.contains(cmd)) return;
			commands.add(cmd);
		}
		commandsChanged();
	}

	public void removeCommand(Command cmd) {
		synchronized (commands) {
			if (!commands.remove(cmd)) return;
		}
		commandsChanged();
	}

	void commandsChanged() { changed(); }

	Command[] sortedCommands() {
		ArrayList<Command> list;
		synchronized (commands) {
			list = new ArrayList<Command>(commands);
		}
		Collections.sort(list);
		return list.toArray(new Command[list.size()]);
	}

	public void setCommandListener(CommandListener listener) { this.listener = listener; }

	public void fireCommandAction(Command c) {
		if (listener != null && c != null) Display.postEvent(CommandActionEvent.getInstance(listener, c, this));
	}

	void fireCommand(int index) {
		Command[] list = shown;
		if (index >= 0 && index < list.length) fireCommandAction(list[index]);
	}

	/** The visible part changed: describe the screen to the shell again. */
	void changed() {
		if (isShown()) Display.requestUpdate(this);
	}

	/** Adds the screen's own content to its description. */
	abstract void describe(Json j);

	String description() {
		Json j = new Json().object();
		j.put("id", id).put("title", title);
		if (ticker != null) j.put("ticker", ticker.getString());
		Command[] list = sortedCommands();
		shown = list;
		describeCommands(j, "commands", list);
		describe(j);
		return j.end().toString();
	}

	static void describeCommands(Json j, String key, Command[] list) {
		j.array(key);
		for (Command c : list) {
			j.object().put("label", c.title()).put("long", c.toString()).put("type", c.getCommandType()).end();
		}
		j.endArray();
	}

	protected void sizeChanged(int w, int h) {}
	public void doSizeChanged(int w, int h) { sizeChanged(w, h); }
}
