package javax.microedition.lcdui;

public class Command implements Comparable<Command> {
	public static final int SCREEN = 1;
	public static final int BACK = 2;
	public static final int CANCEL = 3;
	public static final int OK = 4;
	public static final int HELP = 5;
	public static final int STOP = 6;
	public static final int EXIT = 7;
	public static final int ITEM = 8;
	private static final String[] NAMES = {"", "Screen", "Back", "Cancel", "OK", "Help", "Stop", "Exit", "Item"};

	private final String shortLabel;
	private final String longLabel;
	private final int type;
	private final int priority;

	public Command(String label, int type, int priority) {
		this(label, null, type, priority);
	}

	public Command(String shortLabel, String longLabel, int type, int priority) {
		if (shortLabel == null) throw new NullPointerException();
		if (type < SCREEN || type > ITEM) throw new IllegalArgumentException();
		this.shortLabel = shortLabel;
		this.longLabel = longLabel;
		this.type = type;
		this.priority = priority;
	}

	public String getLabel() { return shortLabel; }
	public String getLongLabel() { return longLabel; }
	public int getCommandType() { return type; }
	public int getPriority() { return priority; }

	String title() {
		return shortLabel.length() > 0 ? shortLabel : NAMES[type];
	}

	@Override
	public int compareTo(Command c) {
		return type != c.type ? type - c.type : priority - c.priority;
	}

	@Override
	public String toString() {
		return longLabel == null || longLabel.length() == 0 ? title() : longLabel;
	}
}
