package javax.microedition.lcdui;

public class ChoiceGroup extends Item implements Choice {
	private final ChoiceModel model;
	private int fitPolicy;

	public ChoiceGroup(String label, int type) { this(label, type, new String[0], null); }
	public ChoiceGroup(String label, int type, String[] strings, Image[] images) {
		if (type != EXCLUSIVE && type != MULTIPLE && type != POPUP) throw new IllegalArgumentException();
		if (strings == null) throw new NullPointerException();
		model = new ChoiceModel(type, strings, images);
		setLabel(label);
	}
	@Override
	void input(int kind, int v, String text) {
		int i = v >> 1;
		if (kind != 13 || i < 0 || i >= model.size()) return;
		model.select(i, (v & 1) != 0);
		postStateChanged();
	}
	@Override
	void describe(Json j) {
		j.put("kind", "choice");
		model.describe(j);
	}

	public int append(String s, Image i) { int n = model.insert(model.size(), s, i); changed(); return n; }
	public void insert(int n, String s, Image i) { model.insert(n, s, i); changed(); }
	public void set(int n, String s, Image i) { model.set(n, s, i); changed(); }
	public void delete(int n) { model.delete(n); changed(); }
	public void deleteAll() { model.clear(); changed(); }
	public int size() { return model.size(); }
	public String getString(int n) { return model.text(n); }
	public Image getImage(int n) { return model.image(n); }
	public Font getFont(int n) { return model.font(n); }
	public void setFont(int n, Font f) { model.font(n, f); }
	public int getFitPolicy() { return fitPolicy; }
	public void setFitPolicy(int p) { fitPolicy = p; }
	public int getSelectedIndex() { return model.selected(); }
	public boolean isSelected(int n) { return model.on(n); }
	public void setSelectedIndex(int n, boolean on) { model.select(n, on); changed(); }
	public int getSelectedFlags(boolean[] a) { return model.flags(a); }
	public void setSelectedFlags(boolean[] a) { model.setFlags(a); changed(); }
}
