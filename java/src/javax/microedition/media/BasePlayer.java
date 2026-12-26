package javax.microedition.media;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.concurrent.ConcurrentHashMap;

import javax.microedition.media.control.MIDIControl;
import javax.microedition.media.control.ToneControl;
import javax.microedition.media.control.VolumeControl;

/** Player state machine on top of a native player. */
public class BasePlayer implements Player, VolumeControl {
	private static final ConcurrentHashMap<Integer, BasePlayer> active = new ConcurrentHashMap<Integer, BasePlayer>();
	private static final TimeBase SYSTEM_TIME = new TimeBase() {
		public long getTime() { return System.nanoTime() / 1000; }
	};

	private final ArrayList<PlayerListener> listeners = new ArrayList<PlayerListener>();
	private final HashMap<String, Control> controls = new HashMap<String, Control>();
	private final String contentType;
	private byte[] data;
	private int id;
	protected int state = UNREALIZED;
	private int loopCount = 1;
	private int level = 100;
	private boolean mute;
	private TimeBase timeBase = SYSTEM_TIME;

	public BasePlayer(byte[] data, String contentType) {
		this.data = data;
		this.contentType = contentType;
		addControl(VolumeControl.class.getName(), this);
	}

	public void addControl(String name, Control control) { controls.put(name, control); }

	int nativeId() { return id; }

	// ---- called by the event pump

	/** The native mixer reached the end of the media; `again` if it continues with the next loop. */
	public static void mediaEnd(int id, boolean again, int millis) {
		BasePlayer p = active.get(id);
		if (p == null) return;
		Long time = Long.valueOf(millis * 1000L);
		if (!again) {
			synchronized (p) {
				if (p.state == STARTED) p.state = PREFETCHED;
			}
		}
		p.post(PlayerListener.END_OF_MEDIA, time);
		if (again) p.post(PlayerListener.STARTED, Long.valueOf(0));
	}

	private void post(String event, Object data) {
		PlayerListener[] list;
		synchronized (listeners) {
			if (listeners.isEmpty()) return;
			list = listeners.toArray(new PlayerListener[listeners.size()]);
		}
		for (PlayerListener l : list) {
			try {
				l.playerUpdate(this, event, data);
			} catch (Throwable t) {
				t.printStackTrace();
			}
		}
	}

	// ---- Player

	public synchronized void realize() throws MediaException {
		checkClosed();
		if (state >= REALIZED) return;
		if (data != null) open(data);
		state = REALIZED;
	}

	/** Replaces the media, e.g. with a tone sequence. */
	synchronized void open(byte[] media) throws MediaException {
		release();
		id = NativeAudio.create(media);
		if (id == 0) { // stay silent instead of breaking the game, like JL-Mod does
			System.out.println("[Media] unsupported data, type " + contentType);
			return;
		}
		active.put(id, this);
		NativeAudio.setLoopCount(id, loopCount);
		applyLevel();
	}
	void openDevice() throws MediaException { open(null); }

	private void release() {
		if (id != 0) {
			active.remove(id);
			NativeAudio.close(id);
			id = 0;
		}
	}

	public synchronized void prefetch() throws MediaException {
		checkClosed();
		realize();
		if (state < PREFETCHED) state = PREFETCHED;
	}

	public void start() throws MediaException {
		synchronized (this) {
			checkClosed();
			prefetch();
			if (state == STARTED) return;
			state = STARTED;
			if (id != 0) NativeAudio.start(id);
		}
		post(PlayerListener.STARTED, Long.valueOf(getMediaTime()));
	}

	public void stop() throws MediaException {
		synchronized (this) {
			checkClosed();
			if (state != STARTED) return;
			state = PREFETCHED;
			if (id != 0) NativeAudio.stop(id);
		}
		post(PlayerListener.STOPPED, Long.valueOf(getMediaTime()));
	}

	public void deallocate() {
		checkClosed();
		if (state == STARTED) {
			try { stop(); } catch (MediaException e) { /* cannot happen here */ }
		}
		synchronized (this) {
			if (state == PREFETCHED) {
				state = REALIZED;
				if (id != 0 && NativeAudio.getDuration(id) >= 0) NativeAudio.setTime(id, 0);
			}
		}
	}

	public void close() {
		synchronized (this) {
			if (state == CLOSED) return;
			state = CLOSED;
			release();
			data = null;
		}
		post(PlayerListener.CLOSED, null);
	}

	public int getState() { return state; }
	public String getContentType() { checkRealized(); return contentType; }
	public long getDuration() { checkClosed(); return id == 0 ? TIME_UNKNOWN : NativeAudio.getDuration(id); }
	public long getMediaTime() { return id == 0 ? TIME_UNKNOWN : NativeAudio.getTime(id); }
	public long setMediaTime(long now) throws MediaException {
		checkRealized();
		return id == 0 ? 0 : NativeAudio.setTime(id, now);
	}
	public void setLoopCount(int count) {
		checkClosed();
		if (count == 0) throw new IllegalArgumentException("loop count is 0");
		if (state == STARTED) throw new IllegalStateException();
		loopCount = count;
		if (id != 0) NativeAudio.setLoopCount(id, count);
	}
	public TimeBase getTimeBase() { checkRealized(); return timeBase; }
	public void setTimeBase(TimeBase master) { timeBase = master == null ? SYSTEM_TIME : master; }

	public void addPlayerListener(PlayerListener l) {
		checkClosed();
		synchronized (listeners) {
			if (l != null && !listeners.contains(l)) listeners.add(l);
		}
	}
	public void removePlayerListener(PlayerListener l) {
		checkClosed();
		synchronized (listeners) {
			listeners.remove(l);
		}
	}

	public Control getControl(String type) {
		checkRealized();
		if (type == null) throw new IllegalArgumentException();
		if (type.indexOf('.') < 0) type = "javax.microedition.media.control." + type;
		return controls.get(type);
	}
	public Control[] getControls() {
		checkRealized();
		return controls.values().toArray(new Control[controls.size()]);
	}

	private void checkClosed() { if (state == CLOSED) throw new IllegalStateException("player is closed"); }
	private void checkRealized() {
		checkClosed();
		if (state == UNREALIZED) throw new IllegalStateException("call realize() before using the player");
	}

	// ---- VolumeControl

	private void applyLevel() { if (id != 0) NativeAudio.setVolume(id, mute ? 0 : level); }
	public int setLevel(int value) {
		value = Math.max(0, Math.min(100, value));
		if (value != level) {
			level = value;
			applyLevel();
			post(PlayerListener.VOLUME_CHANGED, this);
		}
		return level;
	}
	public int getLevel() { return level; }
	public boolean isMuted() { return mute; }
	public void setMute(boolean value) {
		if (value == mute) return;
		mute = value;
		applyLevel();
		post(PlayerListener.VOLUME_CHANGED, this);
	}
}
