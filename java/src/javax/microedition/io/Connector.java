package javax.microedition.io;

import java.io.ByteArrayInputStream;
import java.io.DataInputStream;
import java.io.DataOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;

import javax.microedition.io.impl.Http;
import javax.microedition.io.impl.Sockets;
import javax.microedition.shell.AppClassLoader;

import org.microemu.cldc.file.FileSystemFileConnection;

public class Connector {
	public static final int READ = 1;
	public static final int WRITE = 2;
	public static final int READ_WRITE = 3;

	private Connector() {}

	public static Connection open(String name) throws IOException { return open(name, READ_WRITE, false); }
	public static Connection open(String name, int mode) throws IOException { return open(name, mode, false); }

	public static Connection open(String name, int mode, boolean timeouts) throws IOException {
		if (name == null || mode < READ || mode > READ_WRITE) throw new IllegalArgumentException();
		int colon = name.indexOf(':');
		if (colon < 1) throw new IllegalArgumentException("Bad URL: " + name);
		String scheme = name.substring(0, colon).toLowerCase();
		if (scheme.equals("file")) return new FileSystemFileConnection(name);
		if (scheme.equals("http") || scheme.equals("https")) return Http.open(name);
		if (scheme.equals("socket")) {
			return name.startsWith("socket://:") || name.equals("socket://") ? Sockets.listen(name) : Sockets.connect(name);
		}
		if (scheme.equals("resource")) return new Resource(name.substring(colon + 1));
		if (scheme.equals("sms") || scheme.equals("cbs") || scheme.equals("mms")) {
			return new org.microemu.cldc.sms.Connection().openConnection("sms" + name.substring(colon), mode, timeouts);
		}
		throw new ConnectionNotFoundException("Unsupported protocol: " + scheme);
	}

	public static InputStream openInputStream(String name) throws IOException {
		Connection c = open(name, READ);
		if (!(c instanceof InputConnection)) throw new IllegalArgumentException();
		InputStream in = ((InputConnection) c).openInputStream();
		if (!(c instanceof javax.microedition.io.file.FileConnection)) c.close();
		return in;
	}
	public static OutputStream openOutputStream(String name) throws IOException {
		Connection c = open(name, WRITE);
		if (!(c instanceof OutputConnection)) throw new IllegalArgumentException();
		return ((OutputConnection) c).openOutputStream();
	}
	public static DataInputStream openDataInputStream(String name) throws IOException { return new DataInputStream(openInputStream(name)); }
	public static DataOutputStream openDataOutputStream(String name) throws IOException { return new DataOutputStream(openOutputStream(name)); }

	private static final class Resource implements InputConnection {
		private final byte[] data;
		Resource(String name) throws IOException {
			data = AppClassLoader.getResourceAsBytes(name);
			if (data == null) throw new ConnectionNotFoundException("resource:" + name);
		}
		public InputStream openInputStream() { return new ByteArrayInputStream(data); }
		public DataInputStream openDataInputStream() { return new DataInputStream(openInputStream()); }
		public void close() {}
	}
}
