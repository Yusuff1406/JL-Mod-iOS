package javax.microedition.media;

import javax.microedition.media.control.MIDIControl;

/** device://midi */
public class MidiDevicePlayer extends BasePlayer implements MIDIControl {
	public MidiDevicePlayer() {
		super(null, "audio/midi");
		addControl(MIDIControl.class.getName(), this);
	}
	@Override
	public synchronized void prefetch() throws MediaException {
		boolean fresh = state < PREFETCHED;
		super.prefetch();
		if (fresh && nativeId() == 0) openDevice();
	}
	private void send(byte[] b, int off, int len) {
		if (state < PREFETCHED) throw new IllegalStateException();
		NativeAudio.writeMidi(nativeId(), b, off, len);
	}
	public int longMidiEvent(byte[] data, int offset, int length) { send(data, offset, length); return length; }
	public void shortMidiEvent(int type, int data1, int data2) {
		int kind = type & 0xF0;
		send(new byte[]{(byte) type, (byte) data1, (byte) data2}, 0, kind == PROGRAM_CHANGE_KIND || kind == 0xD0 ? 2 : 3);
	}
	private static final int PROGRAM_CHANGE_KIND = 0xC0;
	public void setChannelVolume(int channel, int volume) { shortMidiEvent(CONTROL_CHANGE | channel, 7, volume); }
	public int getChannelVolume(int channel) { return -1; }
	public void setProgram(int channel, int bank, int program) {
		if (bank >= 0) {
			shortMidiEvent(CONTROL_CHANGE | channel, 0, bank >> 7);
			shortMidiEvent(CONTROL_CHANGE | channel, 32, bank & 127);
		}
		shortMidiEvent(PROGRAM_CHANGE_KIND | channel, program, 0);
	}
	public int[] getProgram(int channel) { return new int[]{0, 0}; }
	public boolean isBankQuerySupported() { return false; }
	public int[] getBankList(boolean custom) { return new int[]{0}; }
	public int[] getProgramList(int bank) { return new int[0]; }
	public String getProgramName(int bank, int program) { return "" + program; }
	public String getKeyName(int bank, int program, int key) { return null; }
}
