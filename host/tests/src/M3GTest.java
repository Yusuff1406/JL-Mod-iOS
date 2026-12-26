import javax.microedition.lcdui.*;
import javax.microedition.lcdui.game.GameCanvas;
import javax.microedition.m3g.*;
import javax.microedition.midlet.*;

/** A lit, rotating cube over a 2D background, drawn from a game loop. */
public class M3GTest extends MIDlet {
	protected void startApp() { G g = new G(); Display.getDisplay(this).setCurrent(g); new Thread(g).start(); }
	protected void pauseApp() {}
	protected void destroyApp(boolean u) {}
	static class G extends GameCanvas implements Runnable {
		G() { super(false); setFullScreenMode(true); }
		public void run() {
			try {
				short[] v = {10,10,10,-10,10,10,10,-10,10,-10,-10,10, -10,10,-10,10,10,-10,-10,-10,-10,10,-10,-10, -10,10,10,-10,10,-10,-10,-10,10,-10,-10,-10, 10,10,-10,10,10,10,10,-10,-10,10,-10,10, 10,10,-10,-10,10,-10,10,10,10,-10,10,10, 10,-10,10,-10,-10,10,10,-10,-10,-10,-10,-10};
				byte[] n = {0,0,127,0,0,127,0,0,127,0,0,127, 0,0,-127,0,0,-127,0,0,-127,0,0,-127, -127,0,0,-127,0,0,-127,0,0,-127,0,0, 127,0,0,127,0,0,127,0,0,127,0,0, 0,127,0,0,127,0,0,127,0,0,127,0, 0,-127,0,0,-127,0,0,-127,0,0,-127,0};
				VertexArray va = new VertexArray(24, 3, 2), na = new VertexArray(24, 3, 1);
				va.set(0, 24, v); na.set(0, 24, n);
				VertexBuffer vb = new VertexBuffer(); vb.setPositions(va, 1f, null); vb.setNormals(na); vb.setDefaultColor(0xFFFFFFFF);
				int[] st = {4,4,4,4,4,4}; TriangleStripArray ib = new TriangleStripArray(0, st);
				Material m = new Material(); m.setColor(Material.DIFFUSE, 0xFF3080FF); m.setColor(Material.SPECULAR, 0xFFFFFFFF); m.setShininess(60);
				Appearance ap = new Appearance(); ap.setMaterial(m);
				Camera cam = new Camera(); cam.setPerspective(60, (float) getWidth() / getHeight(), 1, 1000);
				Light l = new Light(); l.setColor(0xFFFFFF); l.setIntensity(1.25f);
				Transform ct = new Transform(); ct.postTranslate(0, 0, 45);
				Graphics3D g3 = Graphics3D.getInstance(); Graphics g = getGraphics();
				long t0 = System.currentTimeMillis(); int f = 0;
				while (true) {
					g.setColor(0x203040); g.fillRect(0, 0, getWidth(), getHeight()); g.setColor(0xFFFF00); g.drawString("2D under", 5, 5, 0);
					g3.bindTarget(g, true, 0);
					try {
						Background b = new Background(); b.setColorClearEnable(false); g3.clear(b);
						g3.setCamera(cam, ct); g3.resetLights(); g3.addLight(l, ct);
						Transform t = new Transform(); t.postRotate(30, 1, 0, 0); t.postRotate(f * 2 % 360 + 30, 0, 1, 0);
						g3.render(vb, ib, ap, t);
					} finally { g3.releaseTarget(); }
					g.setColor(0xFFFFFF); g.drawString("2D over " + f, 60, 150, 0);
					flushGraphics(); f++;
					if (f % 100 == 0) System.out.println("fps " + 100000 / (System.currentTimeMillis() - t0 + 1)); if (f % 100 == 0) t0 = System.currentTimeMillis();
				}
			} catch (Throwable e) { e.printStackTrace(); }
		}
	}
}
