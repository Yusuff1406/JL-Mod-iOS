package javax.microedition.lcdui;

/** Entry points implemented in native/core/jl_natives.c. Handles are never raw pointers. */
public final class NativeBridge {
	private NativeBridge() {}

	static native void present(long image, int width, int height);

	static native long createContext(long image);
	static native void destroyContext(long ctx);
	static native void setColor(long ctx, int argb);
	static native void setClip(long ctx, int x, int y, int w, int h);
	static native void setStrokeStyle(long ctx, int style);
	static native void drawLine(long ctx, int x1, int y1, int x2, int y2);
	static native void fillRect(long ctx, int x, int y, int w, int h);
	static native void drawRect(long ctx, int x, int y, int w, int h);
	static native void fillArc(long ctx, int x, int y, int w, int h, int start, int arc);
	static native void drawArc(long ctx, int x, int y, int w, int h, int start, int arc);
	static native void fillRoundRect(long ctx, int x, int y, int w, int h, int aw, int ah);
	static native void drawRoundRect(long ctx, int x, int y, int w, int h, int aw, int ah);
	static native void fillPolygon(long ctx, int[] xs, int xo, int[] ys, int yo, int n, int tx, int ty);
	static native void drawPolygon(long ctx, int[] xs, int xo, int[] ys, int yo, int n, int tx, int ty);
	static native void fillTriangle(long ctx, int x1, int y1, int x2, int y2, int x3, int y3);

	static native long createImage(int w, int h, int argb);
	static native long decodeImage(byte[] data, int offset, int length);
	static native long createRGBImage(int[] rgb, int w, int h, boolean alpha);
	static native long copyImage(long image, int x, int y, int w, int h, int transform);
	static native void destroyImage(long image);
	static native long imageSize(long image);
	static native void drawRegion(long ctx, long image, int sx, int sy, int w, int h, int transform, int dx, int dy);
	static native void drawRGB(long ctx, int[] rgb, int offset, int scan, int x, int y, int w, int h, boolean alpha);
	/** Accepts an image or a context. */
	static native void getImageRGB(long handle, int[] rgb, int offset, int scan, int x, int y, int w, int h);
	static native void setImageRGB(long image, int[] rgb, int offset, int scan, int x, int y, int w, int h);
	static native byte[] encodePng(int[] argb, int w, int h);
	static native void copyArea(long ctx, int sx, int sy, int w, int h, int dx, int dy);

	static native int fontCreate(int face, int style, int pxBits, boolean antiAlias);
	static native long fontMetrics(int font);
	static native int stringWidth(int font, String s);
	static native int charsWidth(int font, char[] s, int offset, int length);
	static native void drawString(long ctx, int font, String s, int x, int y, int anchor);
	static native void drawChars(long ctx, int font, char[] s, int offset, int length, int x, int y, int anchor);

	static native boolean waitEvent(int[] event, int millis);
	static native String eventText();
	static native void ui(String json);
	public static native void platformRequest(String url);
	public static native void vibrate(int millis);
}
