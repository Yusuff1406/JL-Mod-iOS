package javax.microedition.lcdui;

public class List extends Screen implements Choice {
	public static final Command SELECT_COMMAND = new Command("", Command.SCREEN, 0);

	private final ChoiceModel model;
	private Command selectCommand = SELECT_COMMAND;
	private int fitPolicy;

	public List(String title, int listType) { this(title, listType, new String[0], null); }

	public List(String title, int listType, String[] strings, Image[] images) {
		if (listType != EXCLUSIVE && listType != MULTIPLE && listType != IMPLICIT) throw new IllegalArgumentException();
		if (strings == null) throw new NullPointerException();
		model = new ChoiceModel(listType, strings, images);
		setTitle(title);
	}

	public void setSelectCommand(Command command) {
		if (model.type != IMPLICIT) return;
		selectCommand = command;
		if (command != null && command != SELECT_COMMAND) addCommand(command);
	}
	@Override
	public void removeCommand(Command cmd) {
		if (cmd != null && cmd == selectCommand) selectCommand = null;
		super.removeCommand(cmd);
	}

	@Override
	void input(int kind, int index, int on, String text) {
		if (kind != 12 || index < 0 || index >= model.size()) return;
		model.select(index, on != 0);
		if (model.type == IMPLICIT && selectCommand != null && listener != null) listener.commandAction(selectCommand, this);
	}

	@Override
	void describe(Json j) {
		j.put("kind", "list");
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
