package javax.microedition.lcdui.keyboard;

import java.util.HashMap;

import static javax.microedition.lcdui.Canvas.*;

/** Key codes of different phone makers: the JL-Mod "key codes layout" setting. */
public final class KeyMapper {
	public static final int SE_KEY_SPECIAL_GAMING_A = -13;
	public static final int SE_KEY_SPECIAL_GAMING_B = -14;
	private static final int SIEMENS_LAYOUT = 1;
	private static final int MOTOROLA_LAYOUT = 2;
	private static final int CUSTOM_LAYOUT = 3;

	private static final HashMap<Integer, String> names = new HashMap<Integer, String>();
	private static final HashMap<Integer, Integer> custom = new HashMap<Integer, Integer>();
	private static final HashMap<Integer, Integer> actions = new HashMap<Integer, Integer>();
	private static final HashMap<Integer, Integer> codes = new HashMap<Integer, Integer>();

	private KeyMapper() {}

	/** @param keys for the custom layout: "default=code" pairs separated by commas */
	public static void init(int layout, String keys) {
		names.clear();
		custom.clear();
		actions.clear();
		codes.clear();
		action(KEY_NUM2, UP);
		action(KEY_NUM4, LEFT);
		action(KEY_NUM5, FIRE);
		action(KEY_NUM6, RIGHT);
		action(KEY_NUM7, GAME_A);
		action(KEY_NUM8, DOWN);
		action(KEY_NUM9, GAME_B);
		action(KEY_STAR, GAME_C);
		action(KEY_POUND, GAME_D);
		key(KEY_UP, UP, "UP");
		key(KEY_DOWN, DOWN, "DOWN");
		key(KEY_LEFT, LEFT, "LEFT");
		key(KEY_RIGHT, RIGHT, "RIGHT");
		key(KEY_FIRE, FIRE, "SELECT");
		names.put(KEY_SOFT_LEFT, "SOFT1");
		names.put(KEY_SOFT_RIGHT, "SOFT2");
		names.put(KEY_CLEAR, "CLEAR");
		names.put(KEY_SEND, "SEND");
		names.put(KEY_END, "END");
		if (layout == SIEMENS_LAYOUT) {
			remap(KEY_UP, -59, UP);
			remap(KEY_DOWN, -60, DOWN);
			remap(KEY_LEFT, -61, LEFT);
			remap(KEY_RIGHT, -62, RIGHT);
			remap(KEY_SOFT_LEFT, -1, 0);
			remap(KEY_SOFT_RIGHT, -4, 0);
		} else if (layout == MOTOROLA_LAYOUT) {
			remap(KEY_UP, -1, UP);
			remap(KEY_DOWN, -6, DOWN);
			remap(KEY_LEFT, -2, LEFT);
			remap(KEY_RIGHT, -5, RIGHT);
			remap(KEY_FIRE, -20, FIRE);
			remap(KEY_SOFT_LEFT, -21, 0);
			remap(KEY_SOFT_RIGHT, -22, 0);
		} else if (layout == CUSTOM_LAYOUT && keys != null) {
			for (String pair : keys.split(",")) {
				int eq = pair.indexOf('=');
				if (eq <= 0) continue;
				try {
					int from = Integer.parseInt(pair.substring(0, eq).trim());
					Integer act = actions.get(from);
					remap(from, Integer.parseInt(pair.substring(eq + 1).trim()), act == null ? 0 : act);
				} catch (NumberFormatException e) {
					System.out.println("[Keys] bad mapping: " + pair);
				}
			}
		}
	}

	private static void remap(int from, int to, int action) {
		String name = names.get(from);
		custom.put(from, to);
		if (action != 0) key(to, action, name);
		else {
			names.put(to, name);
			actions.remove(to); // e.g. Siemens' left soft key is -1, which is UP elsewhere
		}
	}
	private static void action(int keyCode, int action) {
		actions.put(keyCode, action);
		codes.put(action, keyCode);
	}
	private static void key(int keyCode, int action, String name) {
		names.put(keyCode, name);
		action(keyCode, action);
	}

	public static int convertKeyCode(int keyCode) {
		Integer v = custom.get(keyCode);
		return v == null ? keyCode : v;
	}
	public static int getKeyCode(int gameAction) {
		Integer v = codes.get(gameAction);
		return v == null ? Integer.MAX_VALUE : v;
	}
	public static int getGameAction(int keyCode) {
		Integer v = actions.get(keyCode);
		return v == null ? 0 : v;
	}
	public static String getKeyName(int keyCode) {
		String name = names.get(keyCode);
		return name == null && keyCode > 0 && keyCode < 0x10000 ? String.valueOf((char) keyCode) : name;
	}
}
