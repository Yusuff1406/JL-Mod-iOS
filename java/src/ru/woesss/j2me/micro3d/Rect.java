package ru.woesss.j2me.micro3d;

final class Rect {
	int left, top, right, bottom;
	void set(int l, int t, int r, int b) { left = l; top = t; right = r; bottom = b; }
	void set(Rect o) { set(o.left, o.top, o.right, o.bottom); }
	int width() { return right - left; }
	int height() { return bottom - top; }
	boolean intersect(int l, int t, int r, int b) {
		if (left >= r || l >= right || top >= b || t >= bottom) return false;
		set(Math.max(left, l), Math.max(top, t), Math.min(right, r), Math.min(bottom, b));
		return true;
	}
	boolean isEmpty() { return left >= right || top >= bottom; }
}
