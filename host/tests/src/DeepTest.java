import javax.microedition.midlet.*;
public class DeepTest extends MIDlet {
	static int d(int n) { return n == 0 ? 0 : 1 + d(n - 1); }
	static int inf(int n) { return inf(n + 1) + 1; }
	protected void startApp() {
		new Thread() { public void run() {
			try { System.out.println("depth " + d(1000)); System.out.println("depth " + d(3000)); } catch (Throwable t) { System.out.println("T " + t); }
			try { inf(0); } catch (Throwable t) { System.out.println("T " + t.getClass()); }
			System.out.println("alive"); } }.start();
	}
	protected void pauseApp() {}
	protected void destroyApp(boolean u) {}
}
