package javax.microedition.util;

import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;

import javax.microedition.lcdui.NativeBridge;
import javax.microedition.lcdui.keyboard.VirtualKeyboard;
import javax.microedition.shell.AppClassLoader;

/** What is left of the Android context: files of the game, resources and vibration. */
public final class ContextHolder {
	private ContextHolder() {}

	public static InputStream getResourceAsStream(Class<?> c, String name) { return AppClassLoader.getResourceAsStream(c, name); }
	public static File getFile(String name) { return new File(AppClassLoader.getDataDir(), name); }
	public static FileInputStream openFileInput(String name) throws IOException { return new FileInputStream(getFile(name)); }
	public static FileOutputStream openFileOutput(String name) throws IOException { return new FileOutputStream(getFile(name)); }
	public static boolean deleteFile(String name) { return getFile(name).delete(); }
	public static VirtualKeyboard getVk() { return null; }
	public static boolean vibrate(int millis) {
		if (millis < 0) throw new IllegalStateException();
		NativeBridge.vibrate(millis);
		return true;
	}
	public static void vibratePeriodically(int on, int off) { vibrate(on); }
	public static byte[] toByteArray(InputStream in) throws IOException {
		ByteArrayOutputStream out = new ByteArrayOutputStream();
		byte[] buf = new byte[4096];
		for (int n; (n = in.read(buf)) > 0; ) out.write(buf, 0, n);
		return out.toByteArray();
	}
}
