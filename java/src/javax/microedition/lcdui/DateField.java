package javax.microedition.lcdui;

import java.util.Date;
import java.util.TimeZone;

public class DateField extends Item {
	public static final int DATE = 1;
	public static final int TIME = 2;
	public static final int DATE_TIME = 3;

	private int mode;
	private Date date;

	public DateField(String label, int mode) { this(label, mode, null); }
	public DateField(String label, int mode, TimeZone timeZone) {
		setLabel(label);
		setInputMode(mode);
	}
	public Date getDate() { return date == null ? null : new Date(date.getTime()); }
	public void setDate(Date d) { date = d == null ? null : new Date(d.getTime()); changed(); }
	public int getInputMode() { return mode; }
	public void setInputMode(int mode) {
		if (mode < DATE || mode > DATE_TIME) throw new IllegalArgumentException();
		this.mode = mode;
		changed();
	}
	@Override
	void input(int kind, int v, String text) {
		if (kind != 16 || text == null) return;
		date = new Date(Long.parseLong(text));
		postStateChanged();
	}
	@Override
	void describe(Json j) {
		j.put("kind", "date").put("mode", mode);
		if (date != null) j.put("time", date.getTime());
	}
}
