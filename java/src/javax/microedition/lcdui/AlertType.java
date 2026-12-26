package javax.microedition.lcdui;

import javax.microedition.media.Manager;

public class AlertType {
	public static final AlertType INFO = new AlertType(1);
	public static final AlertType WARNING = new AlertType(2);
	public static final AlertType ERROR = new AlertType(3);
	public static final AlertType ALARM = new AlertType(4);
	public static final AlertType CONFIRMATION = new AlertType(5);

	private static final int[] NOTES = {0, 76, 69, 57, 84, 79};
	private final int number;

	protected AlertType() { this(0); }
	private AlertType(int number) { this.number = number; }
	int number() { return number; }

	public boolean playSound(Display display) {
		if (display == null) throw new NullPointerException();
		try {
			Manager.playTone(NOTES[number] == 0 ? 72 : NOTES[number], 150, 80);
			return true;
		} catch (Exception e) {
			return false;
		}
	}
}
