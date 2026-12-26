import javax.microedition.lcdui.*;
import javax.microedition.lcdui.game.*;
import javax.microedition.midlet.*;
import javax.microedition.rms.*;
import java.io.*;

/** Draws every primitive and exercises screens, storage, keys and the soft key bar. */
public class GfxTest extends MIDlet implements CommandListener, ItemStateListener, ItemCommandListener {
	Display d;
	Page page;
	Command next = new Command("Далее", Command.OK, 1), form = new Command("Форма", Command.SCREEN, 2), exit = new Command("Выход", Command.EXIT, 3);
	Command back = new Command("Назад", Command.BACK, 1), press = new Command("Нажать", Command.ITEM, 1);
	Form f; TextField tf; ChoiceGroup cg; Gauge g; StringItem si;

	protected void startApp() {
		d = Display.getDisplay(this);
		System.out.println("platform=" + System.getProperty("microedition.platform") + " enc=" + System.getProperty("microedition.encoding") + " prop=" + getAppProperty("MIDlet-Name"));
		try {
			RecordStore rs = RecordStore.openRecordStore("save", true);
			int n = 0;
			if (rs.getNumRecords() > 0) n = new DataInputStream(new ByteArrayInputStream(rs.getRecord(1))).readInt();
			ByteArrayOutputStream bo = new ByteArrayOutputStream();
			new DataOutputStream(bo).writeInt(n + 1);
			byte[] b = bo.toByteArray();
			if (rs.getNumRecords() == 0) rs.addRecord(b, 0, b.length); else rs.setRecord(1, b, 0, b.length);
			rs.closeRecordStore();
			System.out.println("RMS launches=" + (n + 1));
		} catch (Exception e) { e.printStackTrace(); }
		try {
			InputStream in = getClass().getResourceAsStream("res/data.txt");
			System.out.println("res " + in.available() + " " + (getClass().getResourceAsStream("\\res\\DATA.txt") != null) + " " + (getClass().getResourceAsStream("/nope") == null));
		} catch (Exception e) { e.printStackTrace(); }
		page = new Page();
		page.addCommand(next); page.addCommand(form); page.addCommand(exit);
		page.setCommandListener(this);
		d.setCurrent(page);
	}
	protected void pauseApp() { System.out.println("pauseApp"); }
	protected void destroyApp(boolean u) { System.out.println("destroyApp " + u); }

	public void commandAction(Command c, Displayable s) {
		System.out.println("command " + c.getLabel());
		if (c == next) { page.n++; page.repaint(); }
		else if (c == form) showForm();
		else if (c == back) d.setCurrent(page);
		else if (c == exit) notifyDestroyed();
		else if (c == List.SELECT_COMMAND) {
			List l = (List) s;
			Alert a = new Alert("Выбор", l.getString(l.getSelectedIndex()), null, AlertType.INFO);
			a.setTimeout(500);
			d.setCurrent(a);
		}
	}
	public void commandAction(Command c, Item i) { System.out.println("item command " + c.getLabel() + " on " + i.getLabel()); si.setText("нажато"); }
	public void itemStateChanged(Item i) { System.out.println("state " + i.getLabel() + " text=" + tf.getString() + " sel=" + cg.getSelectedIndex() + " g=" + g.getValue()); if (i == g) d.setCurrent(list()); }
	List list() {
		List l = new List("Список", List.IMPLICIT, new String[]{"Один", "Два", "Три"}, null);
		l.addCommand(back); l.setCommandListener(this);
		return l;
	}
	void showForm() {
		f = new Form("Форма");
		f.append(tf = new TextField("Имя", "Юсуф \"x\"", 20, TextField.ANY));
		f.append(cg = new ChoiceGroup("Уровень", Choice.EXCLUSIVE, new String[]{"Легко", "Сложно"}, null));
		f.append(g = new Gauge("Громкость", true, 10, 5));
		f.append(si = new StringItem("Кнопка", "жми", Item.BUTTON));
		si.setDefaultCommand(press); si.setItemCommandListener(this);
		f.append(new DateField("Дата", DateField.DATE_TIME));
		f.append(new CustomItem("Своё") {
			protected int getMinContentWidth() { return 40; } protected int getMinContentHeight() { return 20; }
			protected int getPrefContentWidth(int h) { return 60; } protected int getPrefContentHeight(int w) { return 30; }
			protected void paint(Graphics g, int w, int h) { g.setColor(0xFF0000); g.fillRect(0, 0, w, h); }
			protected void pointerPressed(int x, int y) { System.out.println("custom " + x + "," + y); }
		});
		f.addCommand(back); f.setCommandListener(this); f.setItemStateListener(this);
		d.setCurrent(f);
	}

