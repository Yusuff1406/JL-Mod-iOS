package javax.microedition.lcdui;

import java.util.ArrayList;

import javax.microedition.lcdui.event.RunnableEvent;

public class Form extends Screen {
	private final ArrayList<Item> items = new ArrayList<Item>();
	private ItemStateListener stateListener;

	public Form(String title) { setTitle(title); }
	public Form(String title, Item[] list) {
		setTitle(title);
		if (list != null) for (Item i : list) append(i);
	}

	public int append(Item item) {
		if (item == null) throw new NullPointerException();
		item.setOwner(this);
		int n;
		synchronized (items) {
			items.add(item);
			n = items.size() - 1;
		}
		changed();
		return n;
	}
	public int append(String s) {
		if (s == null) throw new NullPointerException();
		return append(new StringItem(null, s));
	}
	public int append(Image img) {
		if (img == null) throw new NullPointerException();
		return append(new ImageItem(null, img, ImageItem.LAYOUT_DEFAULT, null));
	}
	public void insert(int n, Item item) {
		if (item == null) throw new NullPointerException();
		if (n < 0 || n > size()) throw new IndexOutOfBoundsException();
		item.setOwner(this);
		synchronized (items) {
			items.add(n, item);
		}
		changed();
	}
	public void set(int n, Item item) {
		if (item == null) throw new NullPointerException();
		Item old = get(n);
		if (old == item) return;
		item.setOwner(this);
		old.setOwner(null);
		synchronized (items) {
			items.set(n, item);
		}
		changed();
	}
	public void delete(int n) {
		get(n).setOwner(null);
		synchronized (items) {
			items.remove(n);
		}
		changed();
	}
	public void deleteAll() {
		synchronized (items) {
			for (Item i : items) i.setOwner(null);
			items.clear();
		}
		changed();
	}
	public int size() { synchronized (items) { return items.size(); } }
	public Item get(int n) {
		synchronized (items) {
			if (n < 0 || n >= items.size()) throw new IndexOutOfBoundsException();
			return items.get(n);
		}
	}
	public void setItemStateListener(ItemStateListener l) { stateListener = l; }

	void stateChanged(final Item item) {
		final ItemStateListener l = stateListener;
		if (l != null) Display.postEvent(RunnableEvent.getInstance(new Runnable() {
			public void run() { l.itemStateChanged(item); }
		}));
	}

	@Override
	void input(int kind, int a, int b, String text) {
		int index = a & 0xFFFF;
		Item item;
		synchronized (items) {
			if (index >= items.size()) return;
			item = items.get(index);
		}
		if (kind == 11) item.fireCommand(b);
		else if (kind == 17) item.input(170 + (a >> 16), b, null);
		else item.input(kind, b, text);
	}

	@Override
	void describe(Json j) {
		j.put("kind", "form").array("items");
		Item[] list;
		synchronized (items) {
			list = items.toArray(new Item[items.size()]);
		}
		for (Item i : list) i.describeTo(j);
		j.endArray();
	}
}
