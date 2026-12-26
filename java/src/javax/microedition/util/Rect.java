package javax.microedition.util;

public final class Rect {
	public int left, top, right, bottom;
	public Rect(int l, int t, int r, int b) { set(l, t, r, b); }
	public Rect(Rect o) { set(o.left, o.top, o.right, o.bottom); }
	public void set(int l, int t, int r, int b) { left = l; top = t; right = r; bottom = b; }
	public int width() { return right - left; }
	public int height() { return bottom - top; }
	public void offset(int x, int y) { set(left + x, top + y, right + x, bottom + y); }
	public void offsetTo(int x, int y) { offset(x - left, y - top); }
	public boolean contains(int x, int y) { return x >= left && x < right && y >= top && y < bottom; }
	public static boolean intersects(Rect a, Rect b) {
		return a.left < b.right && b.left < a.right && a.top < b.bottom && b.top < a.bottom;
	}
}