	class Page extends Canvas {
		int n; String last = "";
		Image img, arrow;
		Page() {
			arrow = Image.createImage(20, 12);
			Graphics g = arrow.getGraphics();
			g.setColor(0xFFFFFF); g.fillRect(0, 0, 20, 12); g.setColor(0xCC0000); g.fillTriangle(0, 0, 20, 6, 0, 12); g.setColor(0x0000FF); g.fillRect(0, 0, 4, 4);
			int[] a = new int[32 * 32];
			for (int y = 0; y < 32; y++) for (int x = 0; x < 32; x++) a[y * 32 + x] = (x * 8) << 24 | 0x00AA00 | y * 8;
			img = Image.createRGBImage(a, 32, 32, true);
		}
		protected void paint(Graphics g) {
			g.setColor(0xF0F0E0); g.fillRect(0, 0, getWidth(), getHeight());
			g.setColor(0);
			if (n % 3 == 0) shapes(g); else if (n % 3 == 1) text(g); else images(g);
			g.setFont(Font.getFont(0, 0, Font.SIZE_SMALL));
			g.drawString(getWidth() + "x" + getHeight() + " " + last, 2, getHeight() - 2, Graphics.LEFT | Graphics.BOTTOM);
		}
		void shapes(Graphics g) {
			g.drawRect(0, 0, getWidth() - 1, getHeight() - 1);
			g.drawRect(10, 10, 40, 30); g.fillRect(12, 12, 37, 27);
			g.setColor(0x0060C0); g.drawArc(60, 10, 40, 30, 0, 360); g.fillArc(110, 10, 40, 30, 0, 360); g.drawArc(110, 10, 40, 30, 0, 360);
			g.fillArc(160, 10, 40, 40, 30, 300); g.drawArc(160, 60, 40, 40, 30, 300);
			g.setColor(0xC06000); g.drawRoundRect(10, 60, 40, 30, 12, 12); g.fillRoundRect(60, 60, 40, 30, 20, 10); g.drawRoundRect(110, 60, 40, 30, 30, 30);
			g.setColor(0x008040); g.fillTriangle(10, 140, 50, 140, 30, 105); g.drawLine(60, 105, 100, 140); g.drawLine(100, 105, 60, 140); g.drawLine(60, 122, 100, 122);
			g.setStrokeStyle(Graphics.DOTTED); g.drawRect(110, 105, 40, 35); g.drawLine(160, 105, 200, 140); g.setStrokeStyle(Graphics.SOLID);
			for (int i = 1; i < 12; i++) { g.drawArc(8 + i * 17, 150, i, i, 0, 360); g.fillArc(8 + i * 17, 170, i, i, 0, 360); g.drawRoundRect(8 + i * 17, 190, i + 2, i + 2, 6, 6); }
			g.setClip(20, 215, 60, 30); g.setColor(0xFF00FF); g.fillRect(0, 0, 240, 320); g.setColor(0xFFFFFF); g.fillArc(0, 200, 60, 60, 0, 360);
			g.setClip(0, 0, 240, 320); g.translate(100, 215); g.setColor(0x222222); g.clipRect(0, 0, 50, 20); g.fillRect(-10, -10, 100, 100);
			System.out.println("clip " + g.getClipX() + "," + g.getClipY() + "," + g.getClipWidth() + "," + g.getClipHeight());
			g.translate(-100, -215); g.setClip(0, 0, 240, 320);
		}
		void text(Graphics g) {
			int y = 4;
			int[] sizes = {Font.SIZE_SMALL, Font.SIZE_MEDIUM, Font.SIZE_LARGE};
			for (int i = 0; i < 3; i++) for (int st = 0; st < 8; st += 3) {
				Font f = Font.getFont(i == 1 ? Font.FACE_MONOSPACE : 0, st, sizes[i]);
				g.setFont(f); String s = "Привет, World " + f.getHeight();
				g.drawString(s, 4, y, 0); g.drawRect(4, y, f.stringWidth(s), f.getHeight()); y += f.getHeight() + 3;
			}
			g.setFont(Font.getDefaultFont());
			g.drawString("центр", 120, y + 10, Graphics.HCENTER | Graphics.BASELINE); g.drawLine(100, y + 10, 140, y + 10);
			g.drawString("право", 236, y, Graphics.RIGHT | Graphics.TOP);
		}
		void images(Graphics g) {
			for (int t = 0; t < 8; t++) g.drawRegion(arrow, 0, 0, 20, 12, t, 10 + (t % 4) * 40, 10 + t / 4 * 40, 0);
			g.drawImage(img, 10, 100, 0); g.drawImage(img, 120, 116, Graphics.HCENTER | Graphics.VCENTER);
			g.copyArea(0, 0, 100, 40, 100, 150, 0);
			g.drawRegion(arrow, 5, 3, 15, 9, Sprite.TRANS_ROT90, 10, 160, 0);
			g.drawRegion(arrow, -5, -3, 40, 40, 0, 50, 160, 0);
			int[] rgb = new int[100]; img.getRGB(rgb, 0, 10, 5, 5, 10, 10); System.out.println("rgb " + Integer.toHexString(rgb[0]));
		}
		protected void keyPressed(int k) { last = "+" + k + "/" + getGameAction(k) + "/" + getKeyName(k); System.out.println("key " + last); repaint(); }
		protected void keyReleased(int k) { System.out.println("key -" + k); }
		protected void pointerPressed(int x, int y) { System.out.println("pointer " + x + "," + y); }
		protected void showNotify() { System.out.println("showNotify"); }
		protected void hideNotify() { System.out.println("hideNotify"); }
		protected void sizeChanged(int w, int h) { System.out.println("sizeChanged " + w + "x" + h); }
	}
}
