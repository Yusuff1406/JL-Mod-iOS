package javax.microedition.lcdui;

/** Drawing state lives here and in the native context; clip and color are pushed on change. */
public class Graphics implements
		com.vodafone.v10.graphics.j3d.Graphics3D,
		com.motorola.graphics.j3d.Graphics3D,
		com.jblend.graphics.j3d.Graphics3D {
	public static final int HCENTER = 1;
	public static final int VCENTER = 2;
	public static final int LEFT = 4;
	public static final int RIGHT = 8;
	public static final int TOP = 16;
	public static final int BOTTOM = 32;
	public static final int BASELINE = 64;
	public static final int SOLID = 0;
	public static final int DOTTED = 1;

	long ctx;
	private final Image image;
	private int color = 0xFF000000;
	private int stroke = SOLID;
	private Font font = Font.getDefaultFont();
	private int tx, ty;
	private int cx0, cy0, cx1, cy1; // clip in image coordinates

	Graphics(Image image) {
		this.image = image;
		ctx = NativeBridge.createContext(image.handle);
		cx1 = image.getWidth();
		cy1 = image.getHeight();
	}

	/** Back to the initial state with the given clip (left, top, right, bottom). */
	public void reset(int l, int t, int r, int b) {
		setColorAlpha(0xFF000000);
		font = Font.getDefaultFont();
		setStrokeStyle(SOLID);
		tx = ty = 0;
		applyClip(Math.max(l, 0), Math.max(t, 0), Math.min(r, image.getWidth()), Math.min(b, image.getHeight()));
	}

	private void applyClip(int l, int t, int r, int b) {
		if (r < l) r = l;
		if (b < t) b = t;
		cx0 = l; cy0 = t; cx1 = r; cy1 = b;
		NativeBridge.setClip(ctx, l, t, r - l, b - t);
	}

	public long getNativeContext() { return ctx; }
	public Image getImage() { return image; }
	public int getCanvasWidth() { return image.getWidth(); }
	public int getCanvasHeight() { return image.getHeight(); }

	// ---- state

	public void setColor(int rgb) { setColorAlpha(rgb | 0xFF000000); }
	public void setColorAlpha(int argb) {
		if (color != argb) {
			color = argb;
			NativeBridge.setColor(ctx, argb);
		}
	}
	public void setColor(int r, int g, int b) {
		if (((r | g | b) & ~255) != 0) throw new IllegalArgumentException();
		setColorAlpha(0xFF000000 | r << 16 | g << 8 | b);
	}
	public int getColor() { return color & 0xFFFFFF; }
	public int getColorAlpha() { return color; }
	public int getRedComponent() { return color >> 16 & 255; }
	public int getGreenComponent() { return color >> 8 & 255; }
	public int getBlueComponent() { return color & 255; }
	public void setGrayScale(int value) { setColor(value, value, value); }
	public int getGrayScale() {
		return 0x4CB2 * (color >> 16 & 255) + 0x9691 * (color >> 8 & 255) + 0x1D3E * (color & 255) >> 16;
	}
	public int getDisplayColor(int color) { return color; }

	public void setStrokeStyle(int style) {
		if (style != SOLID && style != DOTTED) throw new IllegalArgumentException();
		if (stroke != style) {
			stroke = style;
			NativeBridge.setStrokeStyle(ctx, style);
		}
	}
	public int getStrokeStyle() { return stroke; }

	public void setFont(Font font) { this.font = font == null ? Font.getDefaultFont() : font; }
	public Font getFont() { return font; }

	public void setClip(int x, int y, int w, int h) {
		x += tx; y += ty;
		applyClip(Math.max(x, 0), Math.max(y, 0),
				Math.min(x + Math.max(w, 0), image.getWidth()), Math.min(y + Math.max(h, 0), image.getHeight()));
	}
	public void clipRect(int x, int y, int w, int h) {
		x += tx; y += ty;
		applyClip(Math.max(x, cx0), Math.max(y, cy0), Math.min(x + Math.max(w, 0), cx1), Math.min(y + Math.max(h, 0), cy1));
	}
	public int getClipX() { return cx0 - tx; }
	public int getClipY() { return cy0 - ty; }
	public int getClipWidth() { return cx1 - cx0; }
	public int getClipHeight() { return cy1 - cy0; }

	public void translate(int x, int y) { tx += x; ty += y; }
	public int getTranslateX() { return tx; }
	public int getTranslateY() { return ty; }

	// ---- shapes

	public void drawLine(int x1, int y1, int x2, int y2) {
		NativeBridge.drawLine(ctx, x1 + tx, y1 + ty, x2 + tx, y2 + ty);
	}
	public void drawRect(int x, int y, int w, int h) { NativeBridge.drawRect(ctx, x + tx, y + ty, w, h); }
	public void fillRect(int x, int y, int w, int h) { NativeBridge.fillRect(ctx, x + tx, y + ty, w, h); }
	public void drawArc(int x, int y, int w, int h, int start, int arc) {
		NativeBridge.drawArc(ctx, x + tx, y + ty, w, h, start, arc);
	}
	public void fillArc(int x, int y, int w, int h, int start, int arc) {
		NativeBridge.fillArc(ctx, x + tx, y + ty, w, h, start, arc);
	}
	public void drawRoundRect(int x, int y, int w, int h, int aw, int ah) {
		NativeBridge.drawRoundRect(ctx, x + tx, y + ty, w, h, aw, ah);
	}
	public void fillRoundRect(int x, int y, int w, int h, int aw, int ah) {
		NativeBridge.fillRoundRect(ctx, x + tx, y + ty, w, h, aw, ah);
	}
	public void fillTriangle(int x1, int y1, int x2, int y2, int x3, int y3) {
		NativeBridge.fillTriangle(ctx, x1 + tx, y1 + ty, x2 + tx, y2 + ty, x3 + tx, y3 + ty);
	}
	public void fillPolygon(int[] xs, int xo, int[] ys, int yo, int n) {
		if (n > 0) NativeBridge.fillPolygon(ctx, xs, xo, ys, yo, n, tx, ty);
	}
	public void drawPolygon(int[] xs, int xo, int[] ys, int yo, int n) {
		if (n > 0) NativeBridge.drawPolygon(ctx, xs, xo, ys, yo, n, tx, ty);
	}
	public void fillPolygon(int[] xs, int[] ys, int n) { fillPolygon(xs, 0, ys, 0, n); }
	public void drawPolygon(int[] xs, int[] ys, int n) { drawPolygon(xs, 0, ys, 0, n); }

	// ---- text

	public void drawChar(char c, int x, int y, int anchor) {
		NativeBridge.drawChars(ctx, font.id, new char[]{c}, 0, 1, x + tx, y + ty, anchor);
	}
	public void drawChars(char[] data, int offset, int length, int x, int y, int anchor) {
		if (offset < 0 || length < 0 || offset + length > data.length) throw new ArrayIndexOutOfBoundsException();
		NativeBridge.drawChars(ctx, font.id, data, offset, length, x + tx, y + ty, anchor);
	}
	public void drawString(String s, int x, int y, int anchor) {
		if (s == null) throw new NullPointerException();
		NativeBridge.drawString(ctx, font.id, s, x + tx, y + ty, anchor);
	}
	public void drawSubstring(String s, int offset, int len, int x, int y, int anchor) {
		drawString(s.substring(offset, offset + len), x, y, anchor);
	}

	// ---- images

	private static int alignX(int x, int w, int anchor) {
		return (anchor & RIGHT) != 0 ? x - w : (anchor & HCENTER) != 0 ? x - (w >> 1) : x;
	}
	private static int alignY(int y, int h, int anchor) {
		return (anchor & BOTTOM) != 0 ? y - h : (anchor & VCENTER) != 0 ? y - (h >> 1) : y;
	}
	public void drawImage(Image img, int x, int y, int anchor) {
		int w = img.getWidth(), h = img.getHeight();
		NativeBridge.drawRegion(ctx, img.handle, 0, 0, w, h, 0, alignX(x + tx, w, anchor), alignY(y + ty, h, anchor));
	}
	public void drawRegion(Image src, int sx, int sy, int w, int h, int transform, int x, int y, int anchor) {
		if (src == null) throw new NullPointerException();
		if (transform < 0 || transform > 7) throw new IllegalArgumentException("Illegal transform=" + transform);
		if (w <= 0 || h <= 0) return;
		int ow = transform >= 4 ? h : w, oh = transform >= 4 ? w : h;
		NativeBridge.drawRegion(ctx, src.handle, sx, sy, w, h, transform, alignX(x + tx, ow, anchor), alignY(y + ty, oh, anchor));
	}
	public void drawRGB(int[] rgb, int offset, int scan, int x, int y, int w, int h, boolean alpha) {
		if (rgb == null) throw new NullPointerException();
		if (w <= 0 || h <= 0) return;
		int last = offset + scan * (h - 1);
		if (Math.min(offset, last) < 0 || Math.max(offset, last) + w > rgb.length) throw new ArrayIndexOutOfBoundsException();
		NativeBridge.drawRGB(ctx, rgb, offset, scan, x + tx, y + ty, w, h, alpha);
	}
	public void copyArea(int sx, int sy, int w, int h, int x, int y, int anchor) {
		NativeBridge.copyArea(ctx, sx + tx, sy + ty, w, h, alignX(x + tx, w, anchor), alignY(y + ty, h, anchor));
	}
	public void getPixels(int[] pixels, int offset, int scan, int x, int y, int w, int h) {
		NativeBridge.getImageRGB(ctx, pixels, offset, scan, x, y, w, h);
	}
	void flush(Image src, int x, int y, int w, int h) {
		NativeBridge.drawRegion(ctx, src.handle, x, y, w, h, 0, x, y);
	}

	@Override
	protected void finalize() throws Throwable {
		NativeBridge.destroyContext(ctx);
		ctx = 0;
		super.finalize();
	}

	// ---- vendor 3D interfaces

	@Override
	public synchronized void drawFigure(com.vodafone.v10.graphics.j3d.Figure figure, int x, int y,
										com.vodafone.v10.graphics.j3d.FigureLayout layout,
										com.vodafone.v10.graphics.j3d.Effect3D effect) {
		com.vodafone.v10.graphics.j3d.RenderProxy.drawFigure(this, figure, x, y, layout, effect);
	}
	@Override
	public synchronized void drawFigure(com.motorola.graphics.j3d.Figure figure, int x, int y,
										com.motorola.graphics.j3d.FigureLayout layout,
										com.motorola.graphics.j3d.Effect3D effect) {
		com.motorola.graphics.j3d.RenderProxy.drawFigure(this, figure, x, y, layout, effect);
	}
	@Override
	public void drawCommandList(com.jblend.graphics.j3d.Texture[] textures, int x, int y,
								com.jblend.graphics.j3d.FigureLayout layout, com.jblend.graphics.j3d.Effect3D effect,
								int[] commandlist) {
		com.jblend.graphics.j3d.RenderProxy.drawCommandList(this, textures, x, y, layout, effect, commandlist);
	}
	@Override
	public void drawCommandList(com.jblend.graphics.j3d.Texture texture, int x, int y,
								com.jblend.graphics.j3d.FigureLayout layout, com.jblend.graphics.j3d.Effect3D effect,
								int[] commandlist) {
		com.jblend.graphics.j3d.RenderProxy.drawCommandList(this, texture, x, y, layout, effect, commandlist);
	}
	@Override
	public void drawFigure(com.jblend.graphics.j3d.Figure figure, int x, int y,
						   com.jblend.graphics.j3d.FigureLayout layout, com.jblend.graphics.j3d.Effect3D effect) {
		com.jblend.graphics.j3d.RenderProxy.drawFigure(this, figure, x, y, layout, effect);
	}
	@Override
	public void flush() { com.jblend.graphics.j3d.RenderProxy.flush(this); }
	@Override
	public void renderFigure(com.jblend.graphics.j3d.Figure figure, int x, int y,
							 com.jblend.graphics.j3d.FigureLayout layout, com.jblend.graphics.j3d.Effect3D effect) {
		com.jblend.graphics.j3d.RenderProxy.renderFigure(this, figure, x, y, layout, effect);
	}
	@Override
	public void renderPrimitives(com.jblend.graphics.j3d.Texture texture, int x, int y,
								 com.jblend.graphics.j3d.FigureLayout layout, com.jblend.graphics.j3d.Effect3D effect,
								 int command, int numPrimitives, int[] vertexCoords, int[] normals,
								 int[] textureCoords, int[] colors) {
		com.jblend.graphics.j3d.RenderProxy.renderPrimitives(this, texture, x, y, layout, effect, command,
				numPrimitives, vertexCoords, normals, textureCoords, colors);
	}
}
