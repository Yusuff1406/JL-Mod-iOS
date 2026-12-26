package ru.woesss.j2me.micro3d;

final class Log {
	private Log() {}
	static void w(String tag, String s) { System.out.println("[" + tag + "] " + s); }
	static void e(String tag, String s) { w(tag, s); }
	static void e(String tag, String s, Throwable t) { w(tag, s + ": " + t); }
	static void d(String tag, String s) {}
	static void i(String tag, String s) {}
}
