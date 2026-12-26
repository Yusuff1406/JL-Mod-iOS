import java.io.*;
import java.util.*;
import javax.microedition.io.*;
import javax.microedition.io.file.*;
import javax.microedition.lcdui.*;
import javax.microedition.lcdui.game.*;
import javax.microedition.media.*;
import javax.microedition.media.control.*;
import javax.microedition.midlet.*;
import com.nokia.mid.ui.*;

/** Sound, files, game API, vendor API and raw interpreter speed. */
public class MiscTest extends MIDlet implements PlayerListener {
	static void log(String s) { System.out.println("## " + s); }
	interface T { void run() throws Throwable; }
	static void t(String n, T r) { try { long t = System.currentTimeMillis(); r.run(); log("ok " + n + " " + (System.currentTimeMillis() - t) + "ms"); } catch (Throwable e) { log("FAIL " + n + " " + e); e.printStackTrace(); } }
	static void check(boolean b, String m) { if (!b) throw new RuntimeException(m); }
	protected void pauseApp() {}
	protected void destroyApp(boolean u) { log("destroy"); }
	public void playerUpdate(Player p, String e, Object d) { log("player " + p.getContentType() + " " + e); }
	GC gc;
	class GC extends GameCanvas {
		GC() { super(true); }
		public void sizeChanged(int w, int h) { log("size " + w + "x" + h); }
	}
	static byte[] wav(int hz) {
		int n = 8000; byte[] b = new byte[44 + n]; int[] h = {0x46464952, 36 + n, 0x45564157, 0x20746d66, 16, 0x10001, 8000, 8000, 0x80001, 0x61746164, n};
		for (int i = 0; i < 11; i++) for (int j = 0; j < 4; j++) b[i * 4 + j] = (byte) (h[i] >> (8 * j));
		for (int i = 0; i < n; i++) b[44 + i] = (byte) (128 + 60 * Math.sin(i * 2 * Math.PI * hz / 8000)); return b;
	}
	static byte[] midi() {
		int[] d = {0x4d,0x54,0x68,0x64,0,0,0,6,0,0,0,1,0,96, 0x4d,0x54,0x72,0x6b,0,0,0,31, 0,0xc0,0, 0,0x90,60,100, 48,0x80,60,0, 0,0x90,64,100, 48,0x80,64,0, 0,0x90,67,100, 48,0x80,67,0, 0,0xff,0x2f,0};
		byte[] b = new byte[d.length]; for (int i = 0; i < b.length; i++) b[i] = (byte) d[i]; return b;
	}
	protected void startApp() {
		gc = new GC(); Display.getDisplay(this).setCurrent(gc);
		new Thread() { public void run() { all(); } }.start();
	}
	void all() {
		t("sprite", new T() { public void run() {
			Image im = Image.createImage(64, 32); Graphics ig = im.getGraphics();
			for (int i = 0; i < 8; i++) { ig.setColor(0x202020 * i | 0x800000 >> i); ig.fillRect(i % 4 * 16, i / 4 * 16, 16, 16); ig.setColor(0xFFFFFF); ig.drawString("" + i, i % 4 * 16 + 2, i / 4 * 16 - 3, 0); }
			TiledLayer tl = new TiledLayer(10, 10, im, 16, 16); int an = tl.createAnimatedTile(3); for (int y = 0; y < 10; y++) for (int x = 0; x < 10; x++) tl.setCell(x, y, (x + y) % 9 == 0 ? an : (x * y) % 9);
			Sprite s = new Sprite(im, 16, 16); s.setFrameSequence(new int[]{4, 5, 6}); s.nextFrame(); s.defineReferencePixel(8, 8); s.setRefPixelPosition(100, 60); s.setTransform(Sprite.TRANS_ROT90);
			LayerManager lm = new LayerManager(); lm.append(s); lm.append(tl); lm.setViewWindow(8, 8, 150, 150);
			Graphics g = gc.getGraphics(); g.setColor(0x4060A0); g.fillRect(0, 0, 240, 320); lm.paint(g, 10, 10);
			check(s.collidesWith(tl, false), "collide");
			DirectGraphics dg = DirectUtils.getDirectGraphics(g); dg.setARGBColor(0x80FF0000); dg.fillTriangle(10, 170, 110, 170, 60, 230, 0x80FF0000);
			dg.drawImage(im, 120, 170, 0, DirectGraphics.ROTATE_90); short[] px = new short[256]; for (int i = 0; i < 256; i++) px[i] = (short) (0xF000 | i * 16);
			dg.drawPixels(px, true, 0, 16, 170, 170, 16, 16, 0, DirectGraphics.TYPE_USHORT_4444_ARGB);
			gc.flushGraphics();
		} });
		t("file", new T() { public void run() throws Throwable {
			Enumeration r = FileSystemRegistry.listRoots(); String root = (String) r.nextElement(); log("root " + root);
			FileConnection f = (FileConnection) Connector.open("file:///" + root + "test.txt"); if (f.exists()) f.delete(); f.create();
			OutputStream o = f.openOutputStream(); o.write("hello".getBytes()); o.close(); check(f.fileSize() == 5, "size " + f.fileSize()); f.close();
			f = (FileConnection) Connector.open("file:///" + root); boolean ok = false; for (Enumeration e = f.list(); e.hasMoreElements();) ok |= "test.txt".equals(e.nextElement()); check(ok, "list"); f.close();
		} });
		t("props", new T() { public void run() {
			String[] k = {"microedition.platform", "microedition.configuration", "microedition.profiles", "microedition.encoding", "microedition.locale", "microedition.m3g.version", "microedition.media.version", "supports.mixing", "fileconn.dir.photos"};
			for (int i = 0; i < k.length; i++) log(k[i] + "=" + System.getProperty(k[i])); log("mem " + Runtime.getRuntime().freeMemory() + "/" + Runtime.getRuntime().totalMemory());
			String[] c = {"com.siemens.mp.game.Vibrator", "com.samsung.util.AudioClip", "com.motorola.phonebook.PhoneBookRecord", "com.nokia.mid.sound.Sound", "com.sprintpcs.media.Clip", "com.vodafone.v10.system.device.DeviceControl", "com.j_phone.amuse.j3d.Graphics3D", "com.motorola.graphics.j3d.Graphics3D", "javax.wireless.messaging.MessageConnection", "javax.bluetooth.LocalDevice", "mmpp.media.MediaPlayer", "com.kddi.media.MediaPlayerBox", "javax.microedition.sensor.SensorManager", "javax.microedition.pim.PIM", "org.microemu.MIDletBridge", "com.nokia.mid.m3d.M3D", "javax.microedition.khronos.opengles.GL10", "com.immersion.VibeTonz", "com.sonyericsson.accelerometer.AccelerometerListener", "javax.microedition.location.Location"};
			for (int i = 0; i < c.length; i++) try { Class.forName(c[i]); } catch (Throwable e) { log("no class " + c[i] + " " + e); }
		} });
		t("text", new T() { public void run() throws Throwable {
			check("Привет".equals(new String("Привет".getBytes("UTF-8"), "UTF-8")), "utf8"); check("Ж".equals(new String(new byte[]{(byte) 0xC6}, "windows-1251")), "1251"); check(new String(new byte[]{(byte) 0xE9}, "ISO-8859-1").charAt(0) == 0xE9, "latin1");
			Calendar c = Calendar.getInstance(TimeZone.getTimeZone("GMT")); c.setTime(new Date(0)); check(c.get(Calendar.YEAR) == 1970, "cal"); log("date " + new Date());
		} });
		t("net", new T() { public void run() throws Throwable {
			ServerSocketConnection ss = (ServerSocketConnection) Connector.open("socket://:18765"); SocketConnection c = (SocketConnection) Connector.open("socket://127.0.0.1:18765"); StreamConnection s = ss.acceptAndOpen();
			OutputStream o = c.openOutputStream(); o.write(77); o.flush(); InputStream i = s.openInputStream(); check(i.read() == 77, "echo"); c.close(); s.close(); ss.close();
		} });
		t("bench int loop 20M", new T() { public void run() { int x = 1; for (int i = 0; i < 20000000; i++) x = x * 31 + i; log("" + x); } });
		t("bench array/call 3M", new T() { public void run() { int[] a = new int[256]; for (int i = 0; i < 3000000; i++) a[i & 255] = f(a[(i + 1) & 255], i); log("" + a[3]); } int f(int a, int b) { return a ^ b; } });
		t("bench alloc 500k", new T() { public void run() { Vector v = new Vector(); for (int i = 0; i < 500000; i++) { if ((i & 1023) == 0) v.removeAllElements(); v.addElement(new int[8]); } } });
		t("bench drawImage 100k", new T() { public void run() { Image im = Image.createImage(16, 16); Graphics g = gc.getGraphics(); Image b = Image.createImage(240, 320); g = b.getGraphics(); for (int i = 0; i < 100000; i++) g.drawImage(im, i % 224, i % 300, 0); } });
		t("bench drawString 20k", new T() { public void run() { Graphics g = Image.createImage(240, 320).getGraphics(); for (int i = 0; i < 20000; i++) g.drawString("Score 12345", i % 100, i % 300, 0); } });
		t("bench flush 300", new T() { public void run() { for (int i = 0; i < 300; i++) gc.flushGraphics(); } });
		t("wav", new T() { public void run() throws Throwable { Player p = Manager.createPlayer(new ByteArrayInputStream(wav(440)), "audio/x-wav"); p.addPlayerListener(MiscTest.this); p.realize(); log("dur " + p.getDuration()); ((VolumeControl) p.getControl("VolumeControl")).setLevel(80); p.start(); Thread.sleep(1300); check(p.getState() == Player.PREFETCHED, "state " + p.getState()); p.close(); } });
		t("midi", new T() { public void run() throws Throwable { Player p = Manager.createPlayer(new ByteArrayInputStream(midi()), "audio/midi"); p.addPlayerListener(MiscTest.this); p.setLoopCount(2); p.start(); log("dur " + p.getDuration()); Thread.sleep(3600); p.close(); } });
		t("tone", new T() { public void run() throws Throwable { Manager.playTone(72, 400, 90); Thread.sleep(500); Player p = Manager.createPlayer(Manager.TONE_DEVICE_LOCATOR); p.realize(); ((ToneControl) p.getControl("ToneControl")).setSequence(new byte[]{ToneControl.VERSION, 1, ToneControl.TEMPO, 30, 60, 16, 64, 16, 67, 16}); p.start(); Thread.sleep(1700); p.close(); com.nokia.mid.sound.Sound s = new com.nokia.mid.sound.Sound(880, 300L); s.play(1); Thread.sleep(500); } });
		log("all done");
	}
}
