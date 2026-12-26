package javax.microedition.lcdui;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;

import javax.microedition.shell.AppClassLoader;

public class Image {

	long handle;
	private int width;
	private int height;
	private final boolean mutable;
	private Graphics graphics;
	private boolean blackWhiteAlpha;

	private Image(long handle, boolean mutable) {
		this.handle = handle;
		this.mutable = mutable;
		long size = NativeBridge.imageSize(handle);
		width = (int) (size >> 32);
		height = (int) size;
	}

	public static Image createImage(int width, int height) {
		return createImage(width, height, 0xFFFFFFFF);
	}

	/** Mutable image filled with a color; 0 gives a transparent one. */
	public static Image createImage(int width, int height, int argb) {
		if (width <= 0 || height <= 0) throw new IllegalArgumentException("Image size " + width + "x" + height);
		long h = NativeBridge.createImage(width, height, argb);
		if (h == 0) throw new OutOfMemoryError("Image " + width + "x" + height);
		return new Image(h, true);
	}

	public static Image createImage(String name) throws IOException {
		if (name == null) throw new NullPointerException();
		InputStream stream = AppClassLoader.getResourceAsStream(null, name);
		if (stream == null) throw new IOException("Can't read image: " + name);
		return createImage(stream);
	}

	public static Image createImage(InputStream stream) throws IOException {
		if (stream == null) throw new NullPointerException();
		ByteArrayOutputStream out = new ByteArrayOutputStream(4096);
		byte[] buf = new byte[4096];
		for (int n; (n = stream.read(buf)) > 0; ) out.write(buf, 0, n);
		byte[] data = out.toByteArray();
		long h = NativeBridge.decodeImage(data, 0, data.length);
		if (h == 0) throw new IOException("Can't decode image");
		return new Image(h, false);
	}

	public static Image createImage(byte[] data, int offset, int length) {
		if (offset < 0 || length < 0 || offset + length > data.length) throw new ArrayIndexOutOfBoundsException();
		long h = NativeBridge.decodeImage(data, offset, length);
		if (h == 0) throw new IllegalArgumentException("Can't decode image");
		return new Image(h, false);
	}

	public static Image createImage(Image image, int x, int y, int width, int height, int transform) {
		if (x < 0 || y < 0 || width <= 0 || height <= 0 || x + width > image.width || y + height > image.height
				|| transform < 0 || transform > 7) {
			throw new IllegalArgumentException();
		}
		if (!image.mutable && transform == 0 && x == 0 && y == 0 && width == image.width && height == image.height) {
			return image;
		}
		return new Image(NativeBridge.copyImage(image.handle, x, y, width, height, transform), false);
	}

	public static Image createImage(Image source) {
		if (!source.mutable) return source;
		return new Image(NativeBridge.copyImage(source.handle, 0, 0, source.width, source.height, 0), false);
	}

	public static Image createRGBImage(int[] rgb, int width, int height, boolean processAlpha) {
		if (width <= 0 || height <= 0) throw new IllegalArgumentException();
		if (rgb.length < width * height) throw new ArrayIndexOutOfBoundsException();
		return new Image(NativeBridge.createRGBImage(rgb, width, height, processAlpha), false);
	}

	public Graphics getGraphics() {
		if (!mutable) throw new IllegalStateException("Image is immutable");
		return new Graphics(this);
	}

	public Graphics getSingleGraphics() {
		if (graphics == null) graphics = new Graphics(this);
		return graphics;
	}

	public boolean isMutable() { return mutable; }
	public int getWidth() { return width; }
	public int getHeight() { return height; }
	public long getHandle() { return handle; }
	public boolean isBlackWhiteAlpha() { return blackWhiteAlpha; }
	public void setBlackWhiteAlpha(boolean value) { blackWhiteAlpha = value; }

	public void getRGB(int[] rgb, int offset, int scan, int x, int y, int width, int height) {
		if (width <= 0 || height <= 0) return;
		if (x < 0 || y < 0 || x + width > this.width || y + height > this.height || Math.abs(scan) < width) {
			throw new IllegalArgumentException();
		}
		int last = offset + scan * (height - 1);
		if (Math.min(offset, last) < 0 || Math.max(offset, last) + width > rgb.length) {
			throw new ArrayIndexOutOfBoundsException();
		}
		NativeBridge.getImageRGB(handle, rgb, offset, scan, x, y, width, height);
	}

	// ---- helpers for vendor APIs; they ignore the mutable flag

	public Image mutableCopy() {
		return new Image(NativeBridge.copyImage(handle, 0, 0, width, height, 0), true);
	}
	public void fill(int argb) {
		int[] line = new int[width];
		java.util.Arrays.fill(line, argb);
		for (int y = 0; y < height; y++) NativeBridge.setImageRGB(handle, line, 0, width, 0, y, width, 1);
	}
	public int getPixel(int x, int y) {
		int[] p = new int[1];
		NativeBridge.getImageRGB(handle, p, 0, 1, x, y, 1, 1);
		return p[0];
	}
	public void setPixel(int x, int y, int argb) { NativeBridge.setImageRGB(handle, new int[]{argb}, 0, 1, x, y, 1, 1); }
	public void getPixels(int[] rgb, int offset, int scan, int x, int y, int w, int h) {
		NativeBridge.getImageRGB(handle, rgb, offset, scan, x, y, w, h);
	}
	public void setPixels(int[] rgb, int offset, int scan, int x, int y, int w, int h) {
		NativeBridge.setImageRGB(handle, rgb, offset, scan, x, y, w, h);
	}
	/** Pixels stay where the mask is white (Siemens sprites); null means no mask. */
	public Image masked(Image mask) {
		if (mask == null) return createImage(this);
		int[] a = new int[width * height], m = new int[width * height];
		NativeBridge.getImageRGB(handle, a, 0, width, 0, 0, width, height);
		NativeBridge.getImageRGB(mask.handle, m, 0, width, 0, 0, width, height);
		for (int i = 0; i < a.length; i++) {
			int sum = (m[i] >> 16 & 255) + (m[i] >> 8 & 255) + (m[i] & 255);
			if (sum / 3 <= 127) a[i] = 0;
		}
		return createRGBImage(a, width, height, true);
	}
	public Image scaled(int w, int h) {
		int[] a = new int[width * height], b = new int[w * h];
		NativeBridge.getImageRGB(handle, a, 0, width, 0, 0, width, height);
		for (int y = 0; y < h; y++) {
			int row = y * height / h * width;
			for (int x = 0; x < w; x++) b[y * w + x] = a[row + x * width / w];
		}
		return createRGBImage(b, w, h, true);
	}
	public byte[] toPng() {
		int[] a = new int[width * height];
		NativeBridge.getImageRGB(handle, a, 0, width, 0, 0, width, height);
		return NativeBridge.encodePng(a, width, height);
	}

	void copyTo(Image dst, int x, int y) {
		Graphics g = dst.getSingleGraphics();
		g.reset(0, 0, dst.width, dst.height);
		NativeBridge.drawRegion(g.ctx, handle, 0, 0, width, height, 0, x, y);
	}

	@Override
	protected void finalize() throws Throwable {
		NativeBridge.destroyImage(handle);
		handle = 0;
		super.finalize();
	}
}
