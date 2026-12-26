package javax.microedition.media.tone;

import javax.microedition.media.MediaException;
import javax.microedition.media.Player;
import javax.microedition.media.PlayerListener;
import javax.microedition.media.TonePlayer;
import javax.microedition.media.control.ToneControl;

/** Manager.playTone(): every tone is a short player that closes itself. */
public final class ToneManager {
	private static final int RESOLUTION = 64;
	private static final int TEMPO = 30; // * 4 beats per minute

	private ToneManager() {}

	public static Player createPlayer(int note, int duration, int volume) throws MediaException {
		if (note < 0 || note > 127 || duration <= 0) throw new IllegalArgumentException();
		volume = Math.max(0, Math.min(100, volume));
		int length = Math.max(1, Math.min(127, (int) ((long) duration * RESOLUTION * TEMPO / 240000 * 4 / 4)));
		TonePlayer p = new TonePlayer();
		p.realize();
		p.setSequence(new byte[]{ToneControl.VERSION, 1, ToneControl.TEMPO, TEMPO, ToneControl.RESOLUTION, RESOLUTION,
				ToneControl.SET_VOLUME, (byte) volume, (byte) note, (byte) length});
		return p;
	}

	public static void play(int note, int duration, int volume) throws MediaException {
		final Player p = createPlayer(note, duration, volume);
		p.addPlayerListener(new PlayerListener() {
			public void playerUpdate(Player player, String event, Object data) {
				if (END_OF_MEDIA.equals(event)) player.close();
			}
		});
		p.start();
	}
}
