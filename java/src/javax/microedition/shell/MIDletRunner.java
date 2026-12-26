package javax.microedition.shell;

import java.util.HashMap;
import java.util.Map;

import javax.microedition.lcdui.Canvas;
import javax.microedition.lcdui.Display;
import javax.microedition.lcdui.Displayable;
import javax.microedition.lcdui.Font;
import javax.microedition.lcdui.NativePump;
import javax.microedition.lcdui.event.EventQueue;
import javax.microedition.lcdui.keyboard.KeyMapper;
import javax.microedition.media.BasePlayer;
import javax.microedition.midlet.MIDlet;

/** Starts a MIDlet and runs the loop that receives events from the application shell. */
public final class MIDletRunner {
	private static MIDlet midlet;
	private static boolean skipResume;

	private MIDletRunner() {}

	/** args: path of the JAR, optional class name of the MIDlet */
	public static void main(String[] args) {
		try {
			run(args[0], args.length > 1 ? args[1] : null);
		} catch (Throwable t) {
			fail(t);
		}
	}

	private static void run(String jar, String mainClass) throws Exception {
		AppClassLoader.init(jar, System.getProperty("app.save.root"));
		Map<String, String> attrs = manifest();
		applySettings();
		MIDlet.initProps(attrs);
		if (mainClass == null) mainClass = firstMidlet(attrs);
		if (mainClass == null) throw new ClassNotFoundException("No MIDlet-1 in the manifest");
		System.out.println("[MIDlet] " + attrs.get("MIDlet-Name") + " " + attrs.get("MIDlet-Version") + ", class " + mainClass);

		Display.start();
		final String name = mainClass;
		Thread main = new Thread("MIDletMain") {
			@Override
			public void run() {
				try {
					midlet = (MIDlet) Class.forName(name).newInstance();
					midlet.callStartApp();
				} catch (Throwable t) {
					fail(t);
					MIDlet.requestDestroy();
				}
			}
		};
		main.start();
		pump();
		stop();
	}

	private static void pump() {
		int[] e = new int[4];
		while (!MIDlet.isDestroyRequested()) {
			if (MIDlet.takeResumeRequest() && midlet != null) resume();
			if (!NativePump.waitEvent(e, 100)) continue;
			String text = NativePump.eventText();
			try {
				switch (e[0]) {
					case 30:
						Display.setActive(false);
						if (midlet != null) midlet.callPauseApp();
						break;
					case 31:
						if (!skipResume) resume();
						Display.setActive(true);
						break;
					case 40:
						BasePlayer.mediaEnd(e[1], e[2] != 0, e[3]);
						break;
					default:
						if (!Display.dispatch(e, text)) return;
				}
			} catch (Throwable t) {
				t.printStackTrace();
			}
		}
	}

	private static void resume() {
		try {
			midlet.callStartApp();
		} catch (Exception ex) {
			ex.printStackTrace();
		}
	}

	/** Gives the game two seconds to save its progress. */
	private static void stop() {
		if (MIDlet.isDestroyRequested() || midlet == null) return;
		Thread t = new Thread("MIDletDestroy") {
			@Override
			public void run() {
				try {
					midlet.callDestroyApp(true);
				} catch (Throwable e) {
					e.printStackTrace();
				}
			}
		};
		t.start();
		try {
			t.join(2000);
		} catch (InterruptedException e) {
			// leaving anyway
		}
	}

	private static void fail(Throwable t) {
		t.printStackTrace();
		StringBuilder b = new StringBuilder(t.toString());
		for (Throwable c = t.getCause(); c != null; c = c.getCause()) b.append("\n").append(c);
		NativePump.error(b.toString());
	}

	private static int number(String key, int def) {
		String v = System.getProperty(key);
		if (v == null) return def;
		try {
			return Integer.parseInt(v.trim());
		} catch (NumberFormatException e) {
			return def;
		}
	}

	private static void applySettings() {
		int w = number("jl.screen.width", 240), h = number("jl.screen.height", 320);
		Displayable.setVirtualSize(w, h);
		Font.applySettings(number("jl.font.small", 0), number("jl.font.medium", 0), number("jl.font.large", 0),
				number("jl.font.aa", 1) != 0, Math.max(w, h));
		Canvas.applySettings(number("jl.fps", 0), number("jl.touch", 1) != 0, number("jl.fullscreen", 0) != 0,
				System.getProperty("jl.menu.label"));
		EventQueue.setImmediate(number("jl.immediate", 0) != 0);
		KeyMapper.init(number("jl.keys.layout", 0), System.getProperty("jl.keys.custom"));
		skipResume = number("jl.skip.resume", 0) != 0;
	}

	private static Map<String, String> manifest() {
		Map<String, String> attrs = new HashMap<String, String>();
		byte[] data = AppClassLoader.getResourceAsBytes("META-INF/MANIFEST.MF");
		if (data != null) parse(utf8(data), attrs);
		String jad = System.getProperty("jl.jad"); // attributes of the JAD override the manifest
		if (jad != null) {
			try {
				java.io.FileInputStream in = new java.io.FileInputStream(jad);
				byte[] b = new byte[in.available()];
				int n = in.read(b);
				in.close();
				parse(utf8(b), attrs);
			} catch (Exception e) {
				System.out.println("[MIDlet] JAD: " + e);
			}
		}
		return attrs;
	}

	private static String utf8(byte[] data) {
		try {
			return new String(data, "UTF-8");
		} catch (java.io.UnsupportedEncodingException e) {
			return new String(data);
		}
	}

	static void parse(String text, Map<String, String> attrs) {
		String key = null;
		int pos = 0, n = text.length();
		if (n > 0 && text.charAt(0) == '\uFEFF') pos = 1;
		while (pos < n) {
			int end = pos;
			while (end < n && text.charAt(end) != '\n' && text.charAt(end) != '\r') end++;
			String line = text.substring(pos, end);
			pos = end + 1;
			if (line.length() == 0) continue;
			int colon = line.indexOf(':');
			if (line.charAt(0) == ' ' && key != null) attrs.put(key, attrs.get(key) + line.substring(1));
			else if (colon > 0) attrs.put(key = line.substring(0, colon).trim(), line.substring(colon + 1).trim());
			else if (key != null) attrs.put(key, attrs.get(key) + line);
		}
	}

	private static String firstMidlet(Map<String, String> attrs) {
		for (int i = 1; i < 32; i++) {
			String v = attrs.get("MIDlet-" + i);
			if (v == null) continue;
			String c = v.substring(v.lastIndexOf(',') + 1).trim();
			if (c.length() > 0) return c;
		}
		return null;
	}
}
