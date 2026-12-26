package javax.microedition.media;

import javax.microedition.amms.control.audioeffect.EqualizerControl;

/** Remembers its settings; the mixer has no equalizer. */
public class InternalEqualizer implements EqualizerControl {
	private final int[] levels = new int[5];
	private boolean enabled;
	private String preset;
	private int scope = -1;
	private static final int[] CENTERS = {60000, 230000, 910000, 3600000, 14000000};

	public int getNumberOfBands() { return levels.length; }
	public int getBand(int frequency) {
		int best = 0;
		for (int i = 1; i < CENTERS.length; i++) {
			if (Math.abs(CENTERS[i] - frequency) < Math.abs(CENTERS[best] - frequency)) best = i;
		}
		return best;
	}
	public int getCenterFreq(int band) { return CENTERS[band]; }
	public int getMinBandLevel() { return -1500; }
	public int getMaxBandLevel() { return 1500; }
	public void setBandLevel(int level, int band) { levels[band] = level; }
	public int getBandLevel(int band) { return levels[band]; }
	public int getBass() { return 50; }
	public int getTreble() { return 50; }
	public int setBass(int level) { return level; }
	public int setTreble(int level) { return level; }
	public void setScope(int scope) { this.scope = scope; }
	public int getScope() { return scope; }
	public String[] getPresetNames() { return new String[]{"Normal"}; }
	public void setPreset(String preset) { this.preset = preset; }
	public String getPreset() { return preset; }
	public void setEnabled(boolean value) { enabled = value; }
	public boolean isEnabled() { return enabled; }
	public void setEnforced(boolean value) {}
	public boolean isEnforced() { return true; }
}
