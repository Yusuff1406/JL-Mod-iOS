package javax.microedition.shell;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.util.Enumeration;
import java.util.HashMap;
import java.util.zip.ZipEntry;
import java.util.zip.ZipFile;

/** Resources of the running MIDlet, with the path quirks real phones tolerated (as in JL-Mod). */
public final class AppClassLoader {
	private static ZipFile zip;
	private static HashMap<String, String> lowerNames;
	private static String dataDir;

	private AppClassLoader() {}

	static void init(String jar, String dir) throws IOException {
		zip = new ZipFile(jar);
		dataDir = dir;
		lowerNames = null;
		org.mini.vm.ResourceHook.instance = new org.mini.vm.ResourceHook() {
			@Override
			public InputStream open(Class<?> c, String name) {
				if (name == null || name.length() == 0) return null;
				byte[] data = read(normalize(c, name));
				return data == null ? null : new ByteArrayInputStream(data);
			}
		};
	}

	/** Folder for everything the game stores. */
	public static String getDataDir() { return dataDir; }

	private static String normalize(Class<?> c, String name) {
		StringBuilder b = new StringBuilder(name.length() + 16);
		if (name.charAt(0) != '/' && name.charAt(0) != '\\' && c != null) {
			String cn = c.getName();
			int dot = cn.lastIndexOf('.');
			if (dot > 0) b.append(cn.substring(0, dot).replace('.', '/')).append('/');
		}
		for (int i = 0; i < name.length(); i++) {
			char ch = name.charAt(i) == '\\' ? '/' : name.charAt(i);
			if (ch == '/' && (b.length() == 0 || b.charAt(b.length() - 1) == '/')) continue;
			b.append(ch);
		}
		return b.toString();
	}

	public static InputStream getResourceAsStream(Class<?> c, String name) {
		if (name == null || name.length() == 0) return null;
		byte[] data = read(normalize(c, name));
		if (data == null) {
			System.out.println("[Resources] not found: " + name);
			return null;
		}
		return new ByteArrayInputStream(data);
	}

	public static byte[] getResourceAsBytes(String name) {
		return name == null || name.length() == 0 ? null : read(normalize(null, name));
	}

	private static synchronized byte[] read(String name) {
		if (zip == null) return null;
		try {
			ZipEntry e = zip.getEntry(name);
			if (e == null) {
				// Case differs between the code and the archive in a few games
				if (lowerNames == null) {
					lowerNames = new HashMap<String, String>();
					for (Enumeration<?> en = zip.entries(); en.hasMoreElements(); ) {
						String n = ((ZipEntry) en.nextElement()).getName();
						lowerNames.put(n.toLowerCase(), n);
					}
				}
				String real = lowerNames.get(name.toLowerCase());
				if (real == null || (e = zip.getEntry(real)) == null) return null;
			}
			if (e.isDirectory()) return null;
			InputStream in = zip.getInputStream(e);
			ByteArrayOutputStream out = new ByteArrayOutputStream(Math.max(64, (int) e.getSize()));
			byte[] buf = new byte[8192];
			for (int n; (n = in.read(buf)) > 0; ) out.write(buf, 0, n);
			in.close();
			return out.toByteArray();
		} catch (IOException ex) {
			System.out.println("[Resources] " + name + ": " + ex);
			return null;
		}
	}
}
