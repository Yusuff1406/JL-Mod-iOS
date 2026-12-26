package javax.microedition.io.impl;

import java.io.DataInputStream;
import java.io.DataOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;

import javax.microedition.io.HttpConnection;
import javax.microedition.io.HttpsConnection;
import javax.microedition.io.SecurityInfo;
import javax.microedition.pki.Certificate;

/** MIDP view of the runtime's HTTP client. */
public class Http implements HttpConnection {
	final org.mini.gcf.HttpConnection c;

	private Http(org.mini.gcf.HttpConnection c) { this.c = c; }

	public static HttpConnection open(String url) throws IOException {
		org.mini.gcf.HttpConnection c = (org.mini.gcf.HttpConnection) org.mini.gcf.Connector.open(url);
		return c instanceof org.mini.gcf.HttpsConnection ? new Https(c) : new Http(c);
	}

	public String getURL() { return c.getURL(); }
	public String getProtocol() { return c.getProtocol(); }
	public String getHost() { return c.getHost(); }
	public String getFile() { return c.getFile(); }
	public String getRef() { return c.getRef(); }
	public String getQuery() { return c.getQuery(); }
	public int getPort() { return c.getPort(); }
	public String getRequestMethod() { return c.getRequestMethod(); }
	public void setRequestMethod(String m) throws IOException { c.setRequestMethod(m); }
	public String getRequestProperty(String k) { return c.getRequestProperty(k); }
	public void setRequestProperty(String k, String v) throws IOException { c.setRequestProperty(k, v); }
	public int getResponseCode() throws IOException { return c.getResponseCode(); }
	public String getResponseMessage() throws IOException { return c.getResponseMessage(); }
	public long getExpiration() throws IOException { return c.getExpiration(); }
	public long getDate() throws IOException { return c.getDate(); }
	public long getLastModified() throws IOException { return c.getLastModified(); }
	public String getHeaderField(String n) throws IOException { return c.getHeaderField(n); }
	public int getHeaderFieldInt(String n, int d) throws IOException { return c.getHeaderFieldInt(n, d); }
	public long getHeaderFieldDate(String n, long d) throws IOException { return c.getHeaderFieldDate(n, d); }
	public String getHeaderField(int n) throws IOException { return c.getHeaderField(n); }
	public String getHeaderFieldKey(int n) throws IOException { return c.getHeaderFieldKey(n); }
	public String getType() { return c.getType(); }
	public String getEncoding() { return c.getEncoding(); }
	public long getLength() { return c.getLength(); }
	public InputStream openInputStream() throws IOException { return c.openInputStream(); }
	public DataInputStream openDataInputStream() throws IOException { return c.openDataInputStream(); }
	public OutputStream openOutputStream() throws IOException { return c.openOutputStream(); }
	public DataOutputStream openDataOutputStream() throws IOException { return c.openDataOutputStream(); }
	public void close() throws IOException { c.close(); }

	private static final class Https extends Http implements HttpsConnection {
		Https(org.mini.gcf.HttpConnection c) { super(c); }
		public SecurityInfo getSecurityInfo() throws IOException {
			final org.mini.gcf.SecurityInfo s = ((org.mini.gcf.HttpsConnection) c).getSecurityInfo();
			return new SecurityInfo() {
				public Certificate getServerCertificate() { return null; }
				public String getProtocolVersion() { return s.getProtocolVersion(); }
				public String getProtocolName() { return s.getProtocolName(); }
				public String getCipherSuite() { return s.getCipherSuite(); }
			};
		}
	}
}
