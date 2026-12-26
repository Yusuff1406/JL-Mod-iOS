package javax.microedition.lcdui;

import java.util.ArrayList;

/** Elements and selection shared by List and ChoiceGroup. */
final class ChoiceModel {
	private static final class Element {
		String text;
		Image image;
		Font font;
		boolean on;
	}
	private final ArrayList<Element> list = new ArrayList<Element>();
	final int type;

	ChoiceModel(int type, String[] strings, Image[] images) {
		this.type = type;
		if (strings != null) {
			if (images != null && images.length != strings.length) throw new IllegalArgumentException();
			for (int i = 0; i < strings.length; i++) insert(i, strings[i], images == null ? null : images[i]);
		}
	}
	private boolean single() { return type != Choice.MULTIPLE; }

	synchronized int size() { return list.size(); }
	synchronized Element get(int i) {
		if (i < 0 || i >= list.size()) throw new IndexOutOfBoundsException("Element " + i + " of " + list.size());
		return list.get(i);
	}
	synchronized int insert(int i, String text, Image image) {
		if (text == null) throw new NullPointerException();
		Element e = new Element();
		e.text = text;
		e.image = image;
		e.on = single() && list.isEmpty();
		list.add(i, e);
		return i;
	}
	synchronized void delete(int i) {
		boolean on = get(i).on;
		list.remove(i);
		if (on && single() && !list.isEmpty()) list.get(Math.min(i, list.size() - 1)).on = true;
	}
	synchronized void clear() { list.clear(); }
	synchronized void set(int i, String text, Image image) {
		if (text == null) throw new NullPointerException();
		Element e = get(i);
		e.text = text;
		e.image = image;
	}
	String text(int i) { return get(i).text; }
	Image image(int i) { return get(i).image; }
	Font font(int i) { Font f = get(i).font; return f == null ? Font.getDefaultFont() : f; }
	void font(int i, Font f) { get(i).font = f; }
	boolean on(int i) { return get(i).on; }
	synchronized int selected() {
		if (!single()) return -1;
		for (int i = 0; i < list.size(); i++) if (list.get(i).on) return i;
		return -1;
	}
	synchronized void select(int i, boolean on) {
		Element e = get(i);
		if (single()) {
			if (!on) return;
			for (Element x : list) x.on = false;
		}
		e.on = on;
	}
	synchronized int flags(boolean[] out) {
		if (out.length < list.size()) throw new IllegalArgumentException();
		int n = 0;
		for (int i = 0; i < out.length; i++) {
			out[i] = i < list.size() && list.get(i).on;
			if (out[i]) n++;
		}
		return n;
	}
	synchronized void setFlags(boolean[] in) {
		if (in.length < list.size()) throw new IllegalArgumentException();
		if (single()) {
			for (int i = 0; i < list.size(); i++) if (in[i]) { select(i, true); return; }
			if (!list.isEmpty()) select(0, true);
		} else for (int i = 0; i < list.size(); i++) list.get(i).on = in[i];
	}
	synchronized void describe(Json j) {
		j.put("choice", type).array("elements");
		for (Element e : list) {
			j.object().put("text", e.text).put("on", e.on);
			if (e.image != null) j.put("image", e.image.handle);
			j.end();
		}
		j.endArray();
	}
}
