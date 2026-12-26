package javax.microedition.lcdui;

public class Gauge extends Item {
	public static final int INDEFINITE = -1;
	public static final int CONTINUOUS_IDLE = 0;
	public static final int INCREMENTAL_IDLE = 1;
	public static final int CONTINUOUS_RUNNING = 2;
	public static final int INCREMENTAL_UPDATING = 3;

	private final boolean interactive;
	private int max, value;

	public Gauge(String label, boolean interactive, int maxValue, int initialValue) {
		this.interactive = interactive;
		setLabel(label);
		setMaxValue(maxValue);
		setValue(initialValue);
	}
	public void setMaxValue(int v) {
		if (v == 0 || v < INDEFINITE || (interactive && v < 0)) throw new IllegalArgumentException();
		max = v;
		if (v > 0 && value > v) value = v;
		changed();
	}
	public int getMaxValue() { return max; }
	public void setValue(int v) {
		if (max == INDEFINITE) {
			if (v < CONTINUOUS_IDLE || v > INCREMENTAL_UPDATING) throw new IllegalArgumentException();
			value = v;
		} else value = Math.max(0, Math.min(v, max));
		changed();
	}
	public int getValue() { return value; }
	public boolean isInteractive() { return interactive; }

	@Override
	void input(int kind, int v, String text) {
		if (kind != 15 || !interactive) return;
		value = Math.max(0, Math.min(v, max));
		postStateChanged();
	}
	@Override
	void describe(Json j) { j.put("kind", "gauge").put("max", max).put("value", value).put("interactive", interactive); }
}
