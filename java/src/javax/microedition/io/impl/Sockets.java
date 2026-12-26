package javax.microedition.io.impl;

import java.io.DataInputStream;
import java.io.DataOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;

import javax.microedition.io.ServerSocketConnection;
import javax.microedition.io.SocketConnection;
import javax.microedition.io.StreamConnection;

/** MIDP view of the runtime's TCP sockets. */
public final class Sockets {
	private Sockets() {}

	public static SocketConnection connect(String url) throws IOException {
		return new Client((org.mini.gcf.SocketConnection) org.mini.gcf.Connector.open(url));
	}
	public static ServerSocketConnection listen(String url) throws IOException {
		return new Server((org.mini.gcf.ServerSocketConnection) org.mini.gcf.Connector.open("server" + url));
	}

	private static final class Client implements SocketConnection {
		private final org.mini.gcf.SocketConnection c;
		private final int[] options = new int[8];
		Client(org.mini.gcf.SocketConnection c) { this.c = c; }
		public void setSocketOption(byte option, int value) {
			if (option < 0 || option > SNDBUF) throw new IllegalArgumentException();
			options[option] = value;
		}
		public int getSocketOption(byte option) {
			if (option < 0 || option > SNDBUF) throw new IllegalArgumentException();
			return options[option];
		}
		public String getLocalAddress() { return c.getLocalAddress(); }
		public int getLocalPort() { return c.getLocalPort(); }
		public String getAddress() { return c.getAddress(); }
		public int getPort() { return c.getPort(); }
		public InputStream openInputStream() throws IOException { return c.openInputStream(); }
		public DataInputStream openDataInputStream() throws IOException { return c.openDataInputStream(); }
		public OutputStream openOutputStream() throws IOException { return c.openOutputStream(); }
		public DataOutputStream openDataOutputStream() throws IOException { return c.openDataOutputStream(); }
		public void close() throws IOException { c.close(); }
	}

	private static final class Server implements ServerSocketConnection {
		private final org.mini.gcf.ServerSocketConnection c;
		Server(org.mini.gcf.ServerSocketConnection c) { this.c = c; }
		public StreamConnection acceptAndOpen() throws IOException { return new Client((org.mini.gcf.SocketConnection) c.accept()); }
		public String getLocalAddress() { return "127.0.0.1"; }
		public int getLocalPort() { return 0; }
		public void close() throws IOException { c.close(); }
	}
}
