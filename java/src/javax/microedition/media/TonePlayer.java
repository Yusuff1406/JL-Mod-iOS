package javax.microedition.media;

import javax.microedition.media.control.ToneControl;
import javax.microedition.media.tone.ToneSequence;

/** device://tone */
public class TonePlayer extends BasePlayer implements ToneControl {
	public TonePlayer() {
		super(null, "audio/x-tone-seq");
		addControl(ToneControl.class.getName(), this);
	}
	public void setSequence(byte[] sequence) {
		if (state >= PREFETCHED) throw new IllegalStateException();
		if (sequence == null) throw new IllegalArgumentException();
		try {
			ToneSequence tone = new ToneSequence(sequence);
			tone.process();
			open(tone.getByteArray());
		} catch (Exception e) {
			throw new IllegalArgumentException("Bad tone sequence: " + e.getMessage());
		}
	}
}
