package javax.microedition.lcdui;

public class Alert extends Screen {
	public static final int FOREVER = -2;
	public static final Command DISMISS_COMMAND = new Command("", Command.OK, 0);

	private String text;
	private Image image;
	private AlertType type;
	private int timeout = 2000;
	private Gauge indicator;
	Displayable next;

	public Alert(String title) { this(title, null, null, null); }
	public Alert(String title, String text, Image image, AlertType type) {
		setTitle(title);
		this.text = text;
		this.image = image;
		this.type = type;
	}
	public int getDefaultTimeout() { return 2000; }
	public int getTimeout() { return modal() ? FOREVER : timeout; }
	public void setTimeout(int time) {
		if (time <= 0 && time != FOREVER) throw new IllegalArgumentException();
		timeout = time;
		changed();
	}
	private boolean modal() {
		synchronized (commands) {
			return timeout == FOREVER || commands.size() > 1;
		}
	}
	public AlertType getType() { return type; }
	public void setType(AlertType type) { this.type = type; }
	public String getString() { return text; }
	public void setString(String s) { text = s; changed(); }
	public Image getImage() { return image; }
	public void setImage(Image img) { image = img; changed(); }
	public Gauge getIndicator() { return indicator; }
	public void setIndicator(Gauge g) {
		if (g != null) {
			if (g.isInteractive() || g.getLabel() != null) throw new IllegalArgumentException();
			g.setOwner(this);
		}
		if (indicator != null) indicator.setOwner(null);
		indicator = g;
		changed();
	}

	@Override
	public void addCommand(Command c) { if (c != DISMISS_COMMAND) super.addCommand(c); }
	@Override
	public void removeCommand(Command c) { if (c != DISMISS_COMMAND) super.removeCommand(c); }

	@Override
	public void setCommandListener(CommandListener l) { listener = l; }

	/** A press on a command: without a listener of its own the alert just goes away. */
	@Override
	public void fireCommandAction(Command c) {
		if (listener == null) Display.instance().alertClosed(this);
		else super.fireCommandAction(c);
	}

	void dismissed() {
		Command[] list = sortedCommands();
		fireCommandAction(list.length > 0 ? list[0] : DISMISS_COMMAND);
	}

	@Override
	void input(int kind, int a, int b, String text) {}

	@Override
	void describe(Json j) {
		j.put("kind", "alert").put("text", text).put("timeout", getTimeout()).put("alert", type == null ? 0 : type.number());
		if (image != null) j.put("image", image.handle);
		if (indicator != null) {
			j.put("max", indicator.getMaxValue()).put("value", indicator.getValue());
		}
	}
}
