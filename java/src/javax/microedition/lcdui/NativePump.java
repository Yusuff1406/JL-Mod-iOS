package javax.microedition.lcdui;

/** Lets the launcher use package-private natives. */
public final class NativePump {
	private NativePump() {}
	public static boolean waitEvent(int[] event, int millis) { return NativeBridge.waitEvent(event, millis); }
	public static String eventText() { return NativeBridge.eventText(); }
	/** Shows a crash report in the shell. */
	public static void error(String text) {
		NativeBridge.ui(new Json().object().put("kind", "error").put("text", text).end().toString());
	}
}
