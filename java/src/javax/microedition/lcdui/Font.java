package javax.microedition.lcdui;

/** Font sizes follow the JL-Mod profile: the configured number is the full line height in pixels. */
public class Font {
	public static final int FACE_MONOSPACE = 32;
	public static final int FACE_PROPORTIONAL = 64;
	public static final int FACE_SYSTEM = 0;
	public static final int SIZE_LARGE = 16;
	public static final int SIZE_MEDIUM = 0;
	public static final int SIZE_SMALL = 8;
	public static final int STYLE_BOLD = 1;
	public static final int STYLE_ITALIC = 2;
	public static final int STYLE_PLAIN = 0;
	public static final int STYLE_UNDERLINED = 4;
	public static final int FONT_STATIC_TEXT = 0;
	public static final int FONT_INPUT_TEXT = 1;

	private static final int[] SCREEN_SIZES = {128, 176, 220, 320};
	private static final int[] FONT_SIZES = {
			9, 13, 15,  // 128
			13, 15, 20, // 176
			15, 18, 22, // 220
			18, 22, 26, // 320
	};
	private static final Font[] fonts = new Font[72];
	private static final float[] sizes = {22, 18, 26};
	private static boolean antiAlias = true;

	final int id;
	private final int face;
	private final int style;
	private final int size;
	private final int height;
	private final int baseline;

	public Font(int face, int style, int size, float height) {
		this.face = face;
		this.style = style;
		this.size = size;
		id = NativeBridge.fontCreate(face, style, Float.floatToIntBits(height), antiAlias);
		long m = NativeBridge.fontMetrics(id);
		int ascent = (int) (m >> 32);
		int descent = (int) m;
		baseline = (ascent + 1023) / 1024;
		this.height = (ascent + descent + 1000) / 1024;
	}

	public static Font getFont(int fontSpecifier) {
		return getDefaultFont();
	}

	public static Font getFont(int face, int style, int size) {
		if ((face != FACE_SYSTEM && face != FACE_MONOSPACE && face != FACE_PROPORTIONAL)
				|| style < 0 || style > 7
				|| (size != SIZE_MEDIUM && size != SIZE_SMALL && size != SIZE_LARGE)) {
			throw new IllegalArgumentException();
		}
		int index = ((face >> 5) * 3 + (size >> 3) << 3) + style;
		Font font = fonts[index];
		if (font == null) {
			font = new Font(face, style, size, sizes[size >> 3]);
			fonts[index] = font;
		}
		return font;
	}

	public static Font getDefaultFont() {
		return getFont(FACE_SYSTEM, STYLE_PLAIN, SIZE_MEDIUM);
	}

	public int getFace() { return face; }
	public int getStyle() { return style; }
	public int getSize() { return size; }
	public int getHeight() { return height; }
	public int getBaselinePosition() { return baseline; }
	public boolean isPlain() { return style == STYLE_PLAIN; }
	public boolean isBold() { return (style & STYLE_BOLD) != 0; }
	public boolean isItalic() { return (style & STYLE_ITALIC) != 0; }
	public boolean isUnderlined() { return (style & STYLE_UNDERLINED) != 0; }

	public int charWidth(char c) {
		return NativeBridge.charsWidth(id, new char[]{c}, 0, 1);
	}

	public int charsWidth(char[] ch, int offset, int length) {
		if (offset < 0 || length < 0 || offset + length > ch.length) throw new ArrayIndexOutOfBoundsException();
		return NativeBridge.charsWidth(id, ch, offset, length);
	}

	public int stringWidth(String text) {
		if (text == null) throw new NullPointerException();
		return NativeBridge.stringWidth(id, text);
	}

	public int substringWidth(String str, int offset, int len) {
		return stringWidth(str.substring(offset, offset + len));
	}

	public static void applySettings(int small, int medium, int large, boolean aa, int screen) {
		antiAlias = aa;
		sizes[0] = medium > 0 ? medium : sizeFor(1, screen);
		sizes[1] = small > 0 ? small : sizeFor(0, screen);
		sizes[2] = large > 0 ? large : sizeFor(2, screen);
		for (int i = 0; i < fonts.length; i++) fonts[i] = null;
	}

	private static int sizeFor(int type, int size) {
		for (int i = 0; i < SCREEN_SIZES.length; i++) {
			if (SCREEN_SIZES[i] >= size) return FONT_SIZES[i * 3 + type];
		}
		return FONT_SIZES[FONT_SIZES.length - 3 + type];
	}
}
