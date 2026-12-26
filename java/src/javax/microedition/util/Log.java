package javax.microedition.util;

public final class Log {
	private Log() {}
	public static void d(String tag, String s) {}
	public static void i(String tag, String s) {}
	public static void w(String tag, String s) { System.out.println("[" + tag + "] " + s); }
	public static void w(String tag, String s, Throwable t) { w(tag, s + t); }
	public static void e(String tag, String s) { w(tag, s); }
	public static void e(String tag, String s, Throwable t) { w(tag, s + t); }
}
